import 'package:material_ui/material_ui.dart';

import '../../../../core/enums/date_range_filter.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../shells/admin/dashboard/dashboard_motion.dart';
import '../../../../shells/admin/shell/shell_icon.dart';

/// The pieces the Analytics page is drawn with (2026-12-05, the
/// command-center redesign): the Dashboard's bars, trends and empty
/// states. Presentation only: every figure is still the summary's.

const double _px = 1 / ShellMetrics.consoleScale;

/// "Last 30 Days" → "30 days", for the period's segmented control.
String analyticsRangeShort(DateRangeFilter range) => switch (range) {
  DateRangeFilter.last7 => '7 days',
  DateRangeFilter.last30 => '30 days',
  DateRangeFilter.last90 => '90 days',
  DateRangeFilter.all => 'All time',
};

/// One ranked bar: its name and figure over a full-width track, the fill
/// scaled against the largest. It sweeps in the first time it is shown.
class AnalyticsBarRow extends StatelessWidget {
  const AnalyticsBarRow({
    required this.label,
    required this.value,
    required this.fraction,
    this.semanticLabel,
    this.color,
    super.key,
  });

  final String label;

  /// "12", "3 rolls · 2 jobs".
  final String value;

  /// 0 to 1: this bar against the largest.
  final double fraction;
  final String? semanticLabel;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel ?? '$label: $value',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.body.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: DashMetrics.columnGap),
            Text(
              value,
              style: DashText.body.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6 * _px),
        ClipRRect(
          borderRadius: BorderRadius.circular(4 * _px),
          // Full width, stated: a parent column centres and loosens its
          // children, and a fractional fill in a loose box shrinks the
          // whole track down to the fill.
          child: SizedBox(
            width: double.infinity,
            height: 10 * _px,
            child: ColoredBox(
              color: DashColors.trackEmpty,
              child: ChartReveal(
                builder: (context, progress, _) => FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: (fraction * progress).clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color ?? DashColors.series.first,
                      borderRadius: BorderRadius.circular(4 * _px),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A chart's place when there is nothing to chart: an icon and a line.
class AnalyticsEmpty extends StatelessWidget {
  const AnalyticsEmpty(
    this.message, {
    this.icon = ShellIcons.analytics,
    this.height = 180 * _px,
    super.key,
  });

  final String message;
  final String icon;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40 * _px,
            height: 40 * _px,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DashColors.track,
              shape: BoxShape.circle,
            ),
            child: ShellIcon(
              icon,
              size: 18,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ),
          const SizedBox(height: DashMetrics.controlGap + 2),
          Text(message, textAlign: TextAlign.center, style: DashText.caption),
        ],
      ),
    ),
  );
}

/// "↓ 1.2 days faster than last month" under a key number: green when good
/// news, red when bad, neutral when neither or unchanged.
class AnalyticsTrend extends StatelessWidget {
  const AnalyticsTrend({
    required this.text,
    required this.up,
    this.good,
    super.key,
  });

  final String text;

  /// The figure rose; false when it fell; null when unchanged.
  final bool? up;

  /// Whether the change is good news; null when it is neither.
  final bool? good;

  @override
  Widget build(BuildContext context) {
    final up = this.up;
    final good = this.good;
    final color = up == null || good == null
        ? DashColors.toneInk(DashTone.ended)
        : good
        ? DashColors.good
        : DashColors.bad;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (up != null) ...[
          ShellIcon(
            up ? ShellIcons.arrowUp : ShellIcons.arrowDown,
            size: DashMetrics.controlIcon - 2,
            color: color,
          ),
          const SizedBox(width: DashMetrics.headerGap),
        ],
        Flexible(
          child: Text(text, style: DashText.meta.copyWith(color: color)),
        ),
      ],
    );
  }
}

/// The Dashboard's segmented control: one choice of a few, each a button
/// marked selected for screen readers in one mutually exclusive group.
class AnalyticsSegmented<T> extends StatelessWidget {
  const AnalyticsSegmented({
    required this.value,
    required this.onChanged,
    required this.options,
    required this.semanticLabel,
    super.key,
  });

  final T value;
  final ValueChanged<T> onChanged;
  final List<(T, String)> options;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        height: 40 * _px,
        padding: const EdgeInsets.all(DashMetrics.segmentInset),
        decoration: BoxDecoration(
          color: DashColors.track,
          borderRadius: BorderRadius.circular(DashMetrics.trackRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (option, label) in options)
              _Segment(
                label: label,
                selected: option == value,
                onPressed: () => onChanged(option),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Segment extends StatefulWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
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
    final radius = BorderRadius.circular(DashMetrics.segmentRadius);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: widget.label,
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
            child: Text(
              widget.label,
              style: selected ? DashText.segmentSelected : DashText.segment,
            ),
          ),
        ),
      ),
    );
  }
}
