import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/notification_service.dart';
import 'package:gsuhub/shells/mobile/brand_header.dart';
import 'package:gsuhub/shells/mobile/floating_nav_bar.dart';
import 'package:gsuhub/shells/mobile/mobile_title_row.dart';

import '../support/fake_notifications.dart';
import '../support/fake_requestor_app.dart';

/// The Notifications tab (Figma `169:1459`, Objective 3.B; "Alerts" until
/// 2026-11-26), inside the real app.
void main() {
  /// Notices from 2 minutes, 45 minutes and two days before [at] (now by
  /// default).
  RequestorHarness withNotices({DateTime? at}) {
    final now = at ?? DateTime.now();
    return RequestorHarness(
      reports: [fakeMyReport('r-newest')],
      notices: [
        fakeNotice(
          'n-approved',
          createdAt: now.subtract(const Duration(minutes: 2)),
        ),
        fakeNotice(
          'n-assigned',
          type: NotificationType.workOrderAssigned,
          body: 'Juan Luna was assigned to your report "Broken ceiling fan".',
          createdAt: now.subtract(const Duration(minutes: 45)),
        ),
        fakeNotice(
          'n-received',
          type: NotificationType.reportAcknowledged,
          body: 'The General Services Unit received your report.',
          isRead: true,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ],
    );
  }

  /// The badge on the Notifications tab, or null when there is none.
  String? badgeText(WidgetTester tester) {
    final badges = find.byType(Badge);
    if (badges.evaluate().isEmpty) return null;
    final label = tester.widget<Badge>(badges.first).label! as Text;
    return label.data;
  }

  testWidgets('groups them Today and Earlier, newest first', (tester) async {
    // A fixed noon: run between midnight and 00:45, "45 minutes ago" would
    // be yesterday, and the test would fail for the clock, not the app
    // (Objective 7.B; still-to-do 9).
    final noon = DateTime(2026, 10, 20, 12);
    await withClock(Clock.fixed(noon), () async {
      await withNotices(at: noon).pump(tester, start: RoutePaths.staffAlerts);

      expect(
        find.widgetWithText(MobileTitleRow, 'Notifications'),
        findsOneWidget,
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget);
      expect(find.text('2 minutes ago'), findsOneWidget);
      expect(find.text('45 minutes ago'), findsOneWidget);

      final order = [
        find.text('Today'),
        find.textContaining('was approved'),
        find.textContaining('Juan Luna'),
        find.text('Earlier'),
        find.textContaining('received your report'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(
          tester.getTopLeft(order[i - 1]).dy,
          lessThan(tester.getTopLeft(order[i]).dy),
        );
      }
    });
  });

  testWidgets('a notice is read out with one full stop per sentence', (
    tester,
  ) async {
    // A body that ends in its own full stop was read out "fan".. 45
    // minutes ago" (2026-12-20).
    final noon = DateTime(2026, 10, 20, 12);
    await withClock(Clock.fixed(noon), () async {
      final handle = tester.ensureSemantics();
      await withNotices(at: noon).pump(tester, start: RoutePaths.staffAlerts);

      expect(find.bySemanticsLabel(RegExp(r'\.\.')), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp(r'"Broken ceiling fan"\. 45 minutes ago$'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  testWidgets('unread are bold, read are not', (tester) async {
    await withNotices().pump(tester, start: RoutePaths.staffAlerts);

    FontWeight? weightOf(Finder text) =>
        tester.widget<Text>(text).style?.fontWeight;
    // Semibold since the redesign's type scale (2026-12-05; was w700).
    expect(weightOf(find.textContaining('was approved')), FontWeight.w600);
    expect(
      weightOf(find.textContaining('received your report')),
      FontWeight.w400,
    );
  });

  testWidgets('the header bell counts the unread notices, live, as a '
      'number; opening it leaves them unread (2026-12-08)', (tester) async {
    final app = withNotices();
    await app.pump(tester);
    // On the bell, and only there: the bar has no Notifications tab.
    expect(
      find.descendant(
        of: find.byType(FloatingNavBar),
        matching: find.text('Notifications'),
      ),
      findsNothing,
    );
    expect(find.byType(Badge), findsOneWidget);
    expect(badgeText(tester), '2');
    expect(find.byTooltip('Notifications, 2 unread'), findsOneWidget);

    app.notifications.deliver(
      fakeNotice('n-started', body: 'Work has started on your report.'),
    );
    await tester.pumpAndSettle();
    expect(badgeText(tester), '3');

    await tester.tap(find.byTooltip('Notifications, 3 unread'));
    await tester.pumpAndSettle();

    // Read one by one, or all at once: opening the list hides nothing.
    expect(currentPath(tester), RoutePaths.staffAlerts);
    expect(badgeText(tester), '3');
    expect(app.notifications.markedManyRead, isEmpty);
    expect(
      tester
          .widget<Text>(find.textContaining('was approved'))
          .style
          ?.fontWeight,
      FontWeight.w600,
    );
  });

  testWidgets('Mark all as read reads them, and clears the bell', (
    tester,
  ) async {
    final app = withNotices();
    await app.pump(tester);

    await tester.tap(find.byTooltip('Notifications, 2 unread'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();

    expect(find.text('Mark all as read'), findsNothing);
    expect(app.notifications.markAllCalls, 1);
    // The bell keeps its badge hidden at none, and says so.
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    expect(find.byTooltip('Notifications'), findsOneWidget);
  });

  testWidgets('tapping one marks it read and opens its report', (tester) async {
    final app = withNotices();
    await app.pump(tester, start: RoutePaths.staffAlerts);

    await tester.tap(find.textContaining('was approved'));
    await tester.pumpAndSettle();

    expect(app.notifications.markedRead, ['n-approved']);
    expect(currentPath(tester), RoutePaths.staffReportDetailFor('r-newest'));
    expect(badgeText(tester), '1');

    // Back returns to the list, the notice now read.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(currentPath(tester), RoutePaths.staffAlerts);
  });

  testWidgets('with none yet, it says what will appear', (tester) async {
    await RequestorHarness().pump(tester, start: RoutePaths.staffAlerts);

    expect(find.textContaining('No notifications yet'), findsOneWidget);
    expect(find.text('Mark all as read'), findsNothing);
  });

  testWidgets('a failed read says so and can be retried', (tester) async {
    final app = withNotices();
    app.notifications.failure = const NetworkFailure(
      'Cannot reach the server.',
    );
    await app.pump(tester, start: RoutePaths.staffAlerts);

    expect(find.textContaining('Cannot reach the server.'), findsOneWidget);

    app.notifications.failure = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('was approved'), findsOneWidget);
  });

  testWidgets('the header has the bell and the avatar; Help is in '
      'Settings (2026-12-08)', (tester) async {
    await withNotices().pump(tester);

    expect(find.byKey(BrandHeader.helpKey), findsNothing);
    expect(find.byTooltip('Help'), findsNothing);
    expect(find.byTooltip(RegExp('^Notifications')), findsOneWidget);
    expect(find.byKey(BrandHeader.profileKey), findsOneWidget);
  });

  group('permission', () {
    testWidgets('allowed: no prompt', (tester) async {
      await withNotices().pump(tester, start: RoutePaths.staffAlerts);

      expect(find.text('Allow'), findsNothing);
      expect(find.text('Open settings'), findsNothing);
    });

    testWidgets('refused: the list still works, and Allow asks again', (
      tester,
    ) async {
      final app = withNotices();
      app.push
        ..permission = PushPermission.denied
        ..answerWhenAsked = PushPermission.denied;
      await app.pump(tester, start: RoutePaths.staffAlerts);

      // In-app notifications do not depend on the phone's permission.
      expect(find.textContaining('was approved'), findsOneWidget);
      expect(find.textContaining('Allow notifications'), findsOneWidget);
      final asked = app.push.requests;

      app.push.answerWhenAsked = PushPermission.granted;
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();

      expect(app.push.requests, asked + 1);
      expect(find.text('Allow'), findsNothing);
    });

    testWidgets('refused for good: Open settings', (tester) async {
      final app = withNotices();
      app.push.permission = PushPermission.permanentlyDenied;
      await app.pump(tester, start: RoutePaths.staffAlerts);

      expect(find.textContaining("phone's settings"), findsOneWidget);
      expect(find.textContaining('was approved'), findsOneWidget);

      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(app.push.settingsOpened, 1);
      // Never prompted: Android would not show it anyway.
      expect(app.push.requests, 0);
    });
  });
}
