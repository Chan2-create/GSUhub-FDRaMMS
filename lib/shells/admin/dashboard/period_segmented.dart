import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/compact_date_range_picker.dart';
import '../../../core/widgets/motion.dart';
import '../../../features/dashboard/presentation/dashboard_period.dart';
import '../shell/shell_icon.dart';

/// The period the whole dashboard counts (2026-12-04): Today, 7 days,
/// 30 days or Custom, one segmented control. Its dates in words are
/// [DashboardPeriodWords], under the page's title.
///
/// Each segment is a button marked selected for screen readers, in one
/// mutually exclusive group; Tab reaches each, Enter or Space chooses.
class DashboardPeriodControl extends ConsumerWidget {
  const DashboardPeriodControl({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final controller = ref.read(dashboardPeriodProvider.notifier);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        container: true,
        label: 'Period',
        child: Container(
          key: const ValueKey('dashboard-period'),
          height: DashMetrics.control,
          padding: const EdgeInsets.all(DashMetrics.segmentInset),
          decoration: BoxDecoration(
            color: DashColors.track,
            borderRadius: BorderRadius.circular(DashMetrics.trackRadius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final range in DashboardRange.values)
                _Segment(
                  range: range,
                  selected: period.range == range,
                  onPressed: () => _select(context, range, period, controller),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _select(
    BuildContext context,
    DashboardRange range,
    DashboardPeriod period,
    DashboardPeriodController controller,
  ) async {
    if (range != DashboardRange.custom) {
      controller.set(DashboardPeriod(range));
      return;
    }
    final now = dashboardNow();
    final picked = await showCompactDateRangePicker(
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
  }
}

/// The period's dates in words, and what the trends compare with.
class DashboardPeriodWords extends ConsumerWidget {
  const DashboardPeriodWords({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Text(
    describePeriod(ref.watch(dashboardPeriodProvider), dashboardNow()),
    key: const ValueKey('dashboard-period-words'),
    style: DashText.caption,
  );
}

/// "Nov 4 – Dec 4 · compared with last month", "Dec 4 · compared with
/// yesterday": the period's days, and what its trends are against.
String describePeriod(DashboardPeriod period, DateTime now) {
  final day = DateFormat('MMM d');
  final local = now.toLocal();
  final days = switch (period.range) {
    DashboardRange.today => day.format(local),
    DashboardRange.custom => period.describe(now),
    _ => '${day.format(period.startOf(now))} – ${day.format(local)}',
  };
  return '$days · compared with ${period.previousLabel}';
}

class _Segment extends StatefulWidget {
  const _Segment({
    required this.range,
    required this.selected,
    required this.onPressed,
  });

  final DashboardRange range;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_Segment> createState() => _SegmentState();
}

class _SegmentState extends State<_Segment> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final style = selected ? DashText.segmentSelected : DashText.segment;
    final radius = BorderRadius.circular(DashMetrics.segmentRadius);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: widget.range.label,
      // Excluding the segment's text excludes its InkWell's action too.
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
          child: AnimatedContainer(
            duration: motionDuration(context, DashMetrics.stateDuration),
            curve: DashMetrics.stateCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.segmentPadding,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? DashColors.segmentSelected
                  : _hovered
                  ? DashColors.segmentSelected.withValues(alpha: 0.5)
                  : Colors.transparent,
              borderRadius: radius,
              border: _focused && keyboardFocus
                  ? Border.all(
                      color: DashColors.focusRing,
                      width: DashMetrics.focusRing,
                    )
                  : null,
              boxShadow: selected ? DashShadows.raised : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.range == DashboardRange.custom) ...[
                  ShellIcon(
                    ShellIcons.calendar,
                    size: DashMetrics.controlIcon - 2,
                    color: style.color ?? AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(widget.range.label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
