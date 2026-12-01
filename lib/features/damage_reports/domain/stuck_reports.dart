import '../../../core/enums/report_status.dart';
import '../../../core/enums/work_order_status.dart';
import '../../classification/data/models/stuck_report_limits.dart';
import '../../work_orders/data/models/work_order.dart';
import '../data/models/damage_report.dart';

/// Why a report counts as stuck (2026-12-01).
enum StuckReason {
  pending('Pending'),
  underReview('Under Review with no change'),
  notStarted('Assigned, work not started'),
  pastSchedule('In Progress past its schedule date');

  const StuckReason(this.label);

  final String label;
}

/// A stuck report: why, and for how many working days past its limit
/// (zero for work past its schedule date, which is counted in days late
/// on the dashboard's Overdue card instead).
class StuckReport {
  const StuckReport(this.reason, this.workingDays);

  final StuckReason reason;

  /// Working days it has waited, not counting the day it started waiting.
  final int workingDays;

  /// "Pending for 4 working days (limit 2)".
  String describe(StuckReportLimits limits) => switch (reason) {
    StuckReason.pending =>
      'Pending for $workingDays working days (limit ${limits.pendingDays})',
    StuckReason.underReview =>
      'Under Review with no change for $workingDays working days '
          '(limit ${limits.underReviewDays})',
    StuckReason.notStarted =>
      'Assigned, work not started for $workingDays working days '
          '(limit ${limits.assignedDays})',
    StuckReason.pastSchedule => 'In Progress past its schedule date',
  };
}

/// Working days strictly after [from]'s day, up to and including [to]'s:
/// 1 the next working day. Saturdays, Sundays and [holidays] (dates
/// without times) are skipped.
int workingDaysBetween(DateTime from, DateTime to, Set<DateTime> holidays) {
  final start = from.toLocal();
  final end = to.toLocal();
  var day = DateTime(start.year, start.month, start.day + 1);
  final last = DateTime(end.year, end.month, end.day);
  var count = 0;
  while (!day.isAfter(last)) {
    if (day.weekday != DateTime.saturday &&
        day.weekday != DateTime.sunday &&
        !holidays.contains(day)) {
      count++;
    }
    day = DateTime(day.year, day.month, day.day + 1);
  }
  return count;
}

/// Whether [report] is stuck at [now], and why; null when it is not
/// (2026-12-01). [workOrder] is the report's work order, when it has one.
///
/// Pending: since it was filed. Under Review: since its last change,
/// as the report keeps no time it entered review. Assigned with the work
/// not started: since the work order was made. In Progress: once the
/// work order's schedule date has passed ([WorkOrder.isOverdueAt]).
/// Archived reports are never stuck.
StuckReport? stuckReportOf(
  DamageReport report, {
  required WorkOrder? workOrder,
  required StuckReportLimits limits,
  required Set<DateTime> holidays,
  required DateTime now,
}) {
  if (report.isArchived) return null;
  StuckReport? over(StuckReason reason, DateTime since, int limit) {
    final days = workingDaysBetween(since, now, holidays);
    return days > limit ? StuckReport(reason, days) : null;
  }

  return switch (report.status) {
    ReportStatus.submitted => over(
      StuckReason.pending,
      report.submittedAt,
      limits.pendingDays,
    ),
    ReportStatus.underReview => over(
      StuckReason.underReview,
      report.updatedAt,
      limits.underReviewDays,
    ),
    ReportStatus.assigned
        when workOrder != null && workOrder.status == WorkOrderStatus.pending =>
      over(StuckReason.notStarted, workOrder.createdAt, limits.assignedDays),
    ReportStatus.inProgress
        when workOrder != null && workOrder.isOverdueAt(now) =>
      const StuckReport(StuckReason.pastSchedule, 0),
    _ => null,
  };
}
