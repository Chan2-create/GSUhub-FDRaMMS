import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/damage_categories.dart';
import '../../../core/constants/table_names.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/audit_action.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/category_donut.dart';
import '../../audit/data/models/audit_log_entry.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../facilities/data/models/building.dart';
import '../../facilities/presentation/facility_directory.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_directory_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/widgets/personnel_assignment.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import 'dashboard_period.dart';

/// Which reports the dashboard counts: one rule, read by every count on
/// the page (2026-12-01).
///
/// The stat cards used to leave out merged, rejected and archived
/// reports while the category donut counted all of them, so the page
/// said 10 in one place and 11 in another. Now the cards, the status
/// breakdown, the donut and the priority chart all count
/// [DashboardReports.counted], so they cannot drift apart again.
///
/// Counted: every report still in the lifecycle or finished through it,
/// PENDING to CLOSED. Not counted: reports that ended without the work
/// being done (rejected, merged into another) or were archived, whether
/// by the ARCHIVED status or by an administrator's Archive. Those are
/// shown apart, as "closed out" ([ClosedOut]).
abstract final class DashboardScope {
  /// The statuses the dashboard counts, in lifecycle order: the status
  /// breakdown, one tile each.
  static const List<ReportStatus> counted = [
    ReportStatus.submitted,
    ReportStatus.underReview,
    ReportStatus.approved,
    ReportStatus.assigned,
    ReportStatus.inProgress,
    ReportStatus.onHold,
    ReportStatus.forReview,
    ReportStatus.completed,
    ReportStatus.closed,
  ];

  /// What waits for the administrator: the "Needs review" card.
  static const List<ReportStatus> needsReview = [
    ReportStatus.submitted,
    ReportStatus.underReview,
  ];

  /// Whether [report] is in the dashboard's count.
  static bool counts(DamageReport report) => closedOutOf(report) == null;

  /// How [report] left the count, or null when it is counted. An
  /// archived report counts as archived whatever its status was.
  static ClosedOut? closedOutOf(DamageReport report) {
    if (report.isArchived || report.status == ReportStatus.archived) {
      return ClosedOut.archived;
    }
    return switch (report.status) {
      ReportStatus.rejected => ClosedOut.rejected,
      ReportStatus.merged => ClosedOut.merged,
      _ => null,
    };
  }
}

/// A way a report leaves the dashboard's count.
enum ClosedOut {
  rejected(ReportStatus.rejected, 'Rejected'),
  merged(ReportStatus.merged, 'Merged'),
  archived(ReportStatus.archived, 'Archived');

  const ClosedOut(this.status, this.label);

  /// The status whose colour and icon it wears.
  final ReportStatus status;
  final String label;
}

/// Every report, split by [DashboardScope]: the ones the dashboard counts,
/// and how many left the count each way.
class DashboardReports {
  const DashboardReports({
    required this.counted,
    required this.closedOut,
    this.previousTotal,
    this.previousNeedsReview,
  });

  /// [reports] split by [DashboardScope], those filed within [period]
  /// (every report when it is null), with the period before it counted
  /// for the trends (2026-12-01).
  factory DashboardReports.from(
    List<DamageReport> reports, {
    DashboardPeriod? period,
    DateTime? now,
  }) {
    final at = now ?? dashboardNow();
    final counted = <DamageReport>[];
    final closedOut = {for (final way in ClosedOut.values) way: 0};
    var previousTotal = 0;
    var previousNeedsReview = 0;
    final previousEnd = period?.startOf(at);
    for (final report in reports) {
      final way = DashboardScope.closedOutOf(report);
      if (period != null && !period.includes(report.submittedAt, at)) {
        if (way == null && period.includesPrevious(report.submittedAt, at)) {
          previousTotal++;
          if (_awaitingReviewAt(report, previousEnd!)) previousNeedsReview++;
        }
        continue;
      }
      switch (way) {
        case null:
          counted.add(report);
        case final way:
          closedOut[way] = closedOut[way]! + 1;
      }
    }
    return DashboardReports(
      counted: counted,
      closedOut: closedOut,
      previousTotal: period == null ? null : previousTotal,
      previousNeedsReview: period == null ? null : previousNeedsReview,
    );
  }

  /// Whether [report] was still waiting for an administrator's review at
  /// [moment]: Pending or Under Review then, as Analytics reads it.
  static bool _awaitingReviewAt(DamageReport report, DateTime moment) {
    final reviewed = report.reviewedAt;
    return reviewed == null
        ? DashboardScope.needsReview.contains(report.status)
        : reviewed.isAfter(moment);
  }

  final List<DamageReport> counted;
  final Map<ClosedOut, int> closedOut;

  /// Reports counted in the period before this one; null with no period.
  final int? previousTotal;

  /// Of those, how many still waited for review when that period ended.
  final int? previousNeedsReview;
}

/// The one split every dashboard count reads: the reports filed in the
/// dashboard's period ([dashboardPeriodProvider]).
final dashboardReportsProvider = Provider<AsyncValue<Result<DashboardReports>>>(
  (ref) {
    final period = ref.watch(dashboardPeriodProvider);
    return ref
        .watch(reportsStreamProvider)
        .whenData(
          (result) => result.map(
            (reports) => DashboardReports.from(
              reports,
              period: period,
              now: dashboardNow(),
            ),
          ),
        );
  },
);

/// The Total card, the count for every status, and the closed-out counts.
class DashboardCounts {
  const DashboardCounts({
    required this.byStatus,
    required this.scheduled,
    required this.closedOut,
    this.previousTotal,
    this.previousNeedsReview,
  });

  factory DashboardCounts.from(DashboardReports reports) {
    final byStatus = {for (final status in DashboardScope.counted) status: 0};
    var scheduled = 0;
    for (final report in reports.counted) {
      byStatus[report.status] = byStatus[report.status]! + 1;
      if (report.isRescheduled) scheduled++;
    }
    return DashboardCounts(
      byStatus: byStatus,
      scheduled: scheduled,
      closedOut: reports.closedOut,
      previousTotal: reports.previousTotal,
      previousNeedsReview: reports.previousNeedsReview,
    );
  }

  /// The Total in the period before this one, for its trend.
  final int? previousTotal;

  /// Needs review in the period before this one, for its trend.
  final int? previousNeedsReview;

  /// Pending and Under Review: what waits for the administrator.
  int get needsReview => DashboardScope.needsReview.fold(
    0,
    (sum, status) => sum + byStatus[status]!,
  );

  /// Every status in [DashboardScope.counted], zeros included.
  final Map<ReportStatus, int> byStatus;

  /// APPROVED reports given a date because nobody was free (the faculty
  /// app's "Scheduled"). A part of the APPROVED count, not a status.
  final int scheduled;

  final Map<ClosedOut, int> closedOut;

  /// The sum of [byStatus]: the dashboard's total, by construction.
  int get total => byStatus.values.fold(0, (sum, n) => sum + n);
}

final dashboardCountsProvider = Provider<AsyncValue<Result<DashboardCounts>>>(
  (ref) => ref
      .watch(dashboardReportsProvider)
      .whenData((result) => result.map(DashboardCounts.from)),
);

/// The five most recent reports filed in the dashboard's period, for the
/// Recent Reports table. Archived ones are out of the console's lists
/// (2026-11-08). A list, not a count: a report rejected this morning is
/// still recent news.
final recentReportsProvider = Provider<AsyncValue<Result<List<DamageReport>>>>((
  ref,
) {
  final period = ref.watch(dashboardPeriodProvider);
  return ref
      .watch(reportsStreamProvider)
      .whenData(
        (result) => result.map((reports) {
          final now = dashboardNow();
          return reports
              .where(
                (report) =>
                    !report.isArchived &&
                    period.includes(report.submittedAt, now),
              )
              .take(5)
              .toList();
        }),
      );
});

/// The counted reports per damage category; the shares are of the same
/// total as the Total card.
///
/// Unclassified reports are counted under "Unclassified" rather than
/// dropped: manuscript §3.4 routes anything the keyword matcher cannot
/// place to the Administrator, so how many are waiting is exactly the kind
/// of thing this chart should surface.
final reportsByCategoryProvider =
    Provider<AsyncValue<Result<List<CategorySlice>>>>(
      (ref) => ref
          .watch(dashboardReportsProvider)
          .whenData(
            (result) => result.map((split) {
              final reports = split.counted;
              if (reports.isEmpty) return const <CategorySlice>[];

              final counts = <DamageCategory?, int>{};
              final waiting = <DamageCategory?, int>{};
              for (final report in reports) {
                final category = report.category;
                counts[category] = (counts[category] ?? 0) + 1;
                if (DashboardScope.needsReview.contains(report.status)) {
                  waiting[category] = (waiting[category] ?? 0) + 1;
                }
              }

              final ordered = counts.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));

              return [
                for (final entry in ordered)
                  CategorySlice(
                    label: entry.key?.label ?? 'Unclassified',
                    count: entry.value,
                    share: entry.value / reports.length,
                    category: entry.key,
                    notActedOn: waiting[entry.key] ?? 0,
                  ),
              ];
            }),
          ),
    );

/// One bar in "Reports by Priority".
class PriorityCount {
  const PriorityCount({
    required this.level,
    required this.confirmed,
    required this.unconfirmed,
    this.finished = 0,
  });

  final PriorityLevel level;

  /// Open reports whose official priority an administrator has set to
  /// [level].
  final int confirmed;

  /// Open reports at [level] by the system's recommendation or the
  /// requestor's own choice, with no official priority yet.
  final int unconfirmed;

  /// Completed or closed reports at [level]: counted, as in the total,
  /// and drawn apart so what is still open shows.
  final int finished;

  /// Still open at [level].
  int get open => confirmed + unconfirmed;

  int get total => open + finished;
}

/// The counted reports at each priority level, Critical first (§35).
///
/// Counted from the same split as the stat cards, so the four bars add up
/// to the Total card (2026-12-01) and move the moment a report does. The
/// level in force is `effectivePriority`, the administrator's decision
/// falling back to the recommendation and then to the requestor's choice,
/// which the model resolves in one place (§18).
final reportsByPriorityProvider =
    Provider<AsyncValue<Result<List<PriorityCount>>>>(
      (ref) => ref
          .watch(dashboardReportsProvider)
          .whenData(
            (result) => result.map((split) {
              final confirmed = <PriorityLevel, int>{};
              final unconfirmed = <PriorityLevel, int>{};
              final finished = <PriorityLevel, int>{};
              for (final report in split.counted) {
                final tally = !report.status.isOpen
                    ? finished
                    : report.isPriorityConfirmed
                    ? confirmed
                    : unconfirmed;
                final level = report.effectivePriority;
                tally[level] = (tally[level] ?? 0) + 1;
              }
              return [
                for (final level in PriorityLevel.values.reversed)
                  PriorityCount(
                    level: level,
                    confirmed: confirmed[level] ?? 0,
                    unconfirmed: unconfirmed[level] ?? 0,
                    finished: finished[level] ?? 0,
                  ),
              ];
            }),
          ),
    );

/// Open work orders past their target date, the latest first: the same
/// rule Analytics counts as overdue ([WorkOrder.isOverdueAt]). Archived
/// work orders are out of the console's lists.
final overdueWorkOrdersProvider = Provider<AsyncValue<Result<List<WorkOrder>>>>(
  (ref) => ref
      .watch(workOrdersStreamProvider)
      .whenData(
        (result) => result.map((workOrders) {
          final now = clock.now();
          return [
            for (final workOrder in workOrders)
              if (!workOrder.isArchived && workOrder.isOverdueAt(now))
                workOrder,
          ]..sort((a, b) => a.scheduledFor!.compareTo(b.scheduledFor!));
        }),
      ),
);

/// A utility person, the work orders they hold now, and how many they
/// finished in the dashboard's period.
class StaffLoad {
  const StaffLoad({
    required this.person,
    required this.held,
    this.completedInPeriod = 0,
  });

  final AppUser person;
  final List<WorkOrder> held;

  /// Signed off within the dashboard's period (2026-12-01).
  final int completedInPeriod;

  AssignmentAvailability get availability =>
      AssignmentAvailability.of(person, held: held.length);
}

/// Every active utility person with what they hold now, the freest
/// first: who can take the next job. The counts are the assignment
/// panels' own ([personnelWorkloadProvider]), so the dashboard and
/// "Assign" never disagree about who is busy.
final staffWorkloadProvider = Provider<AsyncValue<Result<List<StaffLoad>>>>((
  ref,
) {
  final workOrders = ref.watch(workOrdersStreamProvider);
  // The workload map reads the work orders' stream but shows nothing
  // while it loads or fails; this card says which.
  switch (workOrders) {
    case AsyncError(:final error, :final stackTrace):
      return AsyncError(error, stackTrace);
    case AsyncValue(hasValue: false):
      return const AsyncLoading();
    case AsyncValue(value: Error(:final failure)):
      return AsyncData(Result.failure(failure));
    default:
  }
  final held = ref.watch(personnelWorkloadProvider);
  final period = ref.watch(dashboardPeriodProvider);
  final now = dashboardNow();
  final completed = <String, int>{};
  for (final workOrder
      in workOrders.value?.fold((list) => list, (_) => const <WorkOrder>[]) ??
          const <WorkOrder>[]) {
    final at = workOrder.completedAt;
    if (workOrder.status != WorkOrderStatus.completed ||
        at == null ||
        !period.includes(at, now)) {
      continue;
    }
    for (final id in workOrder.assignedPersonnelIds) {
      completed[id] = (completed[id] ?? 0) + 1;
    }
  }
  return ref
      .watch(activeStaffProvider)
      .whenData(
        (result) => result.map((people) {
          final loads = [
            for (final person in people)
              StaffLoad(
                person: person,
                held: held[person.id] ?? const [],
                completedInPeriod: completed[person.id] ?? 0,
              ),
          ];
          int rank(StaffLoad load) => switch (load.availability) {
            AssignmentAvailability.available => 0,
            AssignmentAvailability.busy => 1,
            _ => 2,
          };
          loads.sort((a, b) {
            final byRank = rank(a).compareTo(rank(b));
            if (byRank != 0) return byRank;
            final byLoad = a.held.length.compareTo(b.held.length);
            if (byLoad != 0) return byLoad;
            return a.person.fullName.compareTo(b.person.fullName);
          });
          return loads;
        }),
      );
});

/// Recent activity feed.
///
/// Filtered to the lifecycle events an administrator would want to see —
/// a report arriving, a decision being taken, work finishing — rather than
/// every field edit the audit log records. Dumping the raw log would bury
/// "a critical report came in" under a dozen `updated` rows.
///
/// Reports and work orders only (2026-12-16), what the Report log covers:
/// its "See all in the Report log" opens that log, so a tool request shown
/// here could not be found there.
///
/// Live (2026-12-22): read again as entries are added, as the Audit Log
/// page is; it was read once, so new work only showed after a refresh.
final recentActivityProvider = StreamProvider<Result<List<AuditLogEntry>>>((
  ref,
) {
  // Pull more than is displayed (100), because the filter below discards
  // some of what comes back.
  final entries = ref.watch(auditLogRepositoryProvider).watchRecent();

  return entries.map(
    (result) => result.map(
      (entries) => entries
          .where(
            (entry) =>
                ReportLog.covers(entry) &&
                const {
                  AuditAction.created,
                  AuditAction.statusChanged,
                  AuditAction.assigned,
                  AuditAction.merged,
                }.contains(entry.action),
          )
          .take(3)
          .toList(),
    ),
  );
});

/// The Report log (2026-12-10, the GSU Administrator's request): what was
/// done to reports and work orders in the dashboard's period, newest
/// first, read from the audit log, so any past day, week, month, quarter
/// or year can be reviewed. [truncated] when the period held more than
/// [reportLogLimit] entries and only the newest are here.
class ReportLog {
  const ReportLog({required this.entries, this.truncated = false});

  /// The most entries one period reads.
  static const int reportLogLimit = 1000;

  /// The records the log is about: reports, and the work done on them.
  static bool covers(AuditLogEntry entry) =>
      entry.entityType == TableNames.damageReports ||
      entry.entityType == TableNames.workOrders;

  final List<AuditLogEntry> entries;
  final bool truncated;
}

final reportLogEntriesProvider = FutureProvider<Result<ReportLog>>((ref) async {
  final period = ref.watch(dashboardPeriodProvider);
  final now = dashboardNow();
  final result = await ref
      .watch(auditLogRepositoryProvider)
      .query(
        from: period.startOf(now),
        to: period.endOf(now),
        limit: ReportLog.reportLogLimit,
      );
  return result.map(
    (entries) => ReportLog(
      entries: [
        for (final entry in entries)
          if (ReportLog.covers(entry) && period.includes(entry.timestamp, now))
            entry,
      ]..sort((a, b) => b.timestamp.compareTo(a.timestamp)),
      truncated: entries.length >= ReportLog.reportLogLimit,
    ),
  );
});

/// The Report log's numbers for the period: reports submitted, reports
/// whose review began, and work orders completed. Each counts what
/// happened in the period, whenever the report was filed: a report filed
/// in March and finished in May counts as completed in May.
class ReportLogSummary {
  const ReportLogSummary({
    required this.submitted,
    required this.reviewed,
    required this.workCompleted,
    required this.reportsCompleted,
  });

  factory ReportLogSummary.from({
    required List<DamageReport> reports,
    required List<WorkOrder> workOrders,
    required DashboardPeriod period,
    required DateTime now,
  }) {
    bool within(DateTime? moment) =>
        moment != null && period.includes(moment, now);
    final finished = [
      for (final workOrder in workOrders)
        if (within(workOrder.completedAt)) workOrder,
    ];
    return ReportLogSummary(
      submitted: reports.where((r) => within(r.submittedAt)).length,
      reviewed: reports.where((r) => within(r.reviewedAt)).length,
      workCompleted: finished.length,
      reportsCompleted: {
        for (final workOrder in finished) ...workOrder.reportIds,
      }.length,
    );
  }

  final int submitted;
  final int reviewed;

  /// Work orders whose work was completed in the period.
  final int workCompleted;

  /// The reports those work orders were for.
  final int reportsCompleted;
}

final reportLogSummaryProvider = Provider<AsyncValue<Result<ReportLogSummary>>>(
  (ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final reports = ref.watch(reportsStreamProvider);
    final workOrders = ref.watch(workOrdersStreamProvider);
    return reports.whenData(
      (reportResult) => reportResult.map(
        (list) => ReportLogSummary.from(
          reports: list,
          workOrders:
              workOrders.value?.fold((all) => all, (_) => const []) ??
              const <WorkOrder>[],
          period: period,
          now: dashboardNow(),
        ),
      ),
    );
  },
);

/// Unread notification badge count for the signed-in user.
final unreadNotificationCountProvider =
    StreamProvider.family<Result<int>, String>(
      (ref, userId) =>
          ref.watch(notificationRepositoryProvider).watchUnreadCount(userId),
    );

/// Re-runs every dashboard query. Wired to the retry action on error
/// states.
void refreshDashboard(WidgetRef ref) {
  ref
    ..invalidate(reportsStreamProvider)
    ..invalidate(workOrdersStreamProvider)
    ..invalidate(recentActivityProvider)
    ..invalidate(reportLogEntriesProvider);
}

/// Category display labels, exposed so the donut legend and the table's
/// category subtitle read identically.
String categoryLabel(DamageCategory? category) =>
    category?.label ?? 'Unclassified';

/// Open reports in one building, for the dashboard's building list
/// (2026-12-02). [buildingId] is null for reports whose room is in no
/// known building.
class BuildingLoad {
  const BuildingLoad({
    required this.buildingId,
    required this.name,
    required this.open,
  });

  final String? buildingId;
  final String name;
  final int open;
}

/// The open reports among [counted], by building, most first; ties by
/// name. [buildingOf] gives a room's building id, [nameOf] a building's
/// name.
List<BuildingLoad> buildingLoadsOf(
  Iterable<DamageReport> counted, {
  required String? Function(String? facilityId) buildingOf,
  required String? Function(String buildingId) nameOf,
}) {
  final open = <String?, int>{};
  for (final report in counted) {
    if (!report.status.isOpen) continue;
    final building = buildingOf(report.facilityId);
    open[building] = (open[building] ?? 0) + 1;
  }
  return [
    for (final MapEntry(key: id, value: count) in open.entries)
      BuildingLoad(
        buildingId: id,
        name: id == null ? 'No building on record' : nameOf(id) ?? 'Building',
        open: count,
      ),
  ]..sort((a, b) {
    final byCount = b.open.compareTo(a.open);
    if (byCount != 0) return byCount;
    // Unplaced reports last among equals.
    if ((a.buildingId == null) != (b.buildingId == null)) {
      return a.buildingId == null ? 1 : -1;
    }
    return a.name.compareTo(b.name);
  });
}

/// The open reports filed in the dashboard's period, by building
/// (2026-12-02).
final buildingLoadsProvider = Provider<AsyncValue<Result<List<BuildingLoad>>>>((
  ref,
) {
  final rooms = ref.watch(roomBuildingsProvider);
  final names = {
    for (final building in switch (ref.watch(buildingsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Building>[],
    })
      building.id: building.name,
  };
  return ref
      .watch(dashboardReportsProvider)
      .whenData(
        (result) => result.map(
          (reports) => buildingLoadsOf(
            reports.counted,
            buildingOf: (facilityId) =>
                facilityId == null ? null : rooms[facilityId],
            nameOf: (id) => names[id],
          ),
        ),
      );
});
