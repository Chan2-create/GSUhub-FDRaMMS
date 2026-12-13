import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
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

  test('a month holds what was raised or completed in it, oldest first', () {
    final report = WorkOrderReport.of(
      period: const DashboardPeriod(DashboardRange.monthly),
      workOrders: workOrders,
      now: now,
      personnelNames: const {'p-1': 'Juan Dela Cruz'},
    );

    expect(report.workOrders.map((w) => w.id), ['wo-1', 'wo-2', 'wo-3']);
    expect(report.raised, 2);
    expect(report.completed, 2);
    expect(report.notCompleted, 1);
    expect(report.overdue, 1);
    // 13 days for wo-1, 2 for wo-3.
    expect(report.averageDaysToComplete, 7.5);
    expect(report.byStatus[WorkOrderStatus.completed], 2);
    expect(report.byStatus[WorkOrderStatus.pending], 1);
    expect(report.byStatus[WorkOrderStatus.onHold], 0);
    expect(report.byCategory, {
      DamageCategory.plumbing: 2,
      DamageCategory.electrical: 1,
    });
    expect(report.assignees(workOrders[0]), 'Juan Dela Cruz');
    expect(report.assignees(workOrders[1]), 'Unassigned');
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
    expect(week.workOrders.map((w) => w.id), ['wo-3']);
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
      'Completed',
      'Not yet completed',
      'Overdue',
      'Average days to complete',
    ]);
    expect(printable.breakdowns.map((b) => b.title), [
      'By status',
      'By category',
    ]);
    final table = printable.tables.single;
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
