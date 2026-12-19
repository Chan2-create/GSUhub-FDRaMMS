import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/damage_categories.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/priority_order.dart';
import '../../../core/utils/result.dart';
import '../../facilities/data/models/building.dart';
import '../../facilities/data/models/facility.dart';
import '../../facilities/presentation/facility_directory.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import '../data/models/damage_report.dart';
import '../domain/stuck_reports.dart';
import 'stuck_providers.dart';

/// Live feed of every report that is not a merged duplicate.
///
/// The single query behind the dashboard, the reports table and the
/// assignment queue. Firestore cannot filter on "official priority if set,
/// otherwise the requestor's", and paging server-side would need a cursor
/// per filter combination, so the screens narrow this list in memory. At
/// campus scale — one university's facility reports — that is a few
/// hundred documents, and one listener beats four disagreeing ones.
final reportsStreamProvider = StreamProvider<Result<List<DamageReport>>>(
  (ref) => ref.watch(damageReportRepositoryProvider).watchAll(),
);

/// One report, watched live so a review decision updates the detail view
/// without a refetch.
final reportByIdProvider = StreamProvider.family<Result<DamageReport>, String>(
  (ref, reportId) =>
      ref.watch(damageReportRepositoryProvider).watchById(reportId),
);

//// The columns the Damage Reports table sorts by (2026-12-01).
enum ReportSort {
  /// The default: reports not yet reviewed first, the newest on top
  /// (2026-12-10); then Critical first, the oldest first within a
  /// priority.
  priority,
  id,
  status,
  submitted,
  location,
}

/// What the Damage Reports table is currently showing.
///
/// Since 2026-12-01 it is also the page's address: [toQuery] and
/// [ReportsView.fromQuery] turn it into `/admin/reports?status=…` and
/// back, so a dashboard card opens the list already filtered, the link
/// can be shared, and Back returns to the filters before.
class ReportsView {
  const ReportsView({
    this.category,
    this.priority,
    this.statuses = const {},
    this.submittedFrom,
    this.submittedTo,
    this.buildingId,
    this.search = '',
    this.sort = ReportSort.priority,
    this.ascending = true,
    this.archived = false,
    this.page = 0,
    this.pageSize = defaultPageSize,
    this.stuckOnly = false,
  });

  /// The view a query string describes; anything unreadable is left out.
  factory ReportsView.fromQuery(Map<String, String> query) {
    T? pick<T extends Enum>(List<T> values, String? name) {
      for (final value in values) {
        if (value.name == name) return value;
      }
      return null;
    }

    DateTime? date(String? text) =>
        text == null ? null : DateTime.tryParse(text);
    final size = int.tryParse(query['size'] ?? '');

    return ReportsView(
      category: pick(DamageCategory.values, query['category']),
      priority: pick(PriorityLevel.values, query['priority']),
      statuses: {
        for (final name in (query['status'] ?? '').split(','))
          ?pick(ReportStatus.values, name),
      },
      submittedFrom: date(query['from']),
      submittedTo: date(query['to']),
      buildingId: query['building'],
      search: query['q'] ?? '',
      sort: pick(ReportSort.values, query['sort']) ?? ReportSort.priority,
      ascending: query['dir'] != 'desc',
      archived: query['archived'] == '1',
      page: ((int.tryParse(query['page'] ?? '') ?? 1) - 1).clamp(0, 9999),
      pageSize: pageSizes.contains(size) ? size! : defaultPageSize,
      stuckOnly: query['stuck'] == '1',
    );
  }

  final DamageCategory? category;
  final PriorityLevel? priority;

  /// Any of these statuses; every status when empty. The Status filter
  /// picks one; a dashboard card may ask for several ("Needs review" is
  /// Pending and Under Review).
  final Set<ReportStatus> statuses;

  /// Filed at or after this moment, when set.
  final DateTime? submittedFrom;

  /// Filed before this moment, when set.
  final DateTime? submittedTo;

  /// Reports from rooms in this building (the buildings table), when set.
  final String? buildingId;

  /// Matched against the report's number, title, description, location
  /// and reporter, ignoring case.
  final String search;

  final ReportSort sort;
  final bool ascending;

  /// The archive instead of the working list (2026-11-08): archived
  /// reports only, or none of them.
  final bool archived;

  /// Zero-based page index.
  final int page;

  /// Rows per page: one of [pageSizes].
  final int pageSize;

  /// Only reports waiting too long in one status (2026-12-01).
  final bool stuckOnly;

  static const int defaultPageSize = 10;
  static const List<int> pageSizes = [10, 25, 50];

  /// The one status filtered on, for the Status dropdown; null for none,
  /// or for several.
  ReportStatus? get status => statuses.length == 1 ? statuses.first : null;

  bool get hasFilters =>
      category != null ||
      priority != null ||
      statuses.isNotEmpty ||
      submittedFrom != null ||
      submittedTo != null ||
      buildingId != null ||
      search.trim().isNotEmpty ||
      stuckOnly;

  /// Whether [report] survives the current filters. [buildingOf] names
  /// the building of a report's room, for the Building filter.
  bool matches(
    DamageReport report, {
    String? Function(DamageReport report)? buildingOf,
    bool Function(DamageReport report)? isStuck,
  }) {
    if (stuckOnly && !(isStuck?.call(report) ?? false)) return false;
    if (report.isArchived != archived) return false;
    if (category != null && report.category != category) return false;
    if (priority != null && report.effectivePriority != priority) return false;
    if (statuses.isNotEmpty && !statuses.contains(report.status)) return false;
    final filed = report.submittedAt.toLocal();
    if (submittedFrom != null && filed.isBefore(submittedFrom!)) return false;
    if (submittedTo != null && !filed.isBefore(submittedTo!)) return false;
    if (buildingId != null && buildingOf?.call(report) != buildingId) {
      return false;
    }
    final term = search.trim().toLowerCase();
    if (term.isNotEmpty) {
      final haystack = [
        DisplayId.report(report.id),
        report.id,
        report.title,
        report.description,
        report.facilityName ?? '',
        report.locationDescription ?? '',
        report.reporterName,
      ].join('\n').toLowerCase();
      if (!haystack.contains(term)) return false;
    }
    return true;
  }

  /// The order the table lists reports in: [sort], then the default
  /// priority order to break ties. Sorted by priority (the default), the
  /// reports not yet reviewed come first ([newBeforeReviewed]) and the
  /// finished ones last ([openBeforeFinished]); a column the administrator
  /// sorts by orders everything by that column.
  int compare(DamageReport a, DamageReport b) {
    if (sort == ReportSort.priority) {
      final first = newBeforeReviewed(a, b);
      if (first != 0) return first;
      final open = openBeforeFinished(
        aOpen: a.status.isOpen,
        bOpen: b.status.isOpen,
      );
      if (open != 0) return open;
    }
    final primary = switch (sort) {
      ReportSort.priority => byPriorityThenOldest(a, b),
      ReportSort.id => DisplayId.report(a.id).compareTo(DisplayId.report(b.id)),
      ReportSort.status => a.status.index.compareTo(b.status.index),
      ReportSort.submitted => a.submittedAt.compareTo(b.submittedAt),
      ReportSort.location => _location(a).compareTo(_location(b)),
    };
    final ordered = ascending ? primary : -primary;
    return ordered != 0 ? ordered : byPriorityThenOldest(a, b);
  }

  static String _location(DamageReport report) =>
      (report.facilityName ?? report.locationDescription ?? '').toLowerCase();

  /// This view as a query string's parameters, leaving out the defaults.
  Map<String, String> toQuery() => {
    if (statuses.isNotEmpty)
      'status': [
        for (final status in ReportStatus.values)
          if (statuses.contains(status)) status.name,
      ].join(','),
    if (category != null) 'category': category!.name,
    if (priority != null) 'priority': priority!.name,
    'building': ?buildingId,
    if (search.trim().isNotEmpty) 'q': search.trim(),
    if (submittedFrom != null) 'from': _moment(submittedFrom!),
    if (submittedTo != null) 'to': _moment(submittedTo!),
    if (sort != ReportSort.priority) 'sort': sort.name,
    if (!ascending) 'dir': 'desc',
    if (archived) 'archived': '1',
    if (pageSize != defaultPageSize) 'size': '$pageSize',
    if (stuckOnly) 'stuck': '1',
    if (page > 0) 'page': '${page + 1}',
  };

  static String _moment(DateTime moment) =>
      moment.toLocal().toIso8601String().split('.').first;

  /// A copy with the given filters changed, back on the first page.
  ReportsView refine({
    Object? category = _keep,
    Object? priority = _keep,
    Set<ReportStatus>? statuses,
    Object? submittedFrom = _keep,
    Object? submittedTo = _keep,
    Object? buildingId = _keep,
    String? search,
    ReportSort? sort,
    bool? ascending,
    bool? archived,
    int? pageSize,
    bool? stuckOnly,
    int page = 0,
  }) => ReportsView(
    category: identical(category, _keep)
        ? this.category
        : category as DamageCategory?,
    priority: identical(priority, _keep)
        ? this.priority
        : priority as PriorityLevel?,
    statuses: statuses ?? this.statuses,
    submittedFrom: identical(submittedFrom, _keep)
        ? this.submittedFrom
        : submittedFrom as DateTime?,
    submittedTo: identical(submittedTo, _keep)
        ? this.submittedTo
        : submittedTo as DateTime?,
    buildingId: identical(buildingId, _keep)
        ? this.buildingId
        : buildingId as String?,
    search: search ?? this.search,
    sort: sort ?? this.sort,
    ascending: ascending ?? this.ascending,
    archived: archived ?? this.archived,
    pageSize: pageSize ?? this.pageSize,
    stuckOnly: stuckOnly ?? this.stuckOnly,
    page: page,
  );

  static const Object _keep = Object();

  @override
  bool operator ==(Object other) =>
      other is ReportsView && _sameQuery(other.toQuery(), toQuery());

  @override
  int get hashCode => Object.hashAllUnordered(
    toQuery().entries.map((e) => '${e.key}=${e.value}'),
  );

  static bool _sameQuery(Map<String, String> a, Map<String, String> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}

/// Filters and page for the reports table, held together so that changing
/// a filter always returns to the first page — a filtered list of three
/// results while sitting on page four would otherwise look empty.
class ReportsViewController extends Notifier<ReportsView> {
  @override
  ReportsView build() => const ReportsView();

  void setCategory(DamageCategory? category) =>
      state = state.refine(category: category);

  void setPriority(PriorityLevel? priority) =>
      state = state.refine(priority: priority);

  void setStatus(ReportStatus? status) =>
      state = state.refine(statuses: {?status});

  void setBuilding(String? buildingId) =>
      state = state.refine(buildingId: buildingId);

  void setSearch(String search) => state = state.refine(search: search);

  /// Sorts by [sort]: pressed again, the other way round.
  void sortBy(ReportSort sort) => state = state.refine(
    sort: sort,
    ascending: state.sort == sort ? !state.ascending : true,
  );

  void setPageSize(int size) => state = state.refine(pageSize: size);

  void setStuckOnly({required bool stuckOnly}) =>
      state = state.refine(stuckOnly: stuckOnly);

  /// Takes away the filed-between filter a dashboard link brought.
  void clearSubmitted() =>
      state = state.refine(submittedFrom: null, submittedTo: null);

  /// Every filter off; the sort, page size and archive stay.
  void clearFilters() => state = ReportsView(
    archived: state.archived,
    sort: state.sort,
    ascending: state.ascending,
    pageSize: state.pageSize,
  );

  /// Between the working list and the archive, on the first page.
  void setArchived({required bool archived}) =>
      state = state.refine(archived: archived);

  void setPage(int page) => state = state.refine(page: page);

  /// The view the page's address describes (a link, Back).
  void show(ReportsView view) {
    if (view != state) state = view;
  }
}

final reportsViewProvider =
    NotifierProvider<ReportsViewController, ReportsView>(
      ReportsViewController.new,
    );

/// The order of the Damage Reports list (2026-11-26, the adviser's
/// consultation): by priority, Critical, High, Medium, then Low; within
/// one priority the oldest first, so it is not left waiting behind newer
/// ones. The priority is the one the report is listed under: the official
/// one once confirmed, the requestor's until then. Changing a report's
/// priority moves it, since the list is live.
int byPriorityThenOldest(DamageReport a, DamageReport b) =>
    byPriorityThenOldestOf(
      a,
      b,
      priority: (report) => report.effectivePriority,
      since: (report) => report.submittedAt,
      id: (report) => report.id,
    );

/// New reports first (2026-12-10, the GSU Administrator's request): a
/// report not yet reviewed — still Pending, before anyone pressed Start
/// review — comes before every reviewed one, whatever its priority, the
/// newest on top, so an incoming report is never buried under older
/// Critical ones. Once its review starts it takes its place by priority
/// ([byPriorityThenOldest]). Zero when both are reviewed.
int newBeforeReviewed(DamageReport a, DamageReport b) {
  final aNew = a.status == ReportStatus.submitted;
  final bNew = b.status == ReportStatus.submitted;
  if (aNew != bNew) return aNew ? -1 : 1;
  if (!aNew) return 0;
  final newest = b.submittedAt.compareTo(a.submittedAt);
  return newest != 0 ? newest : a.id.compareTo(b.id);
}

/// Reports matching the current filters: new ones first, then the open
/// ones and the finished ones, each by priority and oldest first
/// ([newBeforeReviewed], [openBeforeFinished], [byPriorityThenOldest]).
final filteredReportsProvider =
    Provider<AsyncValue<Result<List<DamageReport>>>>((ref) {
      final view = ref.watch(reportsViewProvider);
      // Only read the rooms when the Building filter asks for them.
      final buildings = view.buildingId == null
          ? const <String, String>{}
          : ref.watch(roomBuildingsProvider);
      final stuck = view.stuckOnly
          ? ref.watch(stuckReportsProvider)
          : const <String, StuckReport>{};
      return ref
          .watch(reportsStreamProvider)
          .whenData(
            (result) => result.map(
              (reports) =>
                  reports
                      .where(
                        (report) => view.matches(
                          report,
                          buildingOf: (report) => buildings[report.facilityId],
                          isStuck: (report) => stuck.containsKey(report.id),
                        ),
                      )
                      .toList()
                    ..sort(view.compare),
            ),
          );
    });

/// Each room's building id, by the room's id (2026-12-01), for the
/// Building filter. A room saved before buildings existed carries only a
/// building name; it is matched to the building of that name.
final roomBuildingsProvider = Provider<Map<String, String>>((ref) {
  final rooms = switch (ref.watch(facilitiesStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => const <Facility>[],
  };
  final buildings = switch (ref.watch(buildingsProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => const <Building>[],
  };
  final byName = {
    for (final building in buildings) building.name.toLowerCase(): building.id,
  };
  return {
    for (final room in rooms)
      room.id: ?(room.buildingId ?? byName[room.buildingName.toLowerCase()]),
  };
});

/// Every room, live: the Building filter's lookup.
final facilitiesStreamProvider = StreamProvider<Result<List<Facility>>>(
  (ref) => ref.watch(facilityRepositoryProvider).watchFacilities(),
);

/// Who each report's work order is assigned to, by report id: the
/// Assigned To column (2026-12-01). Names come from the personnel list;
/// an account no longer listed shows as "Unknown".
final reportAssigneesProvider = Provider<Map<String, String>>((ref) {
  final workOrders = switch (ref.watch(workOrdersStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => const <WorkOrder>[],
  };
  final names = switch (ref.watch(personnelStreamProvider)) {
    AsyncData(value: Success(:final value)) => {
      for (final person in value) person.id: person.fullName,
    },
    _ => const <String, String>{},
  };
  return {
    for (final workOrder in workOrders)
      if (workOrder.assignedPersonnelIds.isNotEmpty)
        for (final reportId in workOrder.reportIds)
          reportId: [
            for (final id in workOrder.assignedPersonnelIds)
              names[id] ?? 'Unknown',
          ].join(', '),
  };
});

/// The current page of [filteredReportsProvider]: filtered and sorted
/// first, then cut into pages of the chosen size.
final reportsPageProvider = Provider<AsyncValue<Result<List<DamageReport>>>>((
  ref,
) {
  final view = ref.watch(reportsViewProvider);
  return ref
      .watch(filteredReportsProvider)
      .whenData(
        (result) => result.map((reports) {
          final start = view.page * view.pageSize;
          if (start >= reports.length) return const <DamageReport>[];
          final end = (start + view.pageSize).clamp(0, reports.length);
          return reports.sublist(start, end);
        }),
      );
});

// Reports awaiting assignment: approved, not yet tied to a work order.
final unassignedReportsProvider =
    Provider<AsyncValue<Result<List<DamageReport>>>>(
      (ref) => ref
          .watch(reportsStreamProvider)
          .whenData(
            (result) => result.map(
              (reports) => reports
                  .where((report) => report.awaitsAssignment)
                  .toList(growable: false),
            ),
          ),
    );

/// The four numbers above the reports table.
class ReportStats {
  const ReportStats({
    required this.totalOpen,
    required this.highPriority,
    required this.completedToday,
    this.averageResponse,
  });

  factory ReportStats._compute(
    List<DamageReport> reports,
    List<WorkOrder> workOrders,
    int totalOpen,
    int highPriority,
  ) {
    final now = DateTime.now();
    final windowStart = now.toUtc().subtract(responseWindow);
    final submittedAt = {
      for (final report in reports) report.id: report.submittedAt,
    };

    final responseTimes = <Duration>[];
    final completedToday = <String>{};

    for (final workOrder in workOrders) {
      if (!workOrder.createdAt.isBefore(windowStart)) {
        for (final reportId in workOrder.reportIds) {
          final submitted = submittedAt[reportId];
          // Guard against a clock skew that would make a work order look
          // as though it preceded the report it came from.
          if (submitted != null && !workOrder.createdAt.isBefore(submitted)) {
            responseTimes.add(workOrder.createdAt.difference(submitted));
          }
        }
      }

      final completedAt = workOrder.completedAt?.toLocal();
      if (completedAt != null && _isSameDay(completedAt, now)) {
        completedToday.addAll(workOrder.reportIds);
      }
    }

    return ReportStats(
      totalOpen: totalOpen,
      highPriority: highPriority,
      completedToday: completedToday.length,
      averageResponse: responseTimes.isEmpty
          ? null
          : Duration(
              microseconds:
                  responseTimes
                      .map((duration) => duration.inMicroseconds)
                      .reduce((a, b) => a + b) ~/
                  responseTimes.length,
            ),
    );
  }

  /// [workOrders] is null when the work-order feed failed or is still
  /// loading. The counts drawn from reports alone stay true; the two that
  /// need work orders report unknown rather than zero.
  factory ReportStats.from({
    required List<DamageReport> reports,
    required List<WorkOrder>? workOrders,
  }) {
    final open = reports.where((report) => report.status.isOpen);
    final highPriority = open
        .where((report) => report.effectivePriority.isHighOrAbove)
        .length;

    if (workOrders == null) {
      return ReportStats(
        totalOpen: open.length,
        highPriority: highPriority,
        completedToday: null,
      );
    }
    return ReportStats._compute(reports, workOrders, open.length, highPriority);
  }

  /// Everything still in the administrator's hands or being worked.
  final int totalOpen;

  /// Open reports whose effective priority is high or critical.
  final int highPriority;

  /// Reports whose work order was completed today. Null when the work
  /// orders could not be read — "we do not know" is not "none".
  final int? completedToday;

  /// Mean time from submission to work-order creation. Null when no
  /// report was assigned in the window — "no data yet" is not zero hours.
  final Duration? averageResponse;

  static const Duration responseWindow = Duration(days: 30);

  static const String responseDefinition =
      'Average time from a report being submitted to a work order being '
      'raised for it, over reports assigned in the last 30 days.';

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

final reportStatsProvider = Provider<AsyncValue<Result<ReportStats>>>((ref) {
  final workOrders = ref
      .watch(workOrdersStreamProvider)
      .value
      ?.fold((list) => list, (_) => null);

  return ref
      .watch(reportsStreamProvider)
      .whenData(
        (result) => result.map(
          (reports) =>
              ReportStats.from(reports: reports, workOrders: workOrders),
        ),
      );
});

/// "4.2h" — the compact form the stat card shows.
String formatResponseTime(Duration? duration) {
  if (duration == null) return '—';
  if (duration.inMinutes < 60) return '${duration.inMinutes}m';
  if (duration.inHours < 48) {
    return '${(duration.inMinutes / 60).toStringAsFixed(1)}h';
  }
  return '${(duration.inHours / 24).toStringAsFixed(1)}d';
}
