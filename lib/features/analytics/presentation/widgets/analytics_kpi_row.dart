import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/utils/result.dart';
import '../../../../shells/admin/dashboard/kpi_tile.dart';
import '../analytics_summary.dart';
import 'analytics_desk_parts.dart';

/// Total reports, average resolution time, completion rate, and pending or
/// overdue: the Dashboard's key-number strip (restyled 2026-12-05).
///
/// Each comparison is worded from the selected range — "vs last month" for
/// 30 days, "vs last week" for 7 — so the line never claims a comparison
/// the numbers did not make.
class AnalyticsKpiRow extends StatelessWidget {
  const AnalyticsKpiRow({required this.summary, super.key});

  final AsyncValue<Result<AnalyticsSummary>> summary;

  @override
  Widget build(BuildContext context) {
    final data = summary.value?.fold((s) => s, (_) => null);
    final isLoading = summary.isLoading && data == null;
    final hasError = summary.hasError || (summary.value?.isFailure ?? false);
    final against = data?.range.previousLabel;

    final tiles = [
      _totalReports(data, against, isLoading, hasError),
      _resolution(data, against, isLoading, hasError),
      _completion(data, against, isLoading, hasError),
      _pending(data, against, isLoading, hasError),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 1280 || width < 560) return KpiStrip(children: tiles);
        final cell = (width - DashMetrics.kpiPaddingX) / 2;
        return Wrap(
          spacing: DashMetrics.kpiPaddingX,
          runSpacing: DashMetrics.kpiPaddingY * 3,
          children: [
            for (final tile in tiles) SizedBox(width: cell, child: tile),
          ],
        );
      },
    );
  }

  Widget _totalReports(
    AnalyticsSummary? data,
    String? against,
    bool isLoading,
    bool hasError,
  ) {
    final current = data?.totalReports;
    final previous = data?.totalReportsPrevious;

    Widget? footer;
    if (data != null && against == null) {
      footer = const KpiNote('All time');
    } else if (current != null && previous != null && against != null) {
      final delta = current - previous;
      footer = AnalyticsTrend(
        // A percentage of zero is undefined; say how many instead.
        text: delta == 0
            ? 'No change vs $against'
            : previous == 0
            ? '$current new vs $against'
            : '${(delta.abs() * 100 / previous).round()}% vs $against',
        up: delta == 0 ? null : delta > 0,
        // Volume is information, not a verdict: more reports can mean more
        // damage or simply more people using the system.
      );
    }

    return KpiTile(
      label: 'Total reports',
      value: current,
      definition: AnalyticsSummary.totalReportsDefinition,
      footer: footer,
      isLoading: isLoading,
      hasError: hasError,
    );
  }

  Widget _resolution(
    AnalyticsSummary? data,
    String? against,
    bool isLoading,
    bool hasError,
  ) {
    final current = data?.averageResolutionDays;
    final previous = data?.averageResolutionDaysPrevious;

    Widget? footer;
    if (data != null && current == null) {
      footer = const KpiNote('Nothing completed in this period');
    } else if (current != null && previous != null && against != null) {
      final delta = double.parse((current - previous).toStringAsFixed(1));
      footer = AnalyticsTrend(
        text: delta == 0
            ? 'Same as $against'
            : '${delta.abs().toStringAsFixed(1)} days '
                  '${delta < 0 ? 'faster' : 'slower'} than $against',
        up: delta == 0 ? null : delta > 0,
        good: delta <= 0,
      );
    } else if (current != null && against != null) {
      footer = KpiNote('Nothing completed $against to compare');
    }

    return KpiTile(
      label: 'Avg resolution time',
      valueText: current == null ? null : '${current.toStringAsFixed(1)} days',
      definition: AnalyticsSummary.resolutionDefinition,
      footer: footer,
      isLoading: isLoading,
      hasError: hasError,
    );
  }

  Widget _completion(
    AnalyticsSummary? data,
    String? against,
    bool isLoading,
    bool hasError,
  ) {
    final current = data?.completionRate;
    final previous = data?.completionRatePrevious;

    Widget? footer;
    if (current != null && previous != null && against != null) {
      final points = ((current - previous) * 100).round();
      footer = AnalyticsTrend(
        text: points == 0
            ? 'Same as $against'
            : '${points.abs()} pts vs $against',
        up: points == 0 ? null : points > 0,
        good: points >= 0,
      );
    } else if (data != null && current == null) {
      footer = const KpiNote('No work orders in this period');
    }

    return KpiTile(
      label: 'Completion rate',
      valueText: current == null ? null : '${(current * 100).round()}%',
      definition: AnalyticsSummary.completionDefinition,
      footer: footer,
      isLoading: isLoading,
      hasError: hasError,
    );
  }

  Widget _pending(
    AnalyticsSummary? data,
    String? against,
    bool isLoading,
    bool hasError,
  ) {
    final current = data?.pendingOrOverdue;
    final previous = data?.pendingOrOverduePrevious;

    Widget? footer;
    if (current != null && previous != null && against != null) {
      footer = KpiTrend(
        current: current,
        previous: previous,
        versus: against,
        upIsGood: false,
      );
    }

    return KpiTile(
      label: 'Pending or overdue',
      value: current,
      definition: AnalyticsSummary.pendingDefinition,
      alert: (current ?? 0) > 0 && footer == null ? 'Needs attention' : null,
      footer: footer,
      isLoading: isLoading,
      hasError: hasError,
    );
  }
}
