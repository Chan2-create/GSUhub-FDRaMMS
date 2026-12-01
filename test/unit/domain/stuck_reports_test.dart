import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/features/classification/data/models/stuck_report_limits.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/domain/stuck_reports.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

/// Stuck reports (2026-12-01): working days, and each status's rule.
void main() {
  // Monday 30 November 2026 is a working day; Dec 5-6 are a weekend.
  final monday = DateTime(2026, 11, 30, 9);

  DamageReport report(
    ReportStatus status, {
    DateTime? filed,
    DateTime? changed,
  }) => DamageReport(
    id: 'r-1',
    reporterId: 'f',
    reporterName: 'Maria Santos',
    title: 'Lights',
    description: 'x',
    requestorPriority: PriorityLevel.medium,
    status: status,
    submittedAt: filed ?? monday,
    updatedAt: changed ?? filed ?? monday,
  );

  WorkOrder workOrder(WorkOrderStatus status, {DateTime? due}) => WorkOrder(
    id: 'wo-1',
    reportIds: const ['r-1'],
    title: 'Fix',
    description: 'x',
    category: DamageCategory.electrical,
    priority: PriorityLevel.medium,
    status: status,
    assignedPersonnelIds: const ['p-1'],
    scheduledFor: due,
    createdBy: 'admin-1',
    createdAt: monday,
    updatedAt: monday,
  );

  group('working days', () {
    test('count from the day after, skipping the weekend', () {
      // Mon → Fri: Tue, Wed, Thu, Fri.
      expect(workingDaysBetween(monday, DateTime(2026, 12, 4), {}), 4);
      // Mon → next Mon: the weekend is not counted.
      expect(workingDaysBetween(monday, DateTime(2026, 12, 7), {}), 5);
      expect(workingDaysBetween(monday, monday, {}), 0);
    });

    test('skip the holidays in Settings', () {
      expect(
        workingDaysBetween(monday, DateTime(2026, 12, 4), {DateTime(2026, 12)}),
        3,
      );
    });
  });

  StuckReport? stuck(DamageReport r, DateTime now, {WorkOrder? wo}) =>
      stuckReportOf(
        r,
        workOrder: wo,
        limits: StuckReportLimits.defaults,
        holidays: const {},
        now: now,
      );

  test('Pending is stuck after more than 2 working days', () {
    final r = report(ReportStatus.submitted);
    expect(stuck(r, DateTime(2026, 12, 2)), isNull); // 2 days
    final late = stuck(r, DateTime(2026, 12, 3)); // 3 days
    expect(late?.reason, StuckReason.pending);
    expect(late?.workingDays, 3);
    expect(
      late?.describe(StuckReportLimits.defaults),
      'Pending for 3 working days (limit 2)',
    );
  });

  test('Under Review counts from its last change', () {
    final r = report(
      ReportStatus.underReview,
      changed: DateTime(2026, 12, 2, 10),
    );
    expect(stuck(r, DateTime(2026, 12, 4)), isNull);
    expect(stuck(r, DateTime(2026, 12, 7))?.reason, StuckReason.underReview);
  });

  test('Assigned with the work not started, after more than 3', () {
    final r = report(ReportStatus.assigned);
    final pending = workOrder(WorkOrderStatus.pending);
    expect(stuck(r, DateTime(2026, 12, 3), wo: pending), isNull);
    expect(
      stuck(r, DateTime(2026, 12, 4), wo: pending)?.reason,
      StuckReason.notStarted,
    );
  });

  test('In Progress once its schedule date has passed', () {
    final r = report(ReportStatus.inProgress);
    final due = workOrder(
      WorkOrderStatus.inProgress,
      due: DateTime(2026, 12, 2),
    );
    expect(stuck(r, DateTime(2026, 12, 2, 17), wo: due), isNull);
    expect(
      stuck(r, DateTime(2026, 12, 3, 9), wo: due)?.reason,
      StuckReason.pastSchedule,
    );
  });

  test('approved, finished and archived reports are never stuck', () {
    final later = DateTime(2027);
    expect(stuck(report(ReportStatus.approved), later), isNull);
    expect(stuck(report(ReportStatus.closed), later), isNull);
    expect(
      stuck(report(ReportStatus.submitted).copyWith(archivedAt: monday), later),
      isNull,
    );
  });
}
