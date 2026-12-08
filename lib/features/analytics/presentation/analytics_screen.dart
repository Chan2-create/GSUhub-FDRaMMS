import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/insights_panel.dart';
import '../../../shells/admin/shell/bar_export_menu.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import 'analytics_providers.dart';
import 'analytics_summary.dart';
import 'personnel_performance.dart';
import 'widgets/analytics_desk_parts.dart';
import 'widgets/analytics_kpi_row.dart';
import 'widgets/analytics_range_select.dart';
import 'widgets/building_bars.dart';
import 'widgets/inventory_section.dart';
import 'widgets/monthly_volume_chart.dart';
import 'widgets/resolution_trend_chart.dart';
import 'widgets/top_issues_table.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Maintenance analytics (Objective 2.C).
///
/// Every figure is computed from the live report and work-order feeds for
/// the period chosen in the header; nothing on this page is stored.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the period and the months in the page's header, the four key numbers
/// as a strip, then the charts, the busiest issues, the personnel and the
/// materials, each a Dashboard card. The figures, the period and the
/// exports are unchanged.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  /// The charts sit two to a row from this content width.
  static const double twoUpFrom = 960;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(analyticsSummaryProvider);

    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: TooltipTheme(
        data: TooltipTheme.of(context).copyWith(
          textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The sections come in one after another on a desktop, as on
            // Damage Reports; on a phone, as they are.
            final animate = constraints.maxWidth >= Breakpoints.compact;
            Widget reveal(int index, Widget child) => animate
                ? ReportsDesktopReveal(staggerIndex: index, child: child)
                : child;
            const gap = SizedBox(height: DashMetrics.gutter);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                reveal(0, const _Header()),
                gap,
                reveal(1, AnalyticsKpiRow(summary: summary)),
                const SizedBox(height: DashMetrics.gutter + 8 * _px),
                reveal(2, _Charts(summary: summary)),
                gap,
                // Each utility person's work in the period (2026-12-01).
                reveal(3, const PersonnelPerformanceSection()),
                gap,
                // Objective 6.C: the inventory, on the same period.
                reveal(4, const InventoryAnalyticsSection()),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: ReportsDeskMetrics.sectionGap,
    runSpacing: ReportsDeskMetrics.toolbarGap * 2,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Analytics', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'How reports, work orders and stock moved over the period.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      const Wrap(
        spacing: ReportsDeskMetrics.toolbarGap,
        runSpacing: ReportsDeskMetrics.toolbarGap,
        crossAxisAlignment: WrapCrossAlignment.center,
        // Export data, for the period chosen beside it (2026-12-09: from
        // the console's top bar).
        children: [
          AnalyticsRangeSelect(),
          AnalyticsYearSelect(),
          BarExportMenu(),
        ],
      ),
    ],
  );
}

class _Charts extends ConsumerWidget {
  const _Charts({required this.summary});

  final AsyncValue<Result<AnalyticsSummary>> summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = switch (summary) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    final data = switch (summary) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    if (failure != null || data == null) {
      return DashboardCard(
        title: 'Charts',
        subtitle: 'Reports and work orders over the period.',
        contentPadding: EdgeInsets.zero,
        child: failure == null
            ? const InventorySkeletonRows()
            : InventoryTableState(
                message: failure,
                icon: ShellIcons.cancelled,
                danger: true,
                action: OutlinedButton(
                  onPressed: () => ref
                    ..invalidate(reportsStreamProvider)
                    ..invalidate(workOrdersStreamProvider),
                  style: reportsDeskToolbarButtonStyle(),
                  child: const Text('Try again'),
                ),
              ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => _layout(
        context,
        data,
        twoUp: constraints.maxWidth >= AnalyticsScreen.twoUpFrom,
      ),
    );
  }

  Widget _layout(
    BuildContext context,
    AnalyticsSummary data, {
    required bool twoUp,
  }) {
    final period = data.range.label.toLowerCase();
    final badge = ResolutionTrendChart.badgeFor(data.resolutionByMonth);
    // Two charts in a row read best at the same height; one over the
    // other, each takes what it needs.
    Widget body(Widget child) => twoUp
        ? ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 260 * _px),
            child: Align(alignment: Alignment.topCenter, child: child),
          )
        : child;

    final volume = _VolumeCard(summary: data, body: body);
    final byType = DashboardCard(
      title: 'Reports by damage type',
      subtitle: 'Filed in the $period.',
      child: body(
        data.byCategory.isEmpty
            ? AnalyticsEmpty('No reports in the $period.')
            : CategoryBreakdown(slices: data.byCategory),
      ),
    );
    final byBuilding = DashboardCard(
      title: 'Reports by building',
      subtitle: 'The busiest locations in the $period.',
      child: body(
        data.byBuilding.isEmpty
            ? AnalyticsEmpty(
                'No reports in the $period.',
                icon: ShellIcons.facilities,
              )
            : BuildingBars(buildings: data.byBuilding),
      ),
    );
    final resolution = DashboardCard(
      title: 'Average resolution time by month',
      subtitle: 'Days from the report to sign-off, by month finished.',
      trailing: badge == null
          ? null
          : ResolutionBadge(text: badge.text, improved: badge.improved),
      child: body(
        data.resolutionByMonth.every((m) => m.value == null)
            ? const AnalyticsEmpty(
                'No work orders completed in the last 12 months.',
                icon: ShellIcons.overdue,
              )
            : ResolutionTrendChart(months: data.resolutionByMonth),
      ),
    );
    final issues = DashboardCard(
      title: 'Top reported issues this month',
      subtitle: 'By damage type and building, the busiest first.',
      dividerUnderHeader: true,
      contentPadding: EdgeInsets.zero,
      footer: DashboardCardAction(
        label: 'View detailed report',
        onPressed: () => context.go(RoutePaths.adminReports),
      ),
      child: TopIssuesTable(issues: data.topIssues),
    );

    Widget pair(Widget left, Widget right) => twoUp
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: DashMetrics.gutter),
              Expanded(child: right),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: DashMetrics.gutter),
              right,
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pair(volume, byType),
        const SizedBox(height: DashMetrics.gutter),
        pair(byBuilding, resolution),
        const SizedBox(height: DashMetrics.gutter),
        issues,
      ],
    );
  }
}

/// Report volume, by month or, since 2026-12-01, by week.
class _VolumeCard extends ConsumerStatefulWidget {
  const _VolumeCard({required this.summary, required this.body});

  final AnalyticsSummary summary;
  final Widget Function(Widget child) body;

  @override
  ConsumerState<_VolumeCard> createState() => _VolumeCardState();
}

class _VolumeCardState extends ConsumerState<_VolumeCard> {
  bool _weekly = false;

  @override
  Widget build(BuildContext context) {
    final year = ref.watch(analyticsYearProvider);
    final weeks = widget.summary.weeklyVolume.length;
    return DashboardCard(
      title: _weekly ? 'Weekly report volume' : 'Monthly report volume',
      subtitle: _weekly
          ? 'Reports filed each week, the last $weeks.'
          : year == null
          ? 'Reports filed each month, the last 12.'
          : 'Reports filed each month of $year.',
      trailing: AnalyticsSegmented<bool>(
        semanticLabel: 'Report volume by',
        value: _weekly,
        onChanged: (weekly) => setState(() => _weekly = weekly),
        options: const [(false, 'Month'), (true, 'Week')],
      ),
      child: widget.body(
        MonthlyVolumeChart(
          // A new key replays the bars' growth when the series changes.
          key: ValueKey(_weekly),
          months: _weekly
              ? widget.summary.weeklyVolume
              : widget.summary.monthlyVolume,
          weekly: _weekly,
        ),
      ),
    );
  }
}
