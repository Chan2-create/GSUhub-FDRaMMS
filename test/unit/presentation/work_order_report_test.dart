import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/constants/service_groups.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:gsuhub/features/dashboard/presentation/work_order_report.dart';
import 'package:gsuhub/features/reports/presentation/printable_report_pdf.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

/// The dashboard's work order report (2026-12-11): a period's work orders,
/// read in the report window and printed as a PDF (2026-12-13).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 11, 10);

  WorkOrder workOrder(
    String id, {
    required DateTime created,
    WorkOrderStatus status = WorkOrderStatus.pending,
    DateTime? completed,
    DateTime? started,
    DateTime? target,
    DamageCategory category = DamageCategory.plumbing,
    List<String> assigned = const [],
  }) => WorkOrder(
    id: id,
    reportIds: ['rep-$id'],
    title: 'Job $id',
    description: 'Seeded for test.',
    category: category,
    priority: PriorityLevel.high,
    status: status,
    assignedPersonnelIds: assigned,
    facilityName: 'Main Library',
    scheduledFor: target,
    startedAt: started,
    completedAt: completed,
    createdBy: 'admin-1',
    createdAt: created,
    updatedAt: completed ?? created,
  );

  final workOrders = [
    // Raised in November, finished in December: in December's report.
    workOrder(
      'wo-1',
      created: DateTime(2026, 11, 20),
      status: WorkOrderStatus.completed,
      completed: DateTime(2026, 12, 3),
      assigned: ['p-1'],
    ),
    // Raised in December, past its target, still open.
    workOrder(
      'wo-2',
      created: DateTime(2026, 12, 2),
      target: DateTime(2026, 12, 5),
      category: DamageCategory.electrical,
    ),
    // Raised and finished in December, in two days.
    workOrder(
      'wo-3',
      created: DateTime(2026, 12, 5),
      status: WorkOrderStatus.completed,
      completed: DateTime(2026, 12, 7),
    ),
    // October to November: not December's.
    workOrder(
      'wo-4',
      created: DateTime(2026, 10),
      status: WorkOrderStatus.completed,
      completed: DateTime(2026, 11, 2),
    ),
  ];

  test('a month holds what was open in it, oldest first', () {
    final report = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: workOrders,
      now: now,
      personnelNames: const {'p-1': 'Juan Dela Cruz'},
    );

    expect(report.workOrders.map((w) => w.id), ['wo-1', 'wo-2', 'wo-3']);
    expect(report.raised, 2);
    // wo-1, raised in November and finished in December.
    expect(report.carriedOver, 1);
    expect(report.completed, 2);
    expect(report.notCompleted, 1);
    expect(report.overdue, 1);
    // 13 days for wo-1, 2 for wo-3.
    expect(report.averageDaysToComplete, 7.5);
    expect(report.count(WorkOrderStatus.completed), 2);
    expect(report.count(WorkOrderStatus.pending), 1);
    expect(report.count(WorkOrderStatus.onHold), 0);
    expect(report.countIn(DamageCategory.plumbing), 2);
    expect(report.countIn(DamageCategory.electrical), 1);
    expect(report.assignees(workOrders[0]), 'Juan Dela Cruz');
    expect(report.assignees(workOrders[1]), 'Unassigned');
  });

  test('a job still unfinished is carried over until it is done '
      '(the GSU Administrator, 2026-12-14)', () {
    final jobs = [
      // Raised in October, started in November, still going.
      workOrder(
        'old',
        created: DateTime(2026, 10, 5),
        started: DateTime(2026, 11, 3),
        status: WorkOrderStatus.inProgress,
      ),
      // Raised in November, started and finished in December.
      workOrder(
        'late',
        created: DateTime(2026, 11, 25),
        started: DateTime(2026, 12),
        status: WorkOrderStatus.completed,
        completed: DateTime(2026, 12, 4),
      ),
      // Finished before November began.
      workOrder(
        'done',
        created: DateTime(2026, 10, 2),
        status: WorkOrderStatus.completed,
        completed: DateTime(2026, 10, 30),
      ),
    ];
    WorkOrderReport of(DateTime month) => WorkOrderReport.of(
      period: DashboardPeriod(DashboardRange.monthly, anchor: month),
      workOrders: jobs,
      now: now,
    );

    final december = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: jobs,
      now: now,
    );
    expect(december.workOrders.map((w) => w.id), ['old', 'late']);
    expect((december.raised, december.carriedOver), (0, 2));
    expect((december.completed, december.notCompleted), (1, 1));

    // November as it stood when it ended, though one is finished since.
    final november = of(DateTime(2026, 11));
    expect(november.workOrders.map((w) => w.id), ['old', 'late']);
    expect((november.raised, november.carriedOver), (1, 1));
    expect((november.completed, november.notCompleted), (0, 2));
    expect(november.statuses, {
      'old': WorkOrderStatus.inProgress,
      'late': WorkOrderStatus.pending,
    });
    // The finish date it did not have yet is not printed.
    expect(november.printable.tables.last.rows.last.last, '');
    expect(
      november.printable.tables.last.note,
      contains('as it stood when the period ended'),
    );

    // October: the old job was not started, and the other was not raised.
    final october = of(DateTime(2026, 10));
    expect(october.statuses, {
      'done': WorkOrderStatus.completed,
      'old': WorkOrderStatus.pending,
    });

    // Raised and carried over are completed and not yet completed.
    for (final report in [december, november, october]) {
      expect(
        report.raised + report.carriedOver,
        report.completed + report.notCompleted,
      );
    }
  });

  test('every category is in one of GSU’s four services', () {
    expect(
      [for (final group in ServiceGroup.values) ...group.categories]
        ..sort((a, b) => a.index.compareTo(b.index)),
      DamageCategory.values,
    );
    expect(ServiceGroup.of(DamageCategory.carpentry), ServiceGroup.general);
    expect(
      ServiceGroup.of(DamageCategory.airConditioning).label,
      'Aircon maintenance',
    );
  });

  test('narrows to one service, its counts with it', () {
    final jobs = [
      ...workOrders,
      workOrder(
        'wo-5',
        created: DateTime(2026, 12, 8),
        category: DamageCategory.airConditioning,
        status: WorkOrderStatus.inProgress,
      ),
      workOrder(
        'wo-6',
        created: DateTime(2026, 12, 9),
        category: DamageCategory.carpentry,
      ),
    ];
    WorkOrderReport of(ServiceGroup? group) => WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: jobs,
      now: now,
      group: group,
    );

    final all = of(null).printable;
    expect(all.breakdowns.map((b) => b.title), ['By status', 'By service']);
    expect(all.breakdowns.last.counts, [
      ('Electrical', '1'),
      ('Aircon maintenance', '1'),
      ('Plumbing', '2'),
      ('General services', '1'),
    ]);
    final categories = all.tables.first;
    expect(categories.heading, 'By category');
    expect(categories.columns.map((c) => c.label).take(3), [
      'Category',
      'Work orders',
      WorkOrderStatus.pending.title,
    ]);
    expect(categories.rows, hasLength(DamageCategory.values.length));
    // Work orders, then every status: they add up.
    for (final row in categories.rows) {
      final counts = row.skip(1).map(int.parse).toList();
      expect(counts.first, counts.skip(1).fold(0, (a, b) => a + b));
    }

    final aircon = of(ServiceGroup.aircon);
    expect(aircon.workOrders.map((w) => w.id), ['wo-5']);
    expect(aircon.title, 'Monthly Work Order Report');
    expect(aircon.periodLabel, 'December 2026 · Aircon maintenance');
    expect(aircon.fileName, 'gsuhub-work-orders-aircon-monthly-2026-12-01.pdf');
    // One category: the figures above say it all.
    expect(aircon.printable.tables.single.title, 'Work orders');

    final general = of(ServiceGroup.general);
    expect(general.printable.tables.first.rows.map((row) => row.first), [
      'Structural',
      'Carpentry',
      'Cleaning and Sanitation',
      'General Maintenance',
    ]);
    expect(general.printable.breakdowns.single.title, 'By status');
  });

  test('says who asked for each, from the damage reports behind it', () {
    final report = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: workOrders,
      now: now,
      requestorNames: const {'rep-wo-1': 'Maria Santos'},
    );
    final table = report.printable.tables.last;
    final column = table.columns.indexWhere((c) => c.label == 'Requested by');
    expect(table.rows.map((row) => row[column]), ['Maria Santos', '', '']);
  });

  test('names itself and its file after the period', () {
    final month = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: workOrders,
      now: now,
    );
    expect(month.title, 'Monthly Work Order Report');
    expect(month.periodLabel, 'December 2026');
    expect(month.fileName, 'gsuhub-work-orders-monthly-2026-12-01.pdf');

    final week = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.weekly),
      workOrders: workOrders,
      now: now,
    );
    // Monday, December 7, to Sunday the 13th.
    expect(week.periodLabel, 'Dec 7 – 13, 2026');
    expect(week.fileName, 'gsuhub-work-orders-weekly-2026-12-07.pdf');
    // wo-2, raised the week before, is still open.
    expect(week.workOrders.map((w) => w.id), ['wo-2', 'wo-3']);
    expect((week.raised, week.carriedOver), (0, 2));
  });

  test('a year holds every month of it', () {
    final year = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.yearly),
      workOrders: workOrders,
      now: now,
    );
    expect(year.workOrders, hasLength(4));
    expect(year.raised, 4);
    expect(year.completed, 3);
  });

  test('a day is named by its date, a custom range plainly', () {
    final today = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.daily),
      workOrders: workOrders,
      now: now,
    );
    expect(today.title, 'Daily Work Order Report');
    expect(today.periodLabel, 'Fri, Dec 11, 2026');
    final custom = WorkOrderReport.of(
      period: DashboardPeriod(
        DashboardRange.custom,
        customDays: DateTimeRange(
          start: DateTime(2026, 12),
          end: DateTime(2026, 12, 10),
        ),
      ),
      workOrders: workOrders,
      now: now,
    );
    expect(custom.title, 'Work Order Report');
    expect(custom.periodLabel, 'Dec 1 – 10, 2026');
  });

  test('prints what it shows: figures, counts and every work order', () {
    final month = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: workOrders,
      now: now,
    );
    final printable = month.printable;
    expect(printable.title, month.title);
    expect(printable.fileName, month.fileName);
    expect(printable.figures.map((f) => f.label), [
      'Raised',
      'Carried over from earlier',
      'Completed',
      'Not yet completed',
      'Overdue',
      'Average days to complete',
    ]);
    expect(printable.breakdowns.map((b) => b.title), [
      'By status',
      'By service',
    ]);
    final table = printable.tables.last;
    expect(table.rows, hasLength(month.workOrders.length));
    expect(
      table.rows.every((row) => row.length == table.columns.length),
      isTrue,
    );
  });

  test('builds a PDF, with work orders and without', () async {
    for (final list in [workOrders, const <WorkOrder>[]]) {
      final bytes = await PrintableReportPdf.build(
        WorkOrderReport.of(
          period: const DashboardPeriod(DashboardRange.monthly),
          workOrders: list,
          now: now,
        ).printable,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });
}
