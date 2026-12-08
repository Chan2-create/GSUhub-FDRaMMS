import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/data/live_sync.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:gsuhub/shells/admin/shell/shell_icon.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_requestor_app.dart';

/// The dashboard's controls (2026-12-01): the period, the trends, the
/// Needs review alert, the links into Damage Reports, and how fresh the
/// page is.
void main() {
  final now = DateTime.now();
  late GoRouter router;

  DamageReport filed(
    String id,
    ReportStatus status, {
    Duration ago = Duration.zero,
  }) => fakeMyReport(
    id,
    status: status,
    title: 'Report $id',
    submittedAt: now.subtract(ago).toUtc(),
  );

  Future<void> pump(WidgetTester tester, List<DamageReport> reports) async {
    tester.view
      ..physicalSize = const Size(1440, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminDashboard,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success(reports),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Uri where() => router.routerDelegate.currentConfiguration.uri;

  KpiTile card(WidgetTester tester, String label) => tester
      .widgetList<KpiTile>(find.byType(KpiTile))
      .singleWhere((c) => c.label == label);

  testWidgets('Needs review asks for action only when something waits', (
    tester,
  ) async {
    await pump(tester, [filed('a', ReportStatus.underReview)]);
    expect(card(tester, 'Needs review').value, 1);
    expect(find.text('Action needed'), findsOneWidget);

    await pump(tester, [filed('a', ReportStatus.approved)]);
    expect(card(tester, 'Needs review').value, 0);
    expect(find.text('Action needed'), findsNothing);
  });

  testWidgets('each card says how it moved against the period before, in '
      'words and an arrow', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, [
      filed('a', ReportStatus.approved),
      filed('b', ReportStatus.approved, ago: const Duration(days: 2)),
      filed('c', ReportStatus.approved, ago: const Duration(days: 40)),
    ]);

    // Two this month, one the month before.
    expect(find.text('1 vs last month'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Up 1 versus last month')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is ShellIcon && w.asset == ShellIcons.arrowUp,
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the period counts everything on the page together', (
    tester,
  ) async {
    await pump(tester, [
      filed('a', ReportStatus.approved),
      filed('b', ReportStatus.underReview, ago: const Duration(days: 3)),
    ]);
    expect(card(tester, 'Total reports').value, 2);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(card(tester, 'Total reports').value, 1);
    expect(card(tester, 'Needs review').value, 0);
    expect(find.text('The 1 report in the total.'), findsOneWidget);
    expect(find.text('Report b'), findsNothing);
  });

  testWidgets('a card opens Damage Reports already filtered, by its address', (
    tester,
  ) async {
    await pump(tester, [
      filed('a', ReportStatus.underReview),
      filed('b', ReportStatus.submitted),
      filed('c', ReportStatus.approved),
    ]);

    // The key number, not the queue's chip of the same name (2026-12-04).
    await tester.tap(
      find.descendant(
        of: find.byType(KpiTile),
        matching: find.text('Needs review'),
      ),
    );
    await tester.pumpAndSettle();

    expect(where().path, RoutePaths.adminReports);
    expect(where().queryParameters['status'], 'submitted,underReview');
    expect(where().queryParameters['from'], isNotNull);
    // The desktop toolbar's filter chip (the console redesign, 2026-12-06).
    expect(find.text('Status: 2 selected'), findsOneWidget);
    expect(find.byTooltip('Pending, Under Review'), findsOneWidget);
    expect(find.text(DisplayId.report('a')), findsOneWidget);
    expect(find.text(DisplayId.report('b')), findsOneWidget);
    expect(find.text(DisplayId.report('c')), findsNothing);
  });

  testWidgets('a status in the breakdown opens that status', (tester) async {
    await pump(tester, [
      filed('a', ReportStatus.approved),
      filed('b', ReportStatus.submitted),
    ]);

    await tester.tap(find.byKey(const ValueKey('status-tile-approved')));
    await tester.pumpAndSettle();

    expect(where().queryParameters['status'], 'approved');
    expect(find.text(DisplayId.report('a')), findsOneWidget);
    expect(find.text(DisplayId.report('b')), findsNothing);
  });

  testWidgets('says how fresh the page is, and when it is reconnecting', (
    tester,
  ) async {
    await pump(tester, const []);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    final status = container.read(liveSyncProvider).status;
    String shown() => tester
        .widget<Text>(find.byKey(const ValueKey('dashboard-sync-status')))
        .data!;

    status.value = LiveSyncStatus(
      connected: true,
      everConnected: true,
      lastReadAt: clock.now(),
    );
    await tester.pump();
    expect(shown(), 'Updated just now');

    status.value = LiveSyncStatus(
      connected: true,
      everConnected: true,
      lastReadAt: clock.now().subtract(const Duration(minutes: 2)),
    );
    await tester.pump();
    expect(shown(), 'Updated 2 min ago');

    status.value = const LiveSyncStatus(everConnected: true);
    await tester.pump();
    expect(shown(), 'Reconnecting…');

    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('"Updated" reads in words', () {
    final at = DateTime(2026, 12, 1, 15, 5);
    expect(updatedAgo(at, at.add(const Duration(seconds: 20))), 'just now');
    expect(updatedAgo(at, at.add(const Duration(minutes: 7))), '7 min ago');
    expect(updatedAgo(at, at.add(const Duration(hours: 2))), 'at 3:05 PM');
    expect(
      updatedAgo(at, at.add(const Duration(days: 1))),
      'on Dec 1, 3:05 PM',
    );
  });

  testWidgets('Custom period opens a compact popup instead of fullscreen', (
    tester,
  ) async {
    await pump(tester, const []);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    expect(find.text('Count reports filed between'), findsOneWidget);
    final size = tester.getSize(find.byType(DateRangePickerDialog));
    expect(size.width, lessThanOrEqualTo(420));
    expect(size.height, lessThanOrEqualTo(580));

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
