import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/data/live_sync.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/category_donut.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/person_avatar.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/themed_svg.dart';
import '../../../shells/admin/onboarding_tour.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../damage_reports/presentation/stuck_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import 'dashboard_edit_panel.dart';
import 'dashboard_layout.dart';
import 'dashboard_period.dart';
import 'dashboard_providers.dart';
import 'widgets/activity_feed.dart';
import 'widgets/priority_chart.dart';

/// Admin dashboard (Figma node `196:534`; reworked 2026-12-01).
///
/// Every number here comes from the database through the repositories,
/// and every count reads the same reports ([DashboardScope]): the Total
/// card, the status breakdown, the category donut and the priority chart
/// agree by construction. The mockup's values — 148, 42 Reports,
/// #RP-2023-089, the 45/25/15/15 category split — are illustrative and
/// appear nowhere in this code.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  /// From this content width the page has two columns: the reports on
  /// the left, the category and activity cards on the right.
  static const double twoColumnsFrom = 1100;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The administrator's arrangement (2026-12-02): which widgets, in
    // what order, saved with their account.
    final layout = ref.watch(dashboardLayoutProvider);
    final editing = ref.watch(dashboardEditingProvider);

    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= twoColumnsFrom;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: 'Dashboard',
                subtitle: 'What needs attention across campus right now.',
              ),
              const SizedBox(height: 16),
              const _DashboardToolbar(),
              if (editing) ...[
                const SizedBox(height: 16),
                const DashboardEditPanel(),
              ],
              const SizedBox(height: 24),
              if (layout.visible.isEmpty)
                const _AllHidden()
              else
                ...arrange(layout.visible, wide: isWide),
            ],
          );
        },
      ),
    );
  }

  /// [visible] laid out (2026-12-02). On a wide screen a full-width
  /// widget runs across the page, and the main and side widgets between
  /// two of them share a row: the main column beside a 300-wide side
  /// column, as the page was drawn. Overdue and workload, when next to
  /// each other, share a line. On a narrow screen, one under another.
  static List<Widget> arrange(
    List<DashboardWidget> visible, {
    required bool wide,
  }) {
    final out = <Widget>[];
    void add(Widget widget) {
      if (out.isNotEmpty) out.add(const SizedBox(height: 32));
      out.add(widget);
    }

    if (!wide) {
      add(_column(visible));
      return out;
    }
    final main = <DashboardWidget>[];
    final side = <DashboardWidget>[];
    void flush() {
      if (main.isEmpty && side.isEmpty) return;
      if (main.isEmpty || side.isEmpty) {
        add(_column([...main, ...side]));
      } else {
        add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _column(main)),
              const SizedBox(width: 16),
              SizedBox(width: 300, child: _column(side)),
            ],
          ),
        );
      }
      main.clear();
      side.clear();
    }

    for (final widget in visible) {
      switch (widget.zone) {
        case DashboardZone.full:
          flush();
          add(_build(widget));
        case DashboardZone.main:
          main.add(widget);
        case DashboardZone.side:
          side.add(widget);
      }
    }
    flush();
    return out;
  }

  static Widget _column(List<DashboardWidget> widgets) {
    final children = <Widget>[];
    for (var i = 0; i < widgets.length; i++) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 16));
      final widget = widgets[i];
      final next = i + 1 < widgets.length ? widgets[i + 1] : null;
      if (widget.halfWidth && (next?.halfWidth ?? false)) {
        children.add(_HalfPair(left: _build(widget), right: _build(next!)));
        i++;
      } else {
        children.add(_build(widget));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  static Widget _build(DashboardWidget widget) => switch (widget) {
    DashboardWidget.summary => KeyedSubtree(
      // What the first-time tour points at (2026-12-02).
      key: TourTargets.dashboardCards,
      child: const _StatusSummary(),
    ),
    DashboardWidget.recentReports => const _RecentReportsCard(),
    DashboardWidget.overdue => const _OverdueCard(),
    DashboardWidget.workload => const _WorkloadCard(),
    DashboardWidget.buildings => const _BuildingsCard(),
    DashboardWidget.categories => const _CategoryCard(),
    DashboardWidget.activity => const _ActivityCard(),
    DashboardWidget.priority => const _PriorityCard(),
  };
}

/// Two widgets side by side where there is room, one under the other
/// where there is not.
class _HalfPair extends StatelessWidget {
  const _HalfPair({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth >= 640
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              Expanded(child: right),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 16), right],
          ),
  );
}

/// Every widget hidden: the way back.
class _AllHidden extends ConsumerWidget {
  const _AllHidden();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Nothing on the dashboard',
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Every widget is hidden. Press Edit dashboard to show some again.',
            style: AppTextStyles.bodySmall,
          ),
        ),
        TextButton(
          onPressed: () =>
              ref.read(dashboardEditingProvider.notifier).set(editing: true),
          child: const Text('Edit dashboard'),
        ),
      ],
    ),
  );
}

/// The Total card, the count for every status adding up to it, and the
/// reports left out of it (2026-12-01).
///
/// The page used to split the total into three cards (Needs Review, In
/// Progress, Completed), each grouping several statuses, so nobody could
/// see how the numbers added up, and the reports outside the total were
/// nowhere. Now each status has its own count, in its own colour, with
/// the sum written out; rejected, merged and archived reports are shown
/// apart and say why they are not counted.
class _StatusSummary extends ConsumerWidget {
  const _StatusSummary();

  /// Where the Total card and the closed-out card sit beside the
  /// breakdown rather than above and below it.
  static const double sideBySideFrom = 900;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(dashboardCountsProvider);
    final period = ref.watch(dashboardPeriodProvider);
    final resolved = counts.value?.fold((data) => data, (_) => null);
    final loading = counts.isLoading;
    final failed = counts.hasError || (counts.value?.isFailure ?? false);

    Widget? trend(int? current, int? previous, {bool? upIsGood}) =>
        current == null || previous == null
        ? null
        : TrendLine(
            current: current,
            previous: previous,
            versus: period.previousLabel,
            upIsGood: upIsGood,
          );

    final total = StatCard(
      label: 'Total reports',
      value: resolved?.total,
      accent: AppColors.statAccentTotal,
      icon: Icons.assignment_outlined,
      definition:
          'Every report filed in the period, from Pending to Closed: the '
          'same reports the status breakdown, Reports by Category and '
          'Reports by Priority count. Rejected, merged and archived '
          'reports are not counted. Opens them on Damage Reports.',
      footer: trend(resolved?.total, resolved?.previousTotal),
      onTap: () => openReports(context, ref, DashboardScope.counted.toSet()),
      isLoading: loading,
      hasError: failed,
    );

    final needsReview = resolved?.needsReview;
    final review = StatCard(
      label: 'Needs review',
      value: needsReview,
      accent: AppColors.statusUnderReviewInk,
      icon: Icons.rate_review_outlined,
      definition:
          'Reports filed in the period that are Pending or Under Review: '
          'waiting for an administrator. Opens them on Damage Reports.',
      alert: (needsReview ?? 0) > 0 ? 'Action needed' : null,
      footer: trend(
        needsReview,
        resolved?.previousNeedsReview,
        upIsGood: false,
      ),
      onTap: () =>
          openReports(context, ref, DashboardScope.needsReview.toSet()),
      isLoading: loading,
      hasError: failed,
    );

    // Waiting too long in one status now, whatever the period, as the
    // Overdue card is (2026-12-01); the limits are in Settings.
    final stuckCount = ref.watch(stuckReportsProvider).length;
    final stuck = StatCard(
      label: 'Stuck reports',
      value: failed || loading ? null : stuckCount,
      accent: AppColors.statusWorkingInk,
      icon: Icons.hourglass_bottom_rounded,
      definition:
          'Reports waiting longer than Settings allows in one status, now: '
          'Pending, Under Review with no change, Assigned with the work not '
          'started (in working days), or In Progress past the schedule '
          'date. Opens them on Damage Reports.',
      alert: stuckCount > 0 ? 'Follow up' : null,
      // Read from the same reports as the cards above: loading and failing
      // with them, never a zero it could not know.
      isLoading: loading,
      hasError: failed,
      onTap: () => context.go(RoutePaths.adminReportsWith({'stuck': '1'})),
    );

    final breakdown = SectionCard(
      title: 'Reports by status',
      subtitle: 'Every status in the report lifecycle, adding up to the total.',
      child: AsyncValueView<DashboardCounts>(
        value: counts,
        loading: Skeleton.lines(lines: 4),
        onRetry: () => refreshDashboard(ref),
        data: (counts) => _StatusBreakdown(counts: counts),
      ),
    );

    final closedOut = SectionCard(
      title: 'Closed out',
      subtitle: 'Not in the total.',
      child: AsyncValueView<DashboardCounts>(
        value: counts,
        loading: Skeleton.lines(),
        onRetry: () => refreshDashboard(ref),
        data: (counts) => _ClosedOutList(counts: counts),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // The three numbers in a row across the page, then the breakdown
        // with the closed-out reports beside it (2026-12-05: they were a
        // column beside the breakdown, leaving it a tall empty card).
        if (constraints.maxWidth < sideBySideFrom) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              total,
              const SizedBox(height: AppSpacing.gap),
              review,
              const SizedBox(height: AppSpacing.gap),
              stuck,
              const SizedBox(height: AppSpacing.gap),
              breakdown,
              const SizedBox(height: AppSpacing.gap),
              closedOut,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: total),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(child: review),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(child: stuck),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.gap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: breakdown),
                const SizedBox(width: AppSpacing.gap),
                SizedBox(width: 300, child: closedOut),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// One tile per counted status, in lifecycle order, then a bar in the
/// statuses' colours and the sum written out.
class _StatusBreakdown extends StatelessWidget {
  const _StatusBreakdown({required this.counts});

  final DashboardCounts counts;

  @override
  Widget build(BuildContext context) {
    const statuses = DashboardScope.counted;
    final total = counts.total;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Eight across where the chips fit, then two rows of four (the
        // lifecycle reads on), then pairs.
        final columns = constraints.maxWidth >= 8 * 136
            ? 8
            : constraints.maxWidth >= 4 * 124
            ? 4
            : 2;
        const gap = 12.0;
        final tileWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: gap,
              runSpacing: 20,
              children: [
                for (final status in statuses)
                  SizedBox(
                    width: tileWidth,
                    child: _StatusTile(
                      status: status,
                      count: counts.byStatus[status]!,
                      note:
                          status == ReportStatus.approved &&
                              counts.scheduled > 0
                          ? '${counts.scheduled} scheduled'
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _StatusBar(counts: counts),
            const SizedBox(height: 10),
            // The arithmetic, in the tiles' order, so the total is seen
            // to be the sum.
            Text(
              '${[for (final status in statuses) counts.byStatus[status]].join(' + ')}'
              ' = $total report${total == 1 ? '' : 's'}',
              key: const ValueKey('status-sum'),
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One status's count; pressed, it opens Damage Reports filtered to that
/// status in the dashboard's period (2026-12-01).
class _StatusTile extends ConsumerWidget {
  const _StatusTile({required this.status, required this.count, this.note});

  final ReportStatus status;
  final int count;
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    label:
        '${_title(status)}: $count${note == null ? '' : ', $note'}. '
        'Opens these reports.',
    excludeSemantics: true,
    child: InkWell(
      key: ValueKey('status-tile-${status.id}'),
      onTap: () => openReports(context, ref, {status}),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusChip.report(status),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: AppTextStyles.statValue.copyWith(fontSize: 26),
            ),
            if (note != null)
              Text(note!, style: AppTextStyles.tableCellCaption)
            else
              // Keeps the tiles in a row level with one that has a note.
              Text(' ', style: AppTextStyles.tableCellCaption),
          ],
        ),
      ),
    ),
  );

  /// "Under review": the label in sentence case, for screen readers.
  static String _title(ReportStatus status) =>
      status.label[0] + status.label.substring(1).toLowerCase();
}

/// The total as one bar, each status its share in its own colour.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.counts});

  final DashboardCounts counts;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: ColoredBox(
          color: AppColors.trackBackground,
          child: Row(
            children: [
              for (final status in DashboardScope.counted)
                if (counts.byStatus[status]! > 0)
                  Flexible(
                    flex: counts.byStatus[status]!,
                    child: ColoredBox(
                      color: StatusLook.of(status).ink,
                      child: const SizedBox.expand(),
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Rejected, merged and archived, each with its count, and why none of
/// them is in the total.
class _ClosedOutList extends ConsumerWidget {
  const _ClosedOutList({required this.counts});

  final DashboardCounts counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final way in ClosedOut.values) ...[
        InkWell(
          // Archived reports are the archive's list; the others, a status.
          onTap: () => way == ClosedOut.archived
              ? openReports(context, ref, const {}, archived: true)
              : openReports(context, ref, {way.status}),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: Row(
              key: ValueKey('closed-out-${way.name}'),
              children: [
                StatusChip.report(way.status),
                const Spacer(),
                Text(
                  '${counts.closedOut[way]}',
                  style: AppTextStyles.tableCellStrong,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      Text(
        'These ended without the work being done, or were archived, so '
        'they are left out of the total and the charts.',
        style: AppTextStyles.tableCellCaption,
      ),
    ],
  );
}

class _RecentReportsCard extends ConsumerWidget {
  const _RecentReportsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Recent reports',
    dividerUnderHeader: true,
    contentPadding: EdgeInsets.zero,
    trailing: TextButton(
      onPressed: () => context.go(RoutePaths.adminReports),
      child: Text(
        'View all',
        style: AppTextStyles.buttonLabel.copyWith(color: AppColors.primary),
      ),
    ),
    child: AsyncValueView<List<DamageReport>>(
      value: ref.watch(recentReportsProvider),
      isEmpty: (reports) => reports.isEmpty,
      emptyMessage:
          'No damage reports in this period. Choose a longer period above.',
      emptyIcon: Icons.assignment_outlined,
      onRetry: () => refreshDashboard(ref),
      data: (reports) => LayoutBuilder(
        builder: (context, constraints) => AppDataTable<DamageReport>(
          rows: reports,
          columns: RecentReportsColumns.fitting(
            constraints.maxWidth,
            onOpen: (report) =>
                context.go(RoutePaths.adminReportDetailFor(report.id)),
          ),
        ),
      ),
    ),
  );
}

/// The Recent Reports table's columns (2026-12-01): the Damage Reports
/// page's Priority, Date Submitted and Reporter as well, the same cells.
/// Where the card is narrower than they all need, the least important go
/// first: Reporter, then Location, then Date Submitted; what is left
/// scrolls sideways if it still does not fit.
abstract final class RecentReportsColumns {
  static final DateFormat _date = DateFormat('MMM d, y');

  /// The room a stretching column needs before it is worth showing: a
  /// building's name or a person's on a line or two, not broken mid-word.
  /// Wider than [AppDataTable.minFlexibleWidth], which is the least before
  /// the table scrolls.
  static const double comfortableFlexWidth = 100;

  /// The width [columns] need to read comfortably.
  static double comfortableWidthOf(
    List<AppTableColumn<DamageReport>> columns,
  ) =>
      48 +
      columns.fold<double>(
        0,
        (sum, c) => sum + (c.width ?? comfortableFlexWidth * c.flex),
      );

  /// The columns that fit [width] comfortably, the least important left
  /// out first.
  static List<AppTableColumn<DamageReport>> fitting(
    double width, {
    required void Function(DamageReport report) onOpen,
  }) {
    final all = _all(onOpen);
    const dropOrder = ['Reporter', 'Location', 'Date Submitted'];
    var columns = all;
    for (var dropped = 0; ; dropped++) {
      if (comfortableWidthOf(columns) <= width || dropped == dropOrder.length) {
        return columns;
      }
      final drop = dropOrder.take(dropped + 1).toSet();
      columns = [
        for (final column in all)
          if (!drop.contains(column.label)) column,
      ];
    }
  }

  static List<AppTableColumn<DamageReport>> _all(
    void Function(DamageReport report) onOpen,
  ) => [
    AppTableColumn(
      label: 'Report ID',
      width: 110,
      cell: (report) => Text(
        DisplayId.report(report.id),
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.monoIdentifier,
      ),
    ),
    AppTableColumn(
      label: 'Facility / Issue',
      flex: 2,
      cell: (report) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            report.title,
            style: AppTextStyles.tableCellStrong,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            categoryLabel(report.category),
            style: AppTextStyles.tableCellCaption,
          ),
        ],
      ),
    ),
    AppTableColumn(
      label: 'Location',
      cell: (report) => Text(
        report.facilityName ?? report.locationDescription ?? '—',
        style: AppTextStyles.tableCell,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    AppTableColumn(
      label: 'Reporter',
      cell: (report) => Text(
        report.reporterName,
        style: AppTextStyles.tableCell,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    AppTableColumn(
      label: 'Priority',
      width: 110,
      cell: (report) => PriorityChip(
        level: report.effectivePriority,
        confirmed: report.isPriorityConfirmed,
      ),
    ),
    AppTableColumn(
      label: 'Status',
      width: 150,
      cell: (report) => StatusChip.report(report.status),
    ),
    AppTableColumn(
      label: 'Date Submitted',
      width: 110,
      cell: (report) => Text(
        _date.format(report.submittedAt.toLocal()),
        style: AppTextStyles.tableCell,
      ),
    ),
    AppTableColumn(
      label: 'Actions',
      width: 72,
      alignment: Alignment.center,
      cell: (report) => IconButton(
        tooltip: 'Open the report',
        onPressed: () => onOpen(report),
        icon: SvgPicture.asset(
          colorMapper: themedSvgColors,
          'assets/icons/action_view.svg',
          width: 22,
          height: 15,
          colorFilter: ColorFilter.mode(AppColors.textMuted, BlendMode.srcIn),
        ),
      ),
    ),
  ];
}

/// Open work orders past their target date (2026-12-01): how many, and the
/// latest few, each opening its report.
class _OverdueCard extends ConsumerWidget {
  const _OverdueCard();

  /// How many are listed; the rest are counted.
  static const int shown = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overdue = ref.watch(overdueWorkOrdersProvider);
    final count = overdue.value?.fold((list) => list.length, (_) => null);
    return SectionCard(
      title: 'Overdue reports',
      subtitle: 'Work orders past their target date now, whatever the period.',
      trailing: count == null || count == 0
          ? null
          : _CountBadge(count: count, alert: true),
      child: AsyncValueView<List<WorkOrder>>(
        value: overdue,
        loading: Skeleton.lines(),
        isEmpty: (list) => list.isEmpty,
        emptyIcon: Icons.event_available_outlined,
        emptyMessage: 'No overdue reports. Every open job is on schedule.',
        onRetry: () => refreshDashboard(ref),
        data: (list) {
          final now = clock.now();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final workOrder in list.take(shown))
                _OverdueRow(workOrder: workOrder, now: now),
              if (list.length > shown)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.go(RoutePaths.adminWorkOrders),
                    child: Text('and ${list.length - shown} more'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _OverdueRow extends StatelessWidget {
  const _OverdueRow({required this.workOrder, required this.now});

  final WorkOrder workOrder;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = workOrder.daysOverdueAt(now);
    final reportId = workOrder.reportIds.isEmpty
        ? null
        : workOrder.reportIds.first;
    final due = DateFormat('MMM d').format(workOrder.scheduledFor!.toLocal());
    return InkWell(
      onTap: () => context.go(
        reportId == null
            ? RoutePaths.adminWorkOrderDetailFor(workOrder.id)
            : RoutePaths.adminReportDetailFor(reportId),
      ),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workOrder.title,
                    style: AppTextStyles.tableCellStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      if (reportId != null) DisplayId.report(reportId),
                      ?workOrder.facilityName,
                      'due $due',
                    ].join(' · '),
                    style: AppTextStyles.tableCellCaption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$days day${days == 1 ? '' : 's'} late',
              style: AppTextStyles.tableCellStrong.copyWith(
                color: AppColors.statusRejectedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Each utility person's open work orders, the freest first, so the
/// administrator sees who can take the next job (2026-12-01).
class _WorkloadCard extends ConsumerWidget {
  const _WorkloadCard();

  /// How many people are listed; the Personnel page has everyone.
  static const int shown = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Utility personnel workload',
    subtitle: 'Open work orders each person holds now.',
    trailing: TextButton(
      onPressed: () => context.go(RoutePaths.adminPersonnel),
      child: Text(
        'View all',
        style: AppTextStyles.buttonLabel.copyWith(color: AppColors.primary),
      ),
    ),
    child: AsyncValueView<List<StaffLoad>>(
      value: ref.watch(staffWorkloadProvider),
      loading: Skeleton.lines(lines: 4),
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.engineering_outlined,
      emptyMessage: 'No active utility personnel. Approve their accounts in User Accounts.',
      onRetry: () => refreshDashboard(ref),
      data: (list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final load in list.take(shown)) _WorkloadRow(load: load),
        ],
      ),
    ),
  );
}

class _WorkloadRow extends StatelessWidget {
  const _WorkloadRow({required this.load});

  final StaffLoad load;

  @override
  Widget build(BuildContext context) {
    final held = load.held.length;
    final availability = load.availability;
    return Semantics(
      container: true,
      label:
          '${load.person.fullName}: ${availability.label}, '
          '$held open work order${held == 1 ? '' : 's'}, '
          '${load.completedInPeriod} done in the period',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            PersonAvatar(fullName: load.person.fullName, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    load.person.fullName,
                    style: AppTextStyles.tableCellStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      ?load.person.specialization?.assignedPersonnelLabel,
                      availability.label,
                    ].join(' · '),
                    style: AppTextStyles.tableCellCaption.copyWith(
                      color: availability.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  // The period's own measure (2026-12-01): what they
                  // finished in it. The badge is what they hold now.
                  Text(
                    '${load.completedInPeriod} done in the period',
                    style: AppTextStyles.tableCellCaption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Tooltip(
              message: '$held open work order${held == 1 ? '' : 's'} now',
              child: _CountBadge(count: held),
            ),
          ],
        ),
      ),
    );
  }
}

/// A count in a small rounded badge: red when it is an alert.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, this.alert = false});

  final int count;
  final bool alert;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 28),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: alert ? AppColors.statusRejectedFill : AppColors.trackBackground,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      '$count',
      textAlign: TextAlign.center,
      style: AppTextStyles.tableCellStrong.copyWith(
        color: alert ? AppColors.statusRejectedInk : AppColors.textPrimary,
      ),
    ),
  );
}

class _CategoryCard extends ConsumerWidget {
  const _CategoryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref
        .watch(dashboardCountsProvider)
        .value
        ?.fold((counts) => counts.total, (_) => null);
    return SectionCard(
      title: 'Reports by category',
      subtitle: total == null
          ? 'The reports in the total.'
          : 'The $total report${total == 1 ? '' : 's'} in the total.',
      child: AsyncValueView<List<CategorySlice>>(
        value: ref.watch(reportsByCategoryProvider),
        isEmpty: (slices) => slices.isEmpty,
        emptyMessage:
            'No reports to chart in this period. Choose a longer period above.',
        emptyIcon: Icons.donut_large_outlined,
        onRetry: () => refreshDashboard(ref),
        data: (slices) => CategoryDonut(slices: slices),
      ),
    );
  }
}

class _ActivityCard extends ConsumerWidget {
  const _ActivityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Recent activity',
    child: AsyncValueView(
      value: ref.watch(recentActivityProvider),
      isEmpty: (entries) => entries.isEmpty,
      emptyMessage: 'No recorded activity yet. Actions on reports and work orders show here.',
      emptyIcon: Icons.history,
      onRetry: () => refreshDashboard(ref),
      data: (entries) => ActivityFeed(entries: entries),
    ),
  );
}

/// The design's "Monthly Report Volume by Building" (`196:781`) read 0
/// on every bar: it compared this month with last, per building, and a
/// campus unit files a handful of reports a month. Replaced on
/// 2026-11-15 (§35) by the reports at each priority; since 2026-12-01 it
/// counts the same reports as the total, finished ones in green.
class _PriorityCard extends ConsumerWidget {
  const _PriorityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Reports by priority',
    subtitle:
        'The reports in the total, by priority level. The pale part of a '
        'bar still waits for an administrator to confirm the level; the '
        'green part is finished.',
    trailing: const PriorityChartLegend(),
    contentPadding: const EdgeInsets.fromLTRB(33, 8, 33, 33),
    child: AsyncValueView<List<PriorityCount>>(
      value: ref.watch(reportsByPriorityProvider),
      isEmpty: (counts) => counts.every((count) => count.total == 0),
      emptyMessage:
          'No reports to count in this period. Choose a longer period above.',
      emptyIcon: Icons.bar_chart_outlined,
      onRetry: () => refreshDashboard(ref),
      data: (counts) => PriorityChart(counts: counts),
    ),
  );
}

/// Open reports by building, in the period (2026-12-02): a ranked list
/// rather than pins on the campus map, which is on Damage Reports and
/// would be heavy for a summary. Pressing a building opens Damage Reports
/// filtered to it, for the same period.
class _BuildingsCard extends ConsumerWidget {
  const _BuildingsCard();

  /// The most buildings listed; the rest are counted underneath.
  static const int shown = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Open reports by building',
    subtitle:
        'Filed in the period and still open. Press a building to see its '
        'reports.',
    child: AsyncValueView<List<BuildingLoad>>(
      value: ref.watch(buildingLoadsProvider),
      loading: Skeleton.lines(lines: 4),
      isEmpty: (loads) => loads.isEmpty,
      emptyIcon: Icons.apartment_outlined,
      emptyMessage:
          'No open reports in this period. Choose a longer period above.',
      onRetry: () => refreshDashboard(ref),
      data: (loads) {
        final most = loads.first.open;
        final open = {
          for (final status in ReportStatus.values)
            if (status.isOpen) status,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final load in loads.take(shown))
              _BuildingRow(
                load: load,
                share: most == 0 ? 0 : load.open / most,
                onOpen: load.buildingId == null
                    ? null
                    : () => openReports(
                        context,
                        ref,
                        open,
                        buildingId: load.buildingId,
                      ),
              ),
            if (loads.length > shown)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'And ${loads.length - shown} more buildings. Damage Reports '
                  'lists them all.',
                  style: AppTextStyles.bodySmall,
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _BuildingRow extends StatelessWidget {
  const _BuildingRow({
    required this.load,
    required this.share,
    required this.onOpen,
  });

  final BuildingLoad load;

  /// Its count against the busiest building's, 0 to 1.
  final double share;

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final count = '${load.open} open';
    return Semantics(
      button: onOpen != null,
      label: '${load.name}: $count',
      excludeSemantics: true,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                SizedBox(
                  // The name's share of a narrow card, up to 190.
                  width: (constraints.maxWidth * 0.4).clamp(0.0, 190.0),
                  child: Text(
                    load.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tableCell.copyWith(
                      color: onOpen == null
                          ? AppColors.textMuted
                          : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(
                      children: [
                        Container(height: 10, color: AppColors.trackBackground),
                        FractionallySizedBox(
                          widthFactor: share.clamp(0.02, 1.0),
                          child: Container(
                            height: 10,
                            color: AppColors.statAccentTotal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 64,
                  child: Text(
                    count,
                    textAlign: TextAlign.end,
                    style: AppTextStyles.tableCell,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens Damage Reports showing [statuses] filed in the dashboard's
/// period, through the address, so the link can be shared and Back
/// returns here (2026-12-01). [archived] opens the archive instead.
void openReports(
  BuildContext context,
  WidgetRef ref,
  Set<ReportStatus> statuses, {
  bool archived = false,
  String? buildingId,
}) {
  final period = ref.read(dashboardPeriodProvider);
  final now = dashboardNow();
  final view = ReportsView(
    statuses: statuses,
    submittedFrom: period.startOf(now),
    // Up to now for a rolling period; a picked range has its own end.
    submittedTo: period.range == DashboardRange.custom
        ? period.endOf(now)
        : null,
    archived: archived,
    buildingId: buildingId,
  );
  context.go(RoutePaths.adminReportsWith(view.toQuery()));
}

/// The period the dashboard counts, and how fresh what it shows is.
class _DashboardToolbar extends StatelessWidget {
  const _DashboardToolbar();

  @override
  Widget build(BuildContext context) => const Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 16,
    runSpacing: 12,
    children: [
      Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [_PeriodChooser(), _SyncStatus()],
      ),
      _EditButton(),
    ],
  );
}

/// Edit dashboard, and Done while editing (2026-12-02).
class _EditButton extends ConsumerWidget {
  const _EditButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = ref.watch(dashboardEditingProvider);
    void toggle() =>
        ref.read(dashboardEditingProvider.notifier).set(editing: !editing);
    return editing
        ? FilledButton.icon(
            onPressed: toggle,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Done'),
          )
        : OutlinedButton.icon(
            onPressed: toggle,
            icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
            label: const Text('Edit dashboard'),
          );
  }
}

/// Today / 7 days / 30 days / Custom (2026-12-01). The whole dashboard
/// counts the chosen period; the choice is remembered per browser.
class _PeriodChooser extends ConsumerWidget {
  const _PeriodChooser();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final controller = ref.read(dashboardPeriodProvider.notifier);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        // Smaller, never cut, on a phone-width window.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: _segments(context, period, controller),
        ),
        if (period.range == DashboardRange.custom)
          Text(
            period.describe(dashboardNow()),
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _segments(
    BuildContext context,
    DashboardPeriod period,
    DashboardPeriodController controller,
  ) => SegmentedButton<DashboardRange>(
    key: const ValueKey('dashboard-period'),
    showSelectedIcon: false,
    segments: [
      for (final range in DashboardRange.values)
        ButtonSegment(
          value: range,
          label: Text(range.label),
          icon: range == DashboardRange.custom
              ? const Icon(Icons.date_range_outlined, size: 18)
              : null,
        ),
    ],
    selected: {period.range},
    onSelectionChanged: (choice) async {
      final range = choice.single;
      if (range != DashboardRange.custom) {
        controller.set(DashboardPeriod(range));
        return;
      }
      final now = dashboardNow();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: DateTime(now.year, now.month, now.day),
        initialDateRange:
            period.customDays ??
            DateTimeRange(
              start: DateTime(now.year, now.month, now.day - 29),
              end: DateTime(now.year, now.month, now.day),
            ),
        helpText: 'Count reports filed between',
      );
      if (picked != null) {
        controller.set(
          DashboardPeriod(DashboardRange.custom, customDays: picked),
        );
      }
    },
  );
}

/// "Updated just now", "Updated 2 min ago", or "Reconnecting…" while the
/// live connection is down, with Refresh to read everything again
/// through LiveSync (2026-12-01).
class _SyncStatus extends ConsumerStatefulWidget {
  const _SyncStatus();

  @override
  ConsumerState<_SyncStatus> createState() => _SyncStatusState();
}

class _SyncStatusState extends ConsumerState<_SyncStatus> {
  Timer? _tick;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    // "2 min ago" moves on its own.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final sync = ref.read(liveSyncProvider);
    ref.invalidate(recentActivityProvider);
    final ok = await sync.refreshWatched();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not refresh everything. Check the connection; the '
            'dashboard keeps trying on its own.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(liveSyncProvider);
    return ValueListenableBuilder<LiveSyncStatus>(
      valueListenable: sync.status,
      builder: (context, status, _) {
        final reconnecting = status.everConnected && !status.connected;
        final read = status.lastReadAt;
        final text = reconnecting
            ? 'Reconnecting…'
            : read == null
            ? 'Connecting…'
            : 'Updated ${updatedAgo(read, clock.now())}';
        final color = reconnecting
            ? AppColors.statusWorkingInk
            : AppColors.textSecondary;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              reconnecting ? Icons.sync_problem_rounded : Icons.wifi_rounded,
              size: 16,
              color: color,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  key: const ValueKey('dashboard-sync-status'),
                  style: AppTextStyles.bodySmall.copyWith(color: color),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _refreshing ? null : _refresh,
              icon: _refreshing
                  ? const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        );
      },
    );
  }
}

/// "just now", "2 min ago", "at 3:05 PM", "on Nov 30, 3:05 PM".
String updatedAgo(DateTime at, DateTime now) {
  final elapsed = now.difference(at);
  if (elapsed.inMinutes < 1) return 'just now';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
  final local = at.toLocal();
  return DateUtils.isSameDay(local, now.toLocal())
      ? 'at ${DateFormat('h:mm a').format(local)}'
      : 'on ${DateFormat('MMM d, h:mm a').format(local)}';
}
