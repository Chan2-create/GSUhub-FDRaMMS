import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../shells/admin/dashboard/attention_queue.dart';
import '../../../shells/admin/dashboard/dashboard_async.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/dashboard_header.dart';
import '../../../shells/admin/dashboard/dashboard_page_layout.dart';
import '../../../shells/admin/dashboard/dashboard_row.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/recent_reports_table.dart';
import '../../../shells/admin/onboarding_tour.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../damage_reports/presentation/stuck_providers.dart';
import 'dashboard_edit_panel.dart';
import 'dashboard_layout.dart';
import 'dashboard_period.dart';
import 'dashboard_providers.dart';
import 'widgets/report_log.dart';

export '../../../shells/admin/dashboard/dashboard_header.dart' show updatedAgo;

/// Admin dashboard (2026-12-04, command center): the header, the key
/// numbers on the page, then what needs attention beside the team, the
/// latest reports and the period in charts ([DashboardPageLayout]).
///
/// Every number here comes from the database through the repositories,
/// and every count reads the same reports ([DashboardScope]): the Total,
/// the status breakdown, the category donut and the priority chart agree
/// by construction.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(dashboardLayoutProvider);
    final editing = ref.watch(dashboardEditingProvider);

    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: DashMetrics.pageMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DashboardHeader(),
              if (editing) ...[
                const SizedBox(height: DashMetrics.gutter),
                const DashboardEditPanel(),
              ],
              const SizedBox(height: DashMetrics.headerBottom),
              if (layout.visible.isEmpty)
                const _AllHidden()
              else
                DashboardPageLayout(visible: layout.visible, builder: _build),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _build(DashboardWidget widget, double width) =>
      switch (widget) {
        DashboardWidget.summary => KeyedSubtree(
          key: TourTargets.dashboardCards,
          child: const _StatusSummary(),
        ),
        DashboardWidget.recentReports => const _RecentReportsCard(),
        DashboardWidget.reportLog => const ReportLogCard(),

        DashboardWidget.overdue => const AttentionQueue(),
        // The team rail and Insights are built whole by the layout.
        DashboardWidget.statusBreakdown ||
        DashboardWidget.workload ||
        DashboardWidget.buildings ||
        DashboardWidget.categories ||
        DashboardWidget.activity ||
        DashboardWidget.priority => const SizedBox.shrink(),
      };
}

/// Every widget hidden: the way back.
class _AllHidden extends ConsumerWidget {
  const _AllHidden();

  @override
  Widget build(BuildContext context, WidgetRef ref) => DashboardCard(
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

/// The three key numbers at the top of the dashboard, on the page itself.
class _StatusSummary extends ConsumerWidget {
  const _StatusSummary();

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
        : KpiTrend(
            current: current,
            previous: previous,
            versus: period.previousLabel,
            upIsGood: upIsGood,
          );

    final total = KpiTile(
      label: 'Total reports',
      value: resolved?.total,
      definition:
          'Every report filed in the period, from Pending to Closed: the '
          'same reports the status breakdown, Reports by Category and '
          'Reports by Priority count. Rejected, merged and archived '
          'reports are not counted. Opens them on Work Order Reports.',
      footer: trend(resolved?.total, resolved?.previousTotal),
      onTap: () => openReports(context, ref, DashboardScope.counted.toSet()),
      isLoading: loading,
      hasError: failed,
    );

    final needsReview = resolved?.needsReview;
    final review = KpiTile(
      label: 'Needs review',
      value: needsReview,
      definition:
          'Reports filed in the period that are Pending or Under Review: '
          'waiting for an administrator. Opens them on Work Order Reports.',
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

    final stuckCount = ref.watch(stuckReportsProvider).length;
    final stuck = KpiTile(
      label: 'Stuck reports',
      value: failed || loading ? null : stuckCount,
      definition:
          'Reports waiting longer than Settings allows in one status, now: '
          'Pending, Under Review with no change, Assigned with the work not '
          'started (in working days), or In Progress past the schedule '
          'date. Opens them on Work Order Reports.',
      alert: stuckCount > 0 ? 'Follow up' : null,
      // Counted now, unlike the other two: said so where a trend would be.
      footer: const KpiNote('Now, whatever the period'),
      isLoading: loading,
      hasError: failed,
      onTap: () => context.go(RoutePaths.adminReportsWith({'stuck': '1'})),
    );

    return KpiStrip(children: [total, review, stuck]);
  }
}

/// "Recently filed": the five latest reports in the period, each row
/// opening its report, and View all for the rest.
class _RecentReportsCard extends ConsumerWidget {
  const _RecentReportsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentReportsProvider);
    final list = recent.value?.fold((list) => list, (_) => null);
    void open(DamageReport report) =>
        context.go(RoutePaths.adminReportDetailFor(report.id));
    return DashboardCard(
      title: 'Recently filed',
      contentPadding: EdgeInsets.zero,
      trailing: DashboardCardAction(
        label: 'View all',
        onPressed: () => context.go(RoutePaths.adminReports),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: DashMetrics.bodyGap),
        child: recent.isLoading
            ? Skeleton.lines(lines: 5)
            : list == null
            ? DashboardInlineError(
                message: failureOf(recent),
                onRetry: () => refreshDashboard(ref),
              )
            : list.isEmpty
            ? const DashboardNote(
                'No damage reports in this period. Choose a longer period '
                'above.',
              )
            : RecentReportsTable(reports: list, onOpen: open),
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
  DamageCategory? category,
}) {
  final period = ref.read(dashboardPeriodProvider);
  final now = dashboardNow();
  final view = ReportsView(
    statuses: statuses,
    submittedFrom: period.startOf(now),
    submittedTo: period.endOf(now),
    archived: archived,
    buildingId: buildingId,
    category: category,
  );
  context.go(RoutePaths.adminReportsWith(view.toQuery()));
}
