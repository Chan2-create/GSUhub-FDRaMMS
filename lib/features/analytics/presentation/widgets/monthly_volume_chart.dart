import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../shells/admin/dashboard/dashboard_motion.dart';
import '../analytics_summary.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Report volume: one bar per month (or, since 2026-12-01, per week), the
/// latest in the series' navy, the others in its lighter step; each bar's
/// count above it. Restyled 2026-12-05 in the Dashboard's look; the bars
/// grow in the first time they are shown.
class MonthlyVolumeChart extends StatelessWidget {
  const MonthlyVolumeChart({
    required this.months,
    super.key,
    this.weekly = false,
  });

  final List<MonthlyValue<int>> months;

  /// The bars are weeks, each named by its Monday (2026-12-01).
  final bool weekly;

  static const double _plotHeight = 160 * _px;

  @override
  Widget build(BuildContext context) {
    final peak = months.fold<int>(0, (max, m) => m.value > max ? m.value : max);
    final label = DateFormat(weekly ? 'MMM d' : 'MMM');

    return Semantics(
      label:
          'Reports per ${weekly ? 'week' : 'month'}: '
          '${months.map((m) => '${label.format(m.month)} ${m.value}').join(', ')}',
      excludeSemantics: true,
      child: ChartReveal(
        builder: (context, progress, _) => Stack(
          children: [
            // Four quiet guides behind the bars.
            Positioned(
              left: 0,
              right: 0,
              top: 28 * _px,
              height: _plotHeight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 4; i++)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: i == 3 ? DashColors.rule : DashColors.divider,
                    ),
                ],
              ),
            ),
            SizedBox(
              height: _plotHeight + 28 * _px + 30 * _px,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < months.length; i++)
                    Expanded(
                      child: _Bar(
                        label: label.format(months[i].month),
                        count: months[i].value,
                        fraction: peak == 0
                            ? 0
                            : months[i].value / peak * progress,
                        isCurrent: i == months.length - 1,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.count,
    required this.fraction,
    required this.isCurrent,
  });

  final String label;
  final int count;
  final double fraction;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final series = DashColors.series;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '$count',
          style: DashText.caption.copyWith(
            color: isCurrent ? null : DashColors.toneInk(DashTone.ended),
            fontWeight: isCurrent ? FontWeight.w600 : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4 * _px),
        LayoutBuilder(
          builder: (context, constraints) => Container(
            width: (constraints.maxWidth * 0.56).clamp(8, 36 * _px),
            // A zero-report month keeps a sliver, so the month reads as
            // "none" rather than as missing.
            height: (MonthlyVolumeChart._plotHeight * fraction).clamp(
              2,
              MonthlyVolumeChart._plotHeight,
            ),
            decoration: BoxDecoration(
              color: isCurrent ? series.first : series[2],
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4 * _px),
              ),
            ),
          ),
        ),
        // The bars stand on the last guide: 30px over the bottom.
        const SizedBox(height: 14 * _px),
        // One line, smaller if it must be: a week's "Nov 24" is wider
        // than a month's "Nov" (2026-12-01).
        SizedBox(
          height: 16 * _px,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: DashText.caption.copyWith(
                fontWeight: isCurrent ? FontWeight.w600 : null,
                color: isCurrent ? null : DashColors.toneInk(DashTone.ended),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
