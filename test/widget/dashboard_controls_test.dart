import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/data/live_sync.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/features/dashboard/presentation/widgets/report_log.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:gsuhub/shells/admin/dashboard/period_segmented.dart';
import 'package:gsuhub/shells/admin/dashboard/team_rail.dart';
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

  Future<void> pump(
    WidgetTester tester,
    List<DamageReport> reports, {
    List<AuditLogEntry> activity = const [],
    Size size = const Size(1440, 2400),
  }) async {
    tester.view
      ..physicalSize = size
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
        activity: Result.success(activity),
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
    // Two this month, one in the middle of the month before (calendar
    // months since 2026-12-10).
    final lastMonth = DateTime(now.year, now.month - 1, 15, 12);
    await pump(tester, [
      filed('a', ReportStatus.approved),
      filed('b', ReportStatus.approved),
      filed('c', ReportStatus.approved, ago: now.difference(lastMonth)),
    ]);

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

  // The bar jumped to a new line when Weekly's longer dates no longer fit
  // beside the title, out from under the pointer (2026-12-10).
  testWidgets('the period bar stays put whichever period is chosen', (
    tester,
  ) async {
    // Every width from a small laptop to a wide monitor: the jump came
    // only where Daily fitted beside the title and Weekly did not.
    for (var width = 1100.0; width <= 2400; width += 50) {
      await pump(tester, const [], size: Size(width, 1400));
      final bar = find.byKey(const ValueKey('dashboard-period'));
      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      final home = tester.getTopLeft(bar);

      for (final period in ['Weekly', 'Monthly', 'Quarterly', 'Yearly']) {
        await tester.tap(find.text(period));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(bar), home, reason: '$period at $width');
      }
      // A past period adds "Back to this year" after the dates.
      await tester.tap(find.byKey(DashboardPeriodWords.previousKey));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(bar), home, reason: 'a past year at $width');
    }
  });

  testWidgets('the period counts everything on the page together', (
    tester,
  ) async {
    // Yesterday when that is in this month, else yesterday falls in the
    // month before and the Monthly total starts at 1.
    final b = filed(
      'b',
      ReportStatus.underReview,
      ago: const Duration(days: 1),
    );
    await pump(tester, [filed('a', ReportStatus.approved), b]);
    expect(
      card(tester, 'Total reports').value,
      b.submittedAt.toLocal().month == now.month ? 2 : 1,
    );

    await tester.tap(find.text('Daily'));
    await tester.pumpAndSettle();

    expect(card(tester, 'Total reports').value, 1);
    expect(card(tester, 'Needs review').value, 0);
    expect(find.text('The 1 report in the total.'), findsOneWidget);
    expect(find.text('Report b'), findsNothing);
  });

  testWidgets(
    'a card opens Work Order Reports already filtered, by its address',
    (tester) async {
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
    },
  );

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

    // "View", not "Save" (2026-12-11): choosing days only shows them.
    expect(find.text('Save'), findsNothing);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('past periods (2026-12-10)', () {
    final lastMonth = DateTime(now.year, now.month - 1, 15, 12);

    testWidgets('‹ shows the month before, › and Back return; nothing past '
        'the current one', (tester) async {
      await pump(tester, [
        filed('a', ReportStatus.approved),
        filed('c', ReportStatus.approved, ago: now.difference(lastMonth)),
        filed(
          'd',
          ReportStatus.approved,
          ago: now.difference(lastMonth.add(const Duration(hours: 1))),
        ),
      ]);
      final next = find.byKey(DashboardPeriodWords.nextKey);
      expect(card(tester, 'Total reports').value, 1);
      expect(tester.widget<IconButton>(next).onPressed, isNull);
      expect(find.text('compared with last month'), findsOneWidget);

      await tester.tap(find.byKey(DashboardPeriodWords.previousKey));
      await tester.pumpAndSettle();

      expect(card(tester, 'Total reports').value, 2);
      expect(find.text('compared with the month before'), findsOneWidget);
      expect(find.byKey(DashboardPeriodWords.currentKey), findsOneWidget);
      expect(find.text('Back to this month'), findsOneWidget);

      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(card(tester, 'Total reports').value, 1);
      expect(find.byKey(DashboardPeriodWords.currentKey), findsNothing);
    });

    testWidgets('each choice names its period', (tester) async {
      await pump(tester, const []);
      for (final (choice, back) in [
        ('Daily', 'Back to today'),
        ('Weekly', 'Back to this week'),
        ('Quarterly', 'Back to this quarter'),
        ('Yearly', 'Back to this year'),
      ]) {
        await tester.tap(find.text(choice));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(DashboardPeriodWords.previousKey));
        await tester.pumpAndSettle();
        expect(find.text(back), findsOneWidget, reason: choice);
      }
      await tester.tap(find.text('Yearly'));
      await tester.pumpAndSettle();
      expect(find.text('${now.year}'), findsWidgets);
    });

    testWidgets('the Report log lists what was done in the period, newest '
        'first, and opens the record', (tester) async {
      AuditLogEntry entry(
        String id,
        String description,
        DateTime at, {
        String table = TableNames.damageReports,
        String record = 'a',
        AuditAction action = AuditAction.statusChanged,
      }) => AuditLogEntry(
        id: id,
        actorId: 'admin-1',
        actorName: 'Ana Cruz',
        action: action,
        entityType: table,
        entityId: record,
        description: description,
        timestamp: at.toUtc(),
      );

      await pump(
        tester,
        [filed('a', ReportStatus.underReview)],
        activity: [
          entry('1', 'Report filed', now, action: AuditAction.created),
          entry(
            '2',
            'Status changed from Pending to Under Review',
            now.add(const Duration(seconds: 1)),
          ),
          entry(
            '3',
            'Repair finished',
            now.add(const Duration(seconds: 2)),
            table: TableNames.workOrders,
            record: 'wo-1',
          ),
          entry('4', 'Old step', lastMonth),
          entry('5', 'Account made', now, table: TableNames.users),
        ],
      );

      final log = find.byType(ReportLogCard);
      await tester.ensureVisible(log);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: log, matching: find.text('Repair finished')),
        findsOneWidget,
      );
      expect(find.text('Old step'), findsNothing);
      expect(find.text('Account made'), findsNothing);
      Finder inLog(String text) =>
          find.descendant(of: log, matching: find.text(text));
      // Newest first.
      expect(
        tester.getTopLeft(inLog('Repair finished')).dy,
        lessThan(
          tester
              .getTopLeft(inLog('Status changed from Pending to Under Review'))
              .dy,
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('report-log-submitted')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('report-log-filter-workOrders')),
      );
      await tester.pumpAndSettle();
      expect(inLog('Report filed'), findsNothing);
      // One heading for the day, over its entries (2026-12-10).
      expect(inLog('Today'), findsOneWidget);
      expect(
        tester.getTopLeft(inLog('Today')).dy,
        lessThan(tester.getTopLeft(inLog('Repair finished')).dy),
      );

      await tester.tap(inLog('Repair finished'));
      await tester.pumpAndSettle();
      expect(where().path, RoutePaths.adminWorkOrderDetailFor('wo-1'));
    });

    test('the log heads each day: Today, Yesterday, then the weekday', () {
      final at = DateTime(2026, 12, 10, 15);
      expect(dayHeading(DateTime(2026, 12, 10), at), 'Today');
      expect(dayHeading(DateTime(2026, 12, 9), at), 'Yesterday');
      expect(dayHeading(DateTime(2026, 12, 8), at), 'Tuesday, Dec 8');
      expect(dayHeading(DateTime(2025, 12, 29), at), 'Monday, Dec 29, 2025');
      // Across a month's start, yesterday is still Yesterday.
      expect(
        dayHeading(DateTime(2026, 11, 30), DateTime(2026, 12, 1, 9)),
        'Yesterday',
      );
    });

    testWidgets('Recent activity links to the Report log, and the page '
        'scrolls there', (tester) async {
      await pump(
        tester,
        [filed('a', ReportStatus.underReview)],
        activity: [
          AuditLogEntry(
            id: '1',
            actorId: 'admin-1',
            actorName: 'Ana Cruz',
            action: AuditAction.created,
            entityType: TableNames.damageReports,
            entityId: 'a',
            description: 'Report filed',
            timestamp: now.toUtc(),
          ),
        ],
        size: const Size(1440, 900),
      );

      final log = find.byType(ReportLogCard);
      expect(tester.getTopLeft(log).dy, greaterThan(900));
      final link = find.byKey(TeamRail.seeLogKey);
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(log).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(900));
    });

    testWidgets('Recent activity shows only what the Report log has '
        '(2026-12-16)', (tester) async {
      AuditLogEntry entry(String id, String type, String said) => AuditLogEntry(
        id: id,
        actorId: 'admin-1',
        actorName: 'Ana Cruz',
        action: AuditAction.created,
        entityType: type,
        entityId: 'SnHtPYO8oR01tFJD2bp8',
        description: said,
        timestamp: now.toUtc(),
      );
      await pump(
        tester,
        [filed('a', ReportStatus.underReview)],
        activity: [
          entry('1', TableNames.toolRequests, 'Scanned a multimeter'),
          entry(
            '2',
            TableNames.workOrders,
            'Work order created from report SnHtPYO8oR01tFJD2bp8',
          ),
        ],
        size: const Size(1440, 2600),
      );

      // A tool request is not in the log its link opens.
      expect(find.text('Scanned a multimeter'), findsNothing);
      // The report's number, not the database's code.
      expect(
        find.descendant(
          of: find.byType(TeamRail),
          matching: find.text('Work order created from report #DR-SNHTPY'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('SnHtPYO8oR01tFJD2bp8'), findsNothing);
      // In the Report log's words (2026-12-19): the record and who, under
      // what changed, and no bare kind of change above it.
      expect(
        find.descendant(
          of: find.byType(TeamRail),
          matching: find.text('Work order #WO-SNHTPY · Ana Cruz'),
        ),
        findsOneWidget,
      );
      expect(find.text('Record created'), findsNothing);
    });

    testWidgets('on a phone the period is one button that lists the six', (
      tester,
    ) async {
      await pump(tester, const [], size: const Size(390, 2400));
      expect(tester.takeException(), isNull);
      expect(find.byKey(DashboardPeriodControl.menuKey), findsOneWidget);
      expect(find.text('Quarterly'), findsNothing);

      await tester.tap(find.byKey(DashboardPeriodControl.menuKey));
      await tester.pumpAndSettle();
      for (final label in [
        'Daily',
        'Weekly',
        'Monthly',
        'Quarterly',
        'Yearly',
        'Custom',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      await tester.tap(
        find.byKey(const ValueKey('dashboard-period-option-weekly')),
      );
      await tester.pumpAndSettle();
      expect(find.text('compared with last week'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(DashboardPeriodControl.menuKey),
          matching: find.text('Weekly'),
        ),
        findsOneWidget,
      );
    });
  });
}
