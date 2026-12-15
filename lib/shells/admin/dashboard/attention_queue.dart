import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../features/damage_reports/data/models/damage_report.dart';
import '../../../features/damage_reports/domain/stuck_reports.dart';
import '../../../features/damage_reports/presentation/report_providers.dart';
import '../../../features/damage_reports/presentation/stuck_providers.dart';
import '../../../features/dashboard/presentation/dashboard_providers.dart';
import '../../../features/dashboard/presentation/dashboard_screen.dart'
    show openReports;
import '../../../features/work_orders/data/models/work_order.dart';
import '../shell/shell_icon.dart';
import 'dashboard_async.dart';
import 'dashboard_card.dart';
import 'dashboard_row.dart';
import 'status_chip.dart';

/// Which of the queue's items are shown.
enum AttentionFilter {
  all('All'),
  overdue('Overdue'),
  stuck('Stuck'),
  review('Needs review');

  const AttentionFilter(this.label);

  final String label;
}

/// One thing that needs someone: an overdue work order, a stuck report,
/// a report waiting for review. Built here, for the page, from what the
/// dashboard already reads; nothing is asked of the database for it.
class AttentionItem {
  const AttentionItem({
    required this.kind,
    required this.id,
    required this.reportKey,
    required this.title,
    required this.detail,
    required this.signal,
    required this.signalText,
    required this.route,
  });

  final AttentionFilter kind;

  /// The row's own id: the work order's, or the report's.
  final String id;

  /// The report it is about (or the work order, when it has none): an
  /// item about a report already listed higher is not listed again in All.
  final String reportKey;

  final String title;

  /// "#DR-F1QKCF · Main Library · due Dec 1": the record's number first,
  /// so two reports with the same title and building can be told apart
  /// (2026-12-09).
  final String detail;

  /// The chip at the row's end.
  final Widget signal;

  /// The chip's words, for screen readers.
  final String signalText;

  final String route;
}

/// The queue's three lists, each as long as its count on the page: the
/// Overdue card's work orders, the Stuck number's reports, the Needs
/// review number's reports.
class AttentionLists {
  const AttentionLists({
    required this.overdue,
    required this.stuck,
    required this.review,
  });

  /// Overdue work orders, the latest first (as [overdueWorkOrdersProvider]
  /// gives them); stuck reports, the longest waiting first; reports
  /// waiting for review, the oldest first.
  factory AttentionLists.from({
    required List<WorkOrder> overdue,
    required Map<String, StuckReport> stuck,
    required List<DamageReport> allReports,
    required List<DamageReport> counted,
    required DateTime now,
  }) {
    final byId = {for (final report in allReports) report.id: report};
    final day = DateFormat('MMM d');

    final overdueItems = [
      for (final workOrder in overdue)
        () {
          final reportId = workOrder.reportIds.isEmpty
              ? null
              : workOrder.reportIds.first;
          final days = workOrder.daysOverdueAt(now);
          final late = '$days day${days == 1 ? '' : 's'} late';
          return AttentionItem(
            kind: AttentionFilter.overdue,
            id: 'work-order:${workOrder.id}',
            reportKey: reportId ?? 'work-order:${workOrder.id}',
            title: workOrder.title,
            detail: [
              reportId == null
                  ? DisplayId.workOrder(workOrder.id)
                  : DisplayId.report(reportId),
              ?workOrder.facilityName,
              if (workOrder.scheduledFor != null)
                'due ${day.format(workOrder.scheduledFor!.toLocal())}',
            ].join(' · '),
            signal: ToneChip(label: late, tone: DashTone.danger),
            signalText: late,
            route: reportId == null
                ? RoutePaths.adminWorkOrderDetailFor(workOrder.id)
                : RoutePaths.adminReportDetailFor(reportId),
          );
        }(),
    ];

    final stuckEntries =
        [
          for (final entry in stuck.entries)
            if (byId[entry.key] != null) (byId[entry.key]!, entry.value),
        ]..sort((a, b) {
          final byDays = b.$2.workingDays.compareTo(a.$2.workingDays);
          return byDays != 0
              ? byDays
              : a.$1.submittedAt.compareTo(b.$1.submittedAt);
        });
    final stuckItems = [
      for (final (report, why) in stuckEntries)
        () {
          final text = why.reason == StuckReason.pastSchedule
              ? 'Stuck, past its date'
              : 'Stuck ${why.workingDays} working day${why.workingDays == 1 ? '' : 's'}';
          return AttentionItem(
            kind: AttentionFilter.stuck,
            id: report.id,
            reportKey: report.id,
            title: report.title,
            detail: [
              DisplayId.report(report.id),
              ?_place(report),
              _stuckWhy(why.reason),
            ].join(' · '),
            signal: ToneChip(label: text, tone: DashTone.waiting),
            signalText: text,
            route: RoutePaths.adminReportDetailFor(report.id),
          );
        }(),
    ];

    final waiting = [
      for (final report in counted)
        if (DashboardScope.needsReview.contains(report.status)) report,
    ]..sort((a, b) => a.submittedAt.compareTo(b.submittedAt));
    final reviewItems = [
      for (final report in waiting)
        AttentionItem(
          kind: AttentionFilter.review,
          id: report.id,
          reportKey: report.id,
          title: report.title,
          detail: [
            DisplayId.report(report.id),
            ?_place(report),
            _filed(report.submittedAt, now),
          ].join(' · '),
          signal: DashboardStatusChip(report.status),
          signalText: statusName(report.status),
          route: RoutePaths.adminReportDetailFor(report.id),
        ),
    ];

    return AttentionLists(
      overdue: overdueItems,
      stuck: stuckItems,
      review: reviewItems,
    );
  }

  final List<AttentionItem> overdue;
  final List<AttentionItem> stuck;
  final List<AttentionItem> review;

  /// Everything, the most pressing first: every overdue work order, then
  /// the stuck reports, then those waiting for review; a report already
  /// listed higher is not listed again.
  List<AttentionItem> get all {
    final seen = {for (final item in overdue) item.reportKey};
    return [
      ...overdue,
      for (final item in [...stuck, ...review])
        if (seen.add(item.reportKey)) item,
    ];
  }

  List<AttentionItem> of(AttentionFilter filter) => switch (filter) {
    AttentionFilter.all => all,
    AttentionFilter.overdue => overdue,
    AttentionFilter.stuck => stuck,
    AttentionFilter.review => review,
  };

  static String? _place(DamageReport report) =>
      report.facilityName ?? report.locationDescription;

  /// Why it is stuck, in the page's words (the data's own labels are
  /// listed for review, not changed).
  static String _stuckWhy(StuckReason reason) => switch (reason) {
    StuckReason.pending => 'pending too long',
    StuckReason.underReview => 'under review, no change',
    StuckReason.notStarted => 'assigned, work not started',
    StuckReason.pastSchedule => 'in progress past its date',
  };

  static String _filed(DateTime at, DateTime now) {
    final days = DateUtils.dateOnly(now.toLocal())
        .difference(DateUtils.dateOnly(at.toLocal()))
        .inDays;
    return switch (days) {
      <= 0 => 'filed today',
      1 => 'filed yesterday',
      _ => 'filed $days days ago',
    };
  }
}

/// "Needs attention" (2026-12-04): the dashboard's hero. Overdue work,
/// stuck reports and reports waiting for review in one list, the most
/// pressing first, with a chip for each kind and its count. Every row
/// opens what it is about; each kind's footer opens the full list.
///
/// Edit dashboard's "Overdue reports" entry shows or hides it.
class AttentionQueue extends ConsumerStatefulWidget {
  const AttentionQueue({super.key});

  /// The most rows listed; the list scrolls inside past about eight, and
  /// a kind's footer opens the rest.
  static const int listed = 25;

  @override
  ConsumerState<AttentionQueue> createState() => _AttentionQueueState();
}

class _AttentionQueueState extends ConsumerState<AttentionQueue> {
  AttentionFilter _filter = AttentionFilter.all;

  @override
  Widget build(BuildContext context) {
    final overdue = ref.watch(overdueWorkOrdersProvider);
    final split = ref.watch(dashboardReportsProvider);
    final reports = ref.watch(reportsStreamProvider);
    final stuck = ref.watch(stuckReportsProvider);

    final loading = overdue.isLoading || split.isLoading || reports.isLoading;
    final overdueList = overdue.value?.fold((list) => list, (_) => null);
    final counted = split.value?.fold((data) => data.counted, (_) => null);
    final all = reports.value?.fold((list) => list, (_) => null);
    final failed =
        !loading && (overdueList == null || counted == null || all == null);

    final lists = overdueList == null || counted == null || all == null
        ? null
        : AttentionLists.from(
            overdue: overdueList,
            stuck: stuck,
            allReports: all,
            counted: counted,
            now: clock.now(),
          );

    final Widget body;
    if (lists == null) {
      body = failed
          ? DashboardInlineError(
              message:
                  failureOf(overdue) ?? failureOf(split) ?? failureOf(reports),
              onRetry: () => refreshDashboard(ref),
            )
          : const _QueueSkeleton();
    } else {
      final items = lists.of(_filter);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (items.isEmpty)
            DashboardNote(_emptyMessage(_filter))
          else
            _QueueList(items: items.take(AttentionQueue.listed).toList()),
          ?_footer(context, lists, items.length),
        ],
      );
    }

    return DashboardCard(
      title: 'Needs attention',
      subtitle: 'Overdue and stuck count now; needs review counts the period.',
      contentPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
            ),
            child: Semantics(
              container: true,
              label: 'Show',
              child: Wrap(
                spacing: DashMetrics.controlGap,
                runSpacing: DashMetrics.controlGap,
                children: [
                  for (final filter in AttentionFilter.values)
                    _FilterChip(
                      key: ValueKey('attention-filter-${filter.name}'),
                      label: filter.label,
                      count: lists?.of(filter).length,
                      selected: _filter == filter,
                      onPressed: () => setState(() => _filter = filter),
                    ),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: DashColors.divider),
          body,
        ],
      ),
    );
  }

  static String _emptyMessage(AttentionFilter filter) => switch (filter) {
    AttentionFilter.all => 'Nothing needs attention. Every report is moving.',
    AttentionFilter.overdue =>
      'No overdue reports. Every open job is on schedule.',
    AttentionFilter.stuck => 'No stuck reports. Each is within its limits.',
    AttentionFilter.review => 'No reports waiting for review in this period.',
  };

  /// Each kind's way to its full list, where the queue may not hold all.
  Widget? _footer(BuildContext context, AttentionLists lists, int count) {
    final (String, VoidCallback)? action = switch (_filter) {
      AttentionFilter.all => null,

      AttentionFilter.overdue => (
        'All overdue work in Work Orders',
        () => context.go(RoutePaths.adminWorkOrders),
      ),
      AttentionFilter.stuck => (
        'All stuck reports in Work Order Reports',
        () => context.go(RoutePaths.adminReportsWith({'stuck': '1'})),
      ),
      AttentionFilter.review => (
        'All waiting for review in Work Order Reports',
        () => openReports(context, ref, DashboardScope.needsReview.toSet()),
      ),
    };
    final shownAll =
        _filter == AttentionFilter.all && count > AttentionQueue.listed;
    if (action == null && !shownAll) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(height: 1, thickness: 1, color: DashColors.divider),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DashMetrics.cardPadding - DashMetrics.controlGap,
            vertical: DashMetrics.controlGap,
          ),
          child: action == null
              ? Padding(
                  padding: const EdgeInsets.all(DashMetrics.controlGap),
                  child: Text(
                    'Showing ${AttentionQueue.listed} of $count. Choose a '
                    'kind above to open its full list.',
                    style: DashText.caption,
                  ),
                )
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DashboardCardAction(
                    label: action.$1,
                    onPressed: action.$2,
                  ),
                ),
        ),
      ],
    );
  }
}

/// The rows, in a list that scrolls inside the surface past
/// [DashMetrics.listMaxHeight].
class _QueueList extends StatefulWidget {
  const _QueueList({required this.items});

  final List<AttentionItem> items;

  @override
  State<_QueueList> createState() => _QueueListState();
}

class _QueueListState extends State<_QueueList> {
  /// The list's own, shared with its Scrollbar: without one the Scrollbar
  /// looks for the page's primary controller, which this list is not
  /// attached to, and scrolling it threw.
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    Widget row(AttentionItem item) => DashboardRow(
      key: ValueKey('attention-${item.kind.name}-${item.id}'),
      semanticLabel:
          '${item.title}. ${item.detail}. ${item.signalText}. Opens it.',
      onTap: () => context.go(item.route),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.body.copyWith(fontWeight: FontWeight.w500),
                ),
                if (item.detail.isNotEmpty)
                  Text(
                    item.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashText.caption,
                  ),
              ],
            ),
          ),
          const SizedBox(width: DashMetrics.columnGap),
          item.signal,
        ],
      ),
    );

    final height = items.length * (DashMetrics.tableRow + 1);
    if (height <= DashMetrics.listMaxHeight) {
      return DashboardRows(rows: [for (final item in items) row(item)]);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: DashMetrics.listMaxHeight),
      child: Scrollbar(
        controller: _scroll,
        child: ListView.separated(
          controller: _scroll,
          itemCount: items.length,
          separatorBuilder: (_, _) =>
              Divider(height: 1, thickness: 1, color: DashColors.divider),
          itemBuilder: (context, i) => row(items[i]),
        ),
      ),
    );
  }
}

/// A filter chip: its kind, its count, chosen or not.
class _FilterChip extends StatefulWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String label;

  /// Null while the lists load.
  final int? count;

  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final count = widget.count;
    final ink = selected ? AppColors.primary : AppColors.textSecondary;
    final radius = BorderRadius.circular(DashMetrics.filterHeight / 2);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: count == null ? widget.label : '${widget.label}, $count',
      // The InkWell's own action is excluded with its text: given here,
      // or a screen reader could hear the chip and not press it.
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: radius,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: AnimatedContainer(
            duration: motionDuration(context, DashMetrics.stateDuration),
            curve: DashMetrics.stateCurve,
            height: DashMetrics.filterHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.filterPadding,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? DashColors.filterSelected
                  : _hovered
                  ? DashColors.hoverFill
                  : Colors.transparent,
              borderRadius: radius,
              border: Border.all(
                color: _focused && keyboardFocus
                    ? DashColors.focusRing
                    : selected
                    ? Colors.transparent
                    : DashColors.outline,
                width: _focused && keyboardFocus ? DashMetrics.focusRing : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: DashText.segment.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: DashMetrics.headerGap + 2),
                  Text(
                    '$count',
                    style: DashText.meta.copyWith(
                      color: selected ? AppColors.primary : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Four rows' shape while the lists load.
class _QueueSkeleton extends StatelessWidget {
  const _QueueSkeleton();

  @override
  Widget build(BuildContext context) => Skeleton(
    child: DashboardRows(
      rows: [
        for (var i = 0; i < 4; i++)
          const SizedBox(
            height: DashMetrics.tableRow,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: DashMetrics.cardPadding,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(height: 14, width: 220, radius: 4),
                        SizedBox(height: 6),
                        SkeletonBox(height: 12, width: 160, radius: 4),
                      ],
                    ),
                  ),
                  SkeletonBox(height: 24, width: 88, radius: 12),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
