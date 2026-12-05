import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';

/// One of the console frame's Lucide icons ([ShellIcons]), in [color], at
/// the frame's one size. Decorative: what it stands for is said by the
/// control that holds it.
class ShellIcon extends StatelessWidget {
  const ShellIcon(
    this.asset, {
    required this.color,
    this.size = ShellMetrics.iconSize,
    super.key,
  });

  final String asset;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// The part of a sidebar row that only the open sidebar shows: laid out
/// once at its open width, clipped to the room it has, and faded with
/// [opacity]. While the sidebar folds or opens nothing in it is laid out
/// again or wraps, so no frame overflows.
class SidebarReveal extends StatelessWidget {
  const SidebarReveal({
    required this.openWidth,
    required this.opacity,
    required this.child,
    super.key,
  });

  /// The width [child] has in the open sidebar.
  final double openWidth;

  final Animation<double> opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: OverflowBox(
      alignment: AlignmentDirectional.centerStart,
      minWidth: openWidth,
      maxWidth: openWidth,
      child: FadeTransition(opacity: opacity, child: child),
    ),
  );
}

/// Whether focus came from the keyboard, where a focus ring belongs; a
/// pointer's focus shows none.
bool get keyboardFocus =>
    FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

/// The keyboard focus ring at [radius], drawn over a control without
/// moving what is inside it: the light gold on the canvas, or [color]
/// (the top bar's, on its light panel).
BoxDecoration? focusRing({
  required bool focused,
  required double radius,
  Color color = ShellColors.focusRing,
}) => focused
    ? BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(radius)),
        border: Border.fromBorderSide(
          BorderSide(color: color, width: ShellMetrics.focusRingWidth),
        ),
      )
    : null;

/// A rail tooltip's place: just past the control's end, level with it.
Offset besideRail(TooltipPositionContext c) => Offset(
  c.target.dx + c.targetSize.width / 2 + ShellMetrics.itemInset,
  c.target.dy - c.tooltipSize.height / 2,
);
