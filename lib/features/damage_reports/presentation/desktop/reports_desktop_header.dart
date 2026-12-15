import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shells/admin/dashboard/kpi_tile.dart';
import '../../presentation/report_providers.dart';
import 'reports_desktop_tokens.dart';

class ReportsDesktopHeader extends StatelessWidget {
  const ReportsDesktopHeader({super.key});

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
            Text('Work Order Reports', style: DashText.pageTitle),
            const SizedBox(height: DashMetrics.headerGap),
            // No Create report button (2026-12-05, as on main): it was
            // always disabled, as reports are filed from the faculty app,
            // and read as a broken action. The subtitle says so instead.
            Text(
              'Review and manage the campus facility issues that faculty '
              'and staff report from the mobile app.',
              style: DashText.body,
            ),
          ],
        ),
      ),
    ],
  );
}

class ReportsDesktopKpis extends ConsumerWidget {
  const ReportsDesktopKpis({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(reportStatsProvider);
    final resolved = stats.value?.fold((data) => data, (_) => null);
    final loading = stats.isLoading;
    final failed = stats.hasError || (stats.value?.isFailure ?? false);

    final metrics = [
      _ReportMetric(
        label: 'Total open',
        value: resolved?.totalOpen.toString(),
        definition: 'Reports that are neither completed nor discarded.',
        isLoading: loading,
        hasError: failed,
      ),
      _ReportMetric(
        label: 'High priority',
        value: resolved?.highPriority.toString(),
        definition: 'Open reports at high or critical priority.',
        isLoading: loading,
        hasError: failed,
      ),
      _ReportMetric(
        label: 'Average response',
        value: resolved == null
            ? null
            : formatResponseTime(resolved.averageResponse),
        definition: ReportStats.responseDefinition,
        isLoading: loading,
        hasError: failed,
      ),
      _ReportMetric(
        label: 'Completed today',
        value: resolved?.completedToday?.toString(),
        definition: 'Reports whose work order was completed today.',
        isLoading: loading,
        hasError:
            failed || (resolved != null && resolved.completedToday == null),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1280) {
          return KpiStrip(children: metrics);
        }

        final metricWidth =
            (constraints.maxWidth - DashMetrics.kpiPaddingX) / 2;
        return Wrap(
          spacing: DashMetrics.kpiPaddingX,
          runSpacing: DashMetrics.kpiPaddingY,
          children: [
            for (final metric in metrics)
              SizedBox(width: metricWidth, child: metric),
          ],
        );
      },
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.definition,
    required this.isLoading,
    required this.hasError,
    this.value,
  });

  final String label;
  final String definition;
  final bool isLoading;
  final bool hasError;
  final String? value;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: hasError
        ? '$definition\nThis metric could not be loaded.'
        : definition,
    waitDuration: const Duration(milliseconds: 500),
    child: Semantics(
      label:
          '$label, ${isLoading
              ? 'loading'
              : hasError
              ? 'unavailable'
              : value ?? 'no data'}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: DashText.kpiLabel),
            const SizedBox(height: DashMetrics.kpiValueGap),
            if (isLoading)
              const Skeleton(
                child: SkeletonBox(
                  height: 36,
                  width: 72,
                  radius: ReportsDeskMetrics.menuRadius,
                ),
              )
            else
              Text(
                hasError ? '—' : value ?? '—',
                style: DashText.kpiValue.copyWith(
                  color: hasError ? DashColors.alert : null,
                  fontSize: 32 / ShellMetrics.consoleScale,
                  height: 40 / 32,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    ),
  );
}
