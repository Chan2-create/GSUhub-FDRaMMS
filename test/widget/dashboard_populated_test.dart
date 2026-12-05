import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/core/widgets/priority_chip.dart';
import 'package:gsuhub/core/widgets/stat_card.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_screen.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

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

  testWidgets('one Total card, and a count for every status adding up to '
      'it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDashboard(tester, width: 1440, extra: closedOut);

    final total = tester.widgetList<StatCard>(find.byType(StatCard)).first;
    expect(total.label, 'Total reports');
    expect(total.value, 4);

    // Pending, Under Review, Approved, Assigned, In Progress, On Hold
    // (2026-12-05), For Review, Completed, Closed, in that order.
    expect(
      find.text('0 + 1 + 0 + 1 + 1 + 0 + 0 + 1 + 0 = 4 reports'),
      findsOneWidget,
    );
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
    expect(find.text('Plumbing — 1 (25%)'), findsOneWidget);
    expect(find.text('The 4 reports in the total.'), findsOneWidget);
  });

  testWidgets('shows each report in the table', (tester) async {
    await pumpDashboard(tester, width: 1440);

    for (final r in reports) {
      expect(find.text(r.title), findsOneWidget, reason: '${r.id} missing');
    }
  });

  testWidgets('Recent Reports has Priority, Date Submitted and Reporter, '
      'like Damage Reports', (tester) async {
    await pumpDashboard(tester, width: 1800);

    for (final header in [
      'REPORT ID',
      'FACILITY / ISSUE',
      'LOCATION',
      'REPORTER',
      'PRIORITY',
      'STATUS',
      'DATE SUBMITTED',
    ]) {
      expect(find.text(header), findsOneWidget, reason: header);
    }
    expect(find.byType(PriorityChip), findsWidgets);
    expect(find.text('Maria Santos'), findsWidgets);
  });

  test('narrower, Reporter goes first, then Location, then the date', () {
    List<String> at(double width) => [
      for (final c in RecentReportsColumns.fitting(width, onOpen: (_) {}))
        c.label,
    ];
    expect(at(2000), contains('Reporter'));
    expect(at(950), isNot(contains('Reporter')));
    expect(at(950), contains('Location'));
    expect(at(850), isNot(contains('Location')));
    expect(at(850), contains('Date Submitted'));
    expect(at(650), isNot(contains('Date Submitted')));
    expect(at(400), [
      'Report ID',
      'Facility / Issue',
      'Priority',
      'Status',
      'Actions',
    ]);
  });

  testWidgets('legend labels every category with its share', (tester) async {
    await pumpDashboard(tester, width: 1440);

    // Each category holds one of four reports.
    //
    // This asserts the label *text*, not that it fits: `TextOverflow
    // .ellipsis` clips at paint time and leaves the widget's data intact,
    // so a visually truncated "Air Conditioni..." still matches here.
    expect(find.text('Air Conditioning — 1 (25%)'), findsOneWidget);
    expect(find.text('Plumbing — 1 (25%)'), findsOneWidget);
    expect(find.text('Electrical — 1 (25%)'), findsOneWidget);
    expect(find.text('Structural — 1 (25%)'), findsOneWidget);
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

      expect(find.text('Overdue reports'), findsOneWidget);
      expect(find.text('5 days late'), findsOneWidget);
      expect(find.text('2 days late'), findsOneWidget);
      // Four listed, the fifth counted.
      expect(find.text('1 day late'), findsNothing);
      expect(find.text('and 1 more'), findsOneWidget);
      expect(find.text('Repair soon'), findsNothing);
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

      expect(find.text('Utility personnel workload'), findsOneWidget);
      final free = tester.getTopLeft(find.text('Carl Free')).dy;
      final busy = tester.getTopLeft(find.text('Ana Busy')).dy;
      expect(free, lessThan(busy));
      expect(
        find.text('No overdue reports. Every open job is on schedule.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('stacks below 1100px without exceptions', (tester) async {
    await pumpDashboard(tester, width: 900, extra: closedOut);

    expect(tester.takeException(), isNull);
    expect(find.byType(StatCard), findsNWidgets(3));
  });

  // "Reports by Priority" (§35): the same reports as the total since
  // 2026-12-01, open ones confirmed or not, finished ones apart.
  group('reports by priority', () {
    testWidgets('counts each level from the reports in the total', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpDashboard(tester, width: 1440, extra: closedOut);

      expect(find.text('Reports by priority'), findsOneWidget);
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
      expect(find.text('CONFIRMED'), findsOneWidget);
      expect(find.text('AWAITING CONFIRMATION'), findsOneWidget);
      expect(find.text('FINISHED'), findsOneWidget);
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
      expect(find.text('Reports by priority'), findsOneWidget);
    });
  });
}
