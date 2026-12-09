import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/compact_date_range_picker.dart';
import '../../../core/widgets/motion.dart';
import '../../../features/dashboard/presentation/dashboard_period.dart';
import '../shell/shell_icon.dart';

/// The period the whole dashboard counts: Daily, Weekly, Monthly,
/// Quarterly, Yearly or Custom (2026-12-10; Today, 7 days, 30 days and
/// Custom before), one segmented control. Choosing one shows the current
/// day, week, …; [DashboardPeriodWords], under the page's title, steps
/// back through earlier ones.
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
    await pickCustomRange(context, period, controller);
  }
}

/// Asks for the days of a custom range, and shows them.
Future<void> pickCustomRange(
  BuildContext context,
  DashboardPeriod period,
  DashboardPeriodController controller,
) async {
  final now = dashboardNow();
  final picked = await showCompactDateRangePicker(
    context: context,
    firstDate: DateTime(now.year - 5),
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
    controller.set(DashboardPeriod(DashboardRange.custom, customDays: picked));
  }
}

/// The period shown, with ‹ › to step to the one before or after and the
/// period's name to pick any day in it from the calendar (2026-12-10), so
/// past days, weeks, months, quarters and years can be reviewed; then what
/// the trends compare with, and the way back to the current period.
class DashboardPeriodWords extends ConsumerWidget {
  const DashboardPeriodWords({super.key});

  static const Key previousKey = ValueKey('dashboard-period-previous');
  static const Key nextKey = ValueKey('dashboard-period-next');
  static const Key pickKey = ValueKey('dashboard-period-pick');
  static const Key currentKey = ValueKey('dashboard-period-current');

  Future<void> _pickDay(
    BuildContext context,
    DashboardPeriod period,
    DashboardPeriodController controller,
  ) async {
    if (period.range == DashboardRange.custom) {
      await pickCustomRange(context, period, controller);
      return;
    }
    final now = dashboardNow();
    final today = DateTime(now.year, now.month, now.day);
    final start = period.startOf(now);
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: today,
      initialDate: start.isAfter(today) ? today : start,
      helpText: 'Show the ${period.range.unit} of',
    );
    if (picked != null) controller.set(period.containing(picked, now));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final controller = ref.read(dashboardPeriodProvider.notifier);
    final now = dashboardNow();
    final unit = period.range.unit ?? 'range';
    final ink = AppColors.textSecondary;
    final canStep =
        period.range != DashboardRange.custom || period.customDays != null;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: [
        IconButton(
          key: previousKey,
          tooltip: 'The $unit before',
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          color: ink,
          onPressed: canStep
              ? () => controller.set(period.step(-1, now))
              : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Tooltip(
          message: period.range == DashboardRange.custom
              ? 'Choose other days'
              : 'Choose a day to show its $unit',
          child: TextButton.icon(
            key: pickKey,
            onPressed: () => _pickDay(context, period, controller),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: ShellIcon(
              ShellIcons.calendar,
              size: DashMetrics.controlIcon - 2,
              color: ink,
            ),
            label: Text(
              period.describe(now),
              style: DashText.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        IconButton(
          key: nextKey,
          tooltip: 'The $unit after',
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          color: ink,
          onPressed: period.canStepForward(now)
              ? () => controller.set(period.step(1, now))
              : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
        const SizedBox(width: 6),
        Text(
          'compared with ${period.previousLabel}',
          key: const ValueKey('dashboard-period-words'),
          style: DashText.caption,
        ),
        if (!period.isCurrent && period.range != DashboardRange.custom) ...[
          const SizedBox(width: 6),
          TextButton(
            key: currentKey,
            onPressed: () => controller.set(DashboardPeriod(period.range)),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(
              period.range == DashboardRange.daily
                  ? 'Back to today'
                  : 'Back to this $unit',
            ),
          ),
        ],
      ],
    );
  }
}

/// "December 2026 · compared with last month", "Today · compared with
/// yesterday": the period, and what its trends are against.
String describePeriod(DashboardPeriod period, DateTime now) =>
    '${period.describe(now)} · compared with ${period.previousLabel}';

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
