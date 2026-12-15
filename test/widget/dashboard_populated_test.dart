import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/dashboard/attention_queue.dart';
import 'package:gsuhub/shells/admin/dashboard/insights_panel.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:gsuhub/shells/admin/dashboard/recent_reports_table.dart';
import 'package:gsuhub/shells/admin/dashboard/status_chip.dart';

import '../support/fake_admin_backend.dart';

/// The dashboard with data in it (Objective 2.A; reworked 2026-12-01).
///
/// `dashboard_screen_test.dart` covers the empty and failed states, which
/// meant every chart rendered its placeholder and the populated widgets —
/// donut, legend, table rows, bars — were never built by any test. A
/// LayoutBuilder added to the legend then threw under the screen's own
/// IntrinsicHeight on every frame, and nothing caught it: release builds
/// compile assertions out, so even a screenshot looked correct.
void main() {
  DamageReport report({
    required String id,
    required String title,
    required DamageCategory category,
    required ReportStatus status,
    required String facility,
    PriorityLevel? officialPriority,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: title,
    description: 'Seeded for test.',
    category: category,
    facilityId: facility.toLowerCase(),
    facilityName: facility,
    requestorPriority: PriorityLevel.medium,
    officialPriority: officialPriority,
    status: status,
    submittedAt: DateTime.now().toUtc(),
    updatedAt: DateTime.now().toUtc(),
  );

  final reports = [
    report(
      id: 'rep-0001',
      title: 'Broken Ceiling Fan',
      // The longest label in the palette; it is what exposed the legend
      // truncation, so it belongs in the fixture.
      category: DamageCategory.airConditioning,
      status: ReportStatus.underReview,
      facility: 'Engineering Building',
    ),
    report(
      id: 'rep-0002',
      title: 'Leaking Pipe Under Sink',
      category: DamageCategory.plumbing,
      status: ReportStatus.assigned,
      facility: 'Science Building',
      // The one report whose level an administrator has confirmed.
      officialPriority: PriorityLevel.high,
    ),
    report(
      id: 'rep-0003',
      title: 'Flickering Lights',
      category: DamageCategory.electrical,
      status: ReportStatus.inProgress,
      facility: 'Main Library',
    ),
    report(
      id: 'rep-0004',
      title: 'Cracked Wall',
      category: DamageCategory.structural,
      status: ReportStatus.completed,
      facility: 'Engineering Building',
    ),
  ];

  // Closed out: in the database, not in the total (2026-12-01).
  final closedOut = [
    report(
      id: 'rep-0005',
      title: 'Duplicate leak',
      category: DamageCategory.plumbing,
      status: ReportStatus.merged,
      facility: 'Science Building',
    ),
    report(
      id: 'rep-0006',
      title: 'Not GSU work',
      category: DamageCategory.plumbing,
      status: ReportStatus.rejected,
      facility: 'Science Building',
    ),
    report(
      id: 'rep-0007',
      title: 'Old request',
      category: DamageCategory.plumbing,
      status: ReportStatus.archived,
      facility: 'Science Building',
    ),
  ];

  final now = DateTime.now();
  WorkOrder workOrder(String id, {required int dueInDays}) => WorkOrder(
    id: id,
    reportIds: ['rep-$id'],
    title: 'Repair $id',
    description: 'Seeded for test.',
    category: DamageCategory.electrical,
    priority: PriorityLevel.medium,
    status: WorkOrderStatus.inProgress,
    assignedPersonnelIds: const ['p-1'],
    facilityName: 'Main Library',
    scheduledFor: DateTime(now.year, now.month, now.day + dueInDays).toUtc(),
    createdBy: 'admin-1',
    createdAt: now.subtract(const Duration(days: 20)).toUtc(),
    updatedAt: now.toUtc(),
  );

  Future<void> pumpDashboard(
    WidgetTester tester, {
    required double width,
    List<DamageReport> extra = const [],
    List<WorkOrder> workOrders = const [],
    List<AppUser> personnel = const [],
  }) async {
    tester.view
      ..physicalSize = Size(width, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success([...reports, ...extra]),
        workOrders: Result.success(workOrders),
        personnel: Result.success(personnel),
        child: const MaterialApp(home: Scaffold(body: DashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the populated dashboard without exceptions', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      width: 1440,
      extra: closedOut,
      workOrders: [workOrder('late', dueInDays: -2)],
      personnel: [fakePersonnel(id: 'p-1', fullName: 'Ana Busy')],
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('puts recent reports before the detailed status breakdown', (
    tester,
  ) async {
    await pumpDashboard(tester, width: 1440);

    final statCards = find.byType(KpiTile);
    final total = tester.getTopLeft(statCards.at(0));
    final review = tester.getTopLeft(statCards.at(1));
    final stuck = tester.getTopLeft(statCards.at(2));
    expect(review.dy, total.dy);
    expect(stuck.dy, total.dy);
    expect(total.dx, lessThan(review.dx));
    expect(review.dx, lessThan(stuck.dx));

    final recent = tester.getTopLeft(find.text('Recently filed'));
    // The breakdown is Insights' first tab since 2026-12-04, with the
    // reports left out of the total under it.
    final breakdown = tester.getTopLeft(
      find.byKey(const ValueKey('status-counted-badge')),
    );
    final excluded = tester.getTopLeft(find.text('Not counted:'));
    expect(recent.dy, greaterThan(stuck.dy));
    expect(breakdown.dy, greaterThan(recent.dy));
    expect(excluded.dy, greaterThan(breakdown.dy));
  });

  testWidgets('one Total card, and a count for every status adding up to '
      'it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDashboard(tester, width: 1440, extra: closedOut);

    final total = tester.widgetList<KpiTile>(find.byType(KpiTile)).first;
    expect(total.label, 'Total reports');
    expect(total.value, 4);

    expect(find.text('4 counted'), findsOneWidget);
    expect(find.byKey(const ValueKey('status-counted-badge')), findsOneWidget);
    expect(find.text('Show 5 empty statuses'), findsOneWidget);
    // The stacked bar is drawn, not collapsed to nothing (2026-12-04).
    final bar = find.bySemanticsLabel(RegExp(r'^4 reports: '));
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).height, greaterThan(8));
    expect(
      find.bySemanticsLabel('For review: 0. Opens these reports.'),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('toggle-empty-statuses')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Under review: 1. Opens these reports.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Assigned: 1. Opens these reports.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('For review: 0. Opens these reports.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Closed: 0. Opens these reports.'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('rejected, merged and archived are shown apart, out of the '
      'total and the donut', (tester) async {
    await pumpDashboard(tester, width: 1440, extra: closedOut);

    for (final way in ['rejected', 'merged', 'archived']) {
      final row = find.byKey(ValueKey('closed-out-$way'));
      expect(
        find.descendant(of: row, matching: find.text('1')),
        findsOneWidget,
        reason: way,
      );
    }
    expect(find.textContaining('left out of the total'), findsOneWidget);
    // Three more Plumbing reports, none counted: still a quarter each.
    await tester.tap(find.byKey(const ValueKey('insights-tab-categories')));
    await tester.pumpAndSettle();
    final categoryChart = find.byType(CategoryBreakdown);
    expect(
      find.descendant(of: categoryChart, matching: find.text('1 report')),
      findsNWidgets(4),
    );
    expect(
      find.descendant(of: categoryChart, matching: find.text('25%')),
      findsNWidgets(4),
    );
    expect(find.text('The 4 reports in the total.'), findsOneWidget);
  });

  testWidgets('shows each report in the table', (tester) async {
    await pumpDashboard(tester, width: 1440);

    // A report waiting for review is in the queue too (2026-12-04).
    for (final r in reports) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('recent-${r.id}')),
          matching: find.text(r.title),
        ),
        findsOneWidget,
        reason: '${r.id} missing',
      );
    }
  });

  testWidgets('Recent Reports has Priority, Date Submitted and Reporter, '
      'like Work Order Reports', (tester) async {
    await pumpDashboard(tester, width: 1800);

    // Sentence case since 2026-12-04; the id and category under the title.
    for (final header in [
      'Report',
      'Location',
      'Reporter',
      'Priority',
      'Status',
      'Filed',
    ]) {
      // Insights has a Priority tab too: the headers are the table's.
      expect(
        find.descendant(
          of: find.byType(RecentReportsTable),
          matching: find.text(header),
        ),
        findsOneWidget,
        reason: header,
      );
    }
    expect(find.byType(PriorityIndicator), findsWidgets);
    expect(find.text('Maria Santos'), findsWidgets);
  });

  test('too narrow for Report, Priority and Status, each row stacks', () {
    expect(RecentReportsTable.stacksAt(390), isTrue);
    expect(RecentReportsTable.stacksAt(1000), isFalse);
  });

  testWidgets('on a phone each recent report is a short card, nothing cut '
      'off', (tester) async {
    await pumpDashboard(tester, width: 390);
    expect(tester.takeException(), isNull);

    final table = find.byType(RecentReportsTable);
    await tester.ensureVisible(table);
    await tester.pumpAndSettle();
    // No header row; each report keeps its priority and status.
    expect(
      find.descendant(of: table, matching: find.text('Priority')),
      findsNothing,
    );
    expect(
      find.descendant(of: table, matching: find.byType(PriorityIndicator)),
      findsWidgets,
    );
    expect(
      find.descendant(of: table, matching: find.byType(SingleChildScrollView)),
      findsNothing,
    );
    final card = tester.getRect(table);
    final chips = find.descendant(
      of: table,
      matching: find.byType(DashboardStatusChip),
    );
    for (var i = 0; i < chips.evaluate().length; i++) {
      expect(tester.getRect(chips.at(i)).right, lessThanOrEqualTo(card.right));
    }
  });

  test('narrower, Reporter goes first, then Location, then the date', () {
    List<String> at(double width) => [
      for (final c in RecentReportsTable.columnsFor(width)) c.label,
    ];
    expect(at(1200), contains('Reporter'));
    expect(at(1100), isNot(contains('Reporter')));
    expect(at(1100), contains('Location'));
    expect(at(950), isNot(contains('Location')));
    expect(at(950), contains('Filed'));
    expect(at(780), isNot(contains('Filed')));
    expect(at(400), ['Report', 'Priority', 'Status']);
  });

  testWidgets('category details show every category, count and share', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpDashboard(tester, width: 1440);
    await tester.tap(find.byKey(const ValueKey('insights-tab-categories')));
    await tester.pumpAndSettle();

    final categoryChart = find.byType(CategoryBreakdown);
    for (final label in [
      'Air Conditioning',
      'Plumbing',
      'Electrical',
      'Structural',
    ]) {
      expect(
        find.descendant(of: categoryChart, matching: find.text(label)),
        findsOneWidget,
        reason: '$label missing',
      );
    }
    expect(
      find.descendant(of: categoryChart, matching: find.text('1 report')),
      findsNWidgets(4),
    );
    expect(
      find.descendant(of: categoryChart, matching: find.text('25%')),
      findsNWidgets(4),
    );
    // The ring says the same to a screen reader (2026-12-04).
    expect(
      find.bySemanticsLabel(RegExp(r'^Reports by category: .*Plumbing 1, 25%')),
      findsOneWidget,
    );
    // The Air Conditioning report is Under Review: no one has acted on it
    // yet, and its line says so (2026-12-13). The others have moved on.
    expect(
      find.descendant(of: categoryChart, matching: find.text('1 not acted on')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Air Conditioning: 1 report, 25%, 1 not acted on yet',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  group('under Recent Reports', () {
    testWidgets('overdue work orders: the count, the latest few, each to '
        'its report', (tester) async {
      await pumpDashboard(
        tester,
        width: 1440,
        workOrders: [
          for (var i = 1; i <= 5; i++) workOrder('late$i', dueInDays: -i),
          workOrder('soon', dueInDays: 2),
        ],
      );

      // In the Needs attention queue since 2026-12-04: every one listed,
      // the latest first; the Overdue chip's footer opens the rest.
      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('5 days late'), findsOneWidget);
      expect(find.text('1 day late'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('5 days late')).dy,
        lessThan(tester.getTopLeft(find.text('1 day late')).dy),
      );
      expect(find.text('Repair soon'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('attention-filter-overdue')));
      await tester.pumpAndSettle();
      expect(find.text('All overdue work in Work Orders'), findsOneWidget);
    });

    testWidgets(
      'a long queue scrolls on a computer without throwing (2026-12-13)',
      (tester) async {
        // Past nine rows the queue scrolls in its card. Its Scrollbar had
        // no controller and looked for the page's, which the list is not
        // attached to: scrolling it threw on the web console.
        await pumpDashboard(
          tester,
          width: 1440,
          workOrders: [
            for (var i = 1; i <= 14; i++) workOrder('late$i', dueInDays: -i),
          ],
        );
        final list = find.descendant(
          of: find.byType(AttentionQueue),
          matching: find.byType(Scrollable),
        );
        expect(list, findsOneWidget);

        await tester.drag(list, const Offset(0, -200));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.state<ScrollableState>(list).position.pixels,
          greaterThan(0),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets('two overdue work orders on one report are both listed, '
        'each its own row', (tester) async {
      await pumpDashboard(
        tester,
        width: 1440,
        workOrders: [
          workOrder('a', dueInDays: -2).copyWith(reportIds: ['rep-same']),
          workOrder('b', dueInDays: -4).copyWith(reportIds: ['rep-same']),
        ],
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Repair a'), findsOneWidget);
      expect(find.text('Repair b'), findsOneWidget);
      for (final id in ['a', 'b']) {
        expect(
          find.byKey(ValueKey('attention-overdue-work-order:$id')),
          findsOneWidget,
          reason: id,
        );
      }
      await tester.tap(find.byKey(const ValueKey('attention-filter-overdue')));
      await tester.pumpAndSettle();
      expect(find.text('2 days late'), findsOneWidget);
      expect(find.text('4 days late'), findsOneWidget);
    });

    testWidgets('workload: who is free, first', (tester) async {
      await pumpDashboard(
        tester,
        width: 1440,
        workOrders: [workOrder('a', dueInDays: 3)],
        personnel: [
          fakePersonnel(id: 'p-1', fullName: 'Ana Busy'),
          fakePersonnel(id: 'p-2', fullName: 'Carl Free'),
        ],
      );

      // One "Team" surface with Recent activity since 2026-12-04.
      expect(find.text('Team'), findsOneWidget);
      final free = tester.getTopLeft(find.text('Carl Free')).dy;
      final busy = tester.getTopLeft(find.text('Ana Busy')).dy;
      expect(free, lessThan(busy));
      await tester.tap(find.byKey(const ValueKey('attention-filter-overdue')));
      await tester.pumpAndSettle();
      expect(
        find.text('No overdue reports. Every open job is on schedule.'),
        findsOneWidget,
      );
    });
  });

  for (final width in [1440.0, 1100.0]) {
    testWidgets('at ${width.toInt()}px Insights\' tabs share one row beside '
        'its title, each as wide as its name', (tester) async {
      await pumpDashboard(tester, width: width);

      final tabs = [
        for (final name in [
          'statusBreakdown',
          'categories',
          'buildings',
          'priority',
        ])
          find.byKey(ValueKey('insights-tab-$name')),
      ];
      final title = tester.getRect(find.text('Insights'));
      final first = tester.getRect(tabs.first);
      for (final tab in tabs) {
        final rect = tester.getRect(tab);
        expect(rect.top, first.top, reason: 'one row');
        expect(rect.width, lessThan(200), reason: 'not stretched');
      }
      expect(first.left, greaterThan(title.right), reason: 'beside it');
      expect(
        tester.getRect(tabs.last).right,
        closeTo(
          tester
              .getRect(find.byKey(const ValueKey('insights-statusBreakdown')))
              .right,
          1,
        ),
        reason: 'at the right',
      );
    });
  }

  testWidgets('stacks below 1100px without exceptions', (tester) async {
    await pumpDashboard(tester, width: 900, extra: closedOut);

    expect(tester.takeException(), isNull);
    expect(find.byType(KpiTile), findsNWidgets(3));
  });

  // "Reports by Priority" (§35): the same reports as the total since
  // 2026-12-01, open ones confirmed or not, finished ones apart.
  group('reports by priority', () {
    testWidgets('counts each level from the reports in the total', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpDashboard(tester, width: 1440, extra: closedOut);

      // A tab of Insights since 2026-12-04.
      await tester.tap(find.byKey(const ValueKey('insights-tab-priority')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('insights-priority')), findsOneWidget);
      expect(find.text('Monthly Report Volume by Building'), findsNothing);
      // rep-0002 is High, confirmed; rep-0001 and rep-0003 are Medium by
      // the requestor's choice; rep-0004 is Medium too, and completed.
      expect(
        find.bySemanticsLabel('Critical: 0 reports, 0 open'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('High: 1 report, 1 open'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Medium: 3 reports, 2 open, 2 awaiting confirmation, 1 finished',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Low: 0 reports, 0 open'), findsOneWidget);
      // The legend, in sentence case since 2026-12-04.
      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.text('Awaiting confirmation'), findsOneWidget);
      expect(find.text('Finished'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('fits a phone', (tester) async {
      await pumpDashboard(
        tester,
        width: 360,
        extra: closedOut,
        workOrders: [workOrder('x', dueInDays: -3)],
        personnel: [fakePersonnel(id: 'p-1', fullName: 'Ana Busy')],
      );

      expect(tester.takeException(), isNull);
      final tab = find.byKey(const ValueKey('insights-tab-priority'));
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('insights-priority')), findsOneWidget);
    });
  });
}
