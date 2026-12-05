import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/skeleton.dart';
import '../shell/shell_icon.dart';

/// The dashboard's key numbers (2026-12-04): a strip on the page itself,
/// no surface, thin rules between the numbers. In one row from
/// [DashMetrics.kpiInlineFrom]; narrower, one under another.
///
/// Where the page is wide the numbers keep their own width at the start,
/// rather than spreading three across 1,400 pixels.
class KpiStrip extends StatelessWidget {
  const KpiStrip({required this.children, super.key});

  final List<Widget> children;

  /// From this width (layout px) each number keeps [_cellWidth].
  static const double _fixedFrom = 960;
  static const double _cellWidth = 280 / ShellMetrics.consoleScale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (width < DashMetrics.kpiInlineFrom) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, color: DashColors.rule),
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: DashMetrics.kpiPaddingY * 2,
                ),
                child: children[i],
              ),
            ],
          ],
        );
      }

      final fixed = width >= _fixedFrom;
      Widget cell(int i) {
        final padded = Padding(
          padding: EdgeInsetsDirectional.only(
            start: i == 0 ? 0 : DashMetrics.kpiPaddingX,
            end: DashMetrics.kpiPaddingX,
            top: DashMetrics.kpiPaddingY,
            bottom: DashMetrics.kpiPaddingY,
          ),
          child: children[i],
        );
        return fixed
            ? SizedBox(
                width: i == 0
                    ? _cellWidth - DashMetrics.kpiPaddingX
                    : _cellWidth,
                child: padded,
              )
            : Expanded(child: padded);
      }

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: fixed ? MainAxisSize.min : MainAxisSize.max,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: DashMetrics.kpiRuleInset,
                  endIndent: DashMetrics.kpiRuleInset,
                  color: DashColors.rule,
                ),
              cell(i),
            ],
          ],
        ),
      );
    },
  );
}

/// One key number: its name, the number, and one line under it, either
/// how it moved against the period before ([footer]) or what it asks for
/// ([alert], beside a dot), never a colour alone.
///
/// The whole number is one button opening what it counts. It sits on the
/// page with no surface, so it shows it can be pressed by its name turning
/// to ink and an arrow appearing beside it, and the keyboard's focus by a
/// ring around it.
class KpiTile extends StatefulWidget {
  const KpiTile({
    required this.label,
    super.key,
    this.value,
    this.valueText,
    this.definition,
    this.footer,
    this.alert,
    this.onTap,
    this.isLoading = false,
    this.hasError = false,
  });

  final String label;

  /// The count. Null while loading or when it could not be read, which
  /// shows a dash: zero is a fact, the dash says "not known".
  final int? value;

  /// The number already written out ("₱4,100"), shown in place of
  /// [value] when given; null shows [value] (2026-12-05, Inventory).
  final String? valueText;

  /// How the number is counted, in the tooltip.
  final String? definition;

  /// The line under the number: a [KpiTrend] or a [KpiNote].
  final Widget? footer;

  /// "Action needed": shown, with a dot, when the number asks for it.
  final String? alert;

  final VoidCallback? onTap;
  final bool isLoading;
  final bool hasError;

  @override
  State<KpiTile> createState() => _KpiTileState();
}

class _KpiTileState extends State<KpiTile> {
  bool _hovered = false;
  bool _focused = false;

  static const Duration _tooltipWait = Duration(milliseconds: 500);

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final known = !widget.isLoading && !widget.hasError;
    final alert = known ? widget.alert : null;
    final footer = known ? widget.footer : null;
    final active = interactive && (_hovered || _focused);
    final duration = motionDuration(context, DashMetrics.stateDuration);

    final value = widget.isLoading
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Skeleton(
              child: SkeletonBox(height: 36, width: 72, radius: 6),
            ),
          )
        : Text(
            known ? widget.valueText ?? widget.value?.toString() ?? '—' : '—',
            style: DashText.kpiValue.copyWith(
              color: known ? null : AppColors.textFaint,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );

    final meta = <Widget>[if (alert != null) _Alert(text: alert), ?footer];

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: AnimatedDefaultTextStyle(
                duration: duration,
                curve: DashMetrics.stateCurve,
                style: DashText.kpiLabel.copyWith(
                  color: active ? AppColors.textPrimary : null,
                ),
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            if (interactive) ...[
              const SizedBox(width: DashMetrics.headerGap),
              AnimatedOpacity(
                duration: duration,
                curve: DashMetrics.stateCurve,
                opacity: active ? 1 : 0,
                child: ShellIcon(
                  ShellIcons.arrowRight,
                  size: DashMetrics.controlIcon - 2,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: DashMetrics.kpiValueGap),
        value,
        if (meta.isNotEmpty) ...[
          const SizedBox(height: DashMetrics.kpiMetaGap),
          Wrap(
            spacing: DashMetrics.controlPadding,
            runSpacing: DashMetrics.headerGap,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: meta,
          ),
        ],
      ],
    );

    final tile = CustomPaint(
      foregroundPainter: _FocusRing(
        visible: _focused && keyboardFocus,
        color: DashColors.focusRing,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: Align(alignment: AlignmentDirectional.topStart, child: body),
        ),
      ),
    );

    final definition = widget.definition;
    return definition == null
        ? tile
        : Tooltip(message: definition, waitDuration: _tooltipWait, child: tile);
  }
}

/// The keyboard focus ring, drawn [DashMetrics.focusOutset] outside the
/// number so it never touches the text; the strip has no surface to draw
/// it on.
class _FocusRing extends CustomPainter {
  const _FocusRing({required this.visible, required this.color});

  final bool visible;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible) return;
    final rect = (Offset.zero & size).inflate(DashMetrics.focusOutset);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        const Radius.circular(DashMetrics.controlRadius),
      ),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = DashMetrics.focusRing,
    );
  }

  @override
  bool shouldRepaint(_FocusRing old) =>
      old.visible != visible || old.color != color;
}

/// "↑ 2 vs last week" under a key number: the change against the period
/// before, in words and an arrow, green when good news, red when bad,
/// neutral when neither. Read out as "Up 2 versus last week".
class KpiTrend extends StatelessWidget {
  const KpiTrend({
    required this.current,
    required this.previous,
    required this.versus,
    this.upIsGood,
    super.key,
  });

  final int current;
  final int previous;

  /// "last week".
  final String versus;

  /// True when more is good news, false when bad, null when neither.
  final bool? upIsGood;

  @override
  Widget build(BuildContext context) {
    final delta = current - previous;
    final good = upIsGood;
    final color = delta == 0 || good == null
        ? AppColors.textSecondary
        : (delta > 0) == good
        ? DashColors.good
        : DashColors.bad;
    return Semantics(
      label: delta == 0
          ? 'No change versus $versus'
          : '${delta > 0 ? 'Up' : 'Down'} ${delta.abs()} versus $versus',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (delta != 0) ...[
            ShellIcon(
              delta > 0 ? ShellIcons.arrowUp : ShellIcons.arrowDown,
              size: DashMetrics.controlIcon - 2,
              color: color,
            ),
            const SizedBox(width: DashMetrics.headerGap),
          ],
          Flexible(
            child: Text(
              delta == 0 ? 'No change vs $versus' : '${delta.abs()} vs $versus',
              style: DashText.meta.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet note under a key number: "Now, whatever the period".
class KpiNote extends StatelessWidget {
  const KpiNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: DashText.caption);
}

class _Alert extends StatelessWidget {
  const _Alert({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: DashMetrics.alertDot,
        height: DashMetrics.alertDot,
        decoration: BoxDecoration(
          color: DashColors.alert,
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: 6),
      // Flexible: a long alert wraps on a narrow window rather than
      // overflowing (2026-12-05).
      Flexible(
        child: Text(
          text,
          style: DashText.meta.copyWith(
            color: DashColors.alert,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}
