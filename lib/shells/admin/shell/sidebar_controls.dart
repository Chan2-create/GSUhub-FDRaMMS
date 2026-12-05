import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../console_shortcuts.dart';
import 'shell_icon.dart';

/// The sidebar's small controls (2026-12-04, second pass): the round
/// handle on its edge, its quiet icon buttons, and the search field at
/// its head. Each keeps its own hover and focus, so the pointer moving
/// over one rebuilds that one alone.

/// Folds the sidebar to its icons, or opens it again: a small round
/// handle centred on the sidebar's edge, level with the brand's row, the
/// same in both states but for its chevron.
///
/// Half of it lies over the main panel, which is laid out after the
/// sidebar and would cover it, so it is drawn in the page's overlay,
/// placed on the edge by [OverlayPortal.overlayChildLayoutBuilder]: it
/// follows the edge frame by frame as the width changes, and is pressed
/// wherever it is drawn.
class SidebarEdgeHandle extends StatefulWidget {
  const SidebarEdgeHandle({
    required this.folded,
    required this.onPressed,
    super.key,
  });

  final bool folded;
  final VoidCallback onPressed;

  /// What a pointer can press: a little larger than the disc drawn.
  static const double hitSize = SidebarMetrics.handleSize + 8;

  @override
  State<SidebarEdgeHandle> createState() => _SidebarEdgeHandleState();
}

class _SidebarEdgeHandleState extends State<SidebarEdgeHandle> {
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _portal.show();
  }

  // Placed by the overlay's layout builder, not a CompositedTransform
  // follower (2026-12-05): the handle's Tooltip is itself an overlay
  // child laid out from its paint transform, which Flutter cannot compute
  // through a follower layer; every hover threw "The paint transform
  // cannot be reliably computed because of RenderFollowerLayer(s)". The
  // builder is laid out again each frame, so the handle still tracks the
  // edge while the sidebar folds.
  //
  // Only while its page is the one showing (2026-12-05): as the console
  // gives way to the sign-in page, the window changes scale in the same
  // frame, and an overlay child left in place was laid out against the
  // old size ("size == theater.size").
  @override
  Widget build(BuildContext context) => ModalRoute.isCurrentOf(context) == false
      ? const SizedBox.shrink()
      : OverlayPortal.overlayChildLayoutBuilder(
          controller: _portal,
          overlayChildBuilder: (context, info) {
            final centre = MatrixUtils.transformPoint(
              info.childPaintTransform,
              info.childSize.center(Offset.zero),
            );
            const half = SidebarEdgeHandle.hitSize / 2;
            return Stack(
              children: [
                Positioned(
                  left: centre.dx - half,
                  top: centre.dy - half,
                  child: _HandleButton(
                    folded: widget.folded,
                    onPressed: widget.onPressed,
                  ),
                ),
              ],
            );
          },
          child: const SizedBox.shrink(),
        );
}

class _HandleButton extends StatefulWidget {
  const _HandleButton({required this.folded, required this.onPressed});

  final bool folded;
  final VoidCallback onPressed;

  @override
  State<_HandleButton> createState() => _HandleButtonState();
}

class _HandleButtonState extends State<_HandleButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final folded = widget.folded;
    return Tooltip(
      message: folded ? 'Expand the sidebar' : 'Collapse the sidebar',
      child: Semantics(
        button: true,
        expanded: !folded,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onPressed,
            onHover: (value) {
              if (_hovered != value) setState(() => _hovered = value);
            },
            onFocusChange: (value) {
              final ring = value && keyboardFocus;
              if (_focused != ring) setState(() => _focused = ring);
            },
            customBorder: const CircleBorder(),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            highlightColor: Colors.transparent,
            splashColor: SidebarColors.splash,
            child: SizedBox.square(
              dimension: SidebarEdgeHandle.hitSize,
              child: Center(
                child: AnimatedContainer(
                  duration: motionDuration(context, ShellMetrics.stateDuration),
                  width: SidebarMetrics.handleSize,
                  height: SidebarMetrics.handleSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _hovered
                        ? Color.alphaBlend(
                            SidebarColors.raised,
                            SidebarColors.handleFill,
                          )
                        : SidebarColors.handleFill,
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(
                      _focused
                          ? BorderSide(
                              color: SidebarColors.focusRing,
                              width: ShellMetrics.focusRingWidth,
                            )
                          : BorderSide(color: SidebarColors.handleBorder),
                    ),
                  ),
                  child: ShellIcon(
                    folded ? ShellIcons.expand : ShellIcons.chevronLeft,
                    size: SidebarMetrics.handleIcon,
                    color: _hovered ? SidebarColors.ink : SidebarColors.subtle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet square icon button on the sidebar's canvas: no fill at rest,
/// a fill under the pointer and while its popover is open, the focus
/// ring, and an unread count over its corner.
class SidebarIconButton extends StatefulWidget {
  const SidebarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = SidebarMetrics.footIcon,
    this.open = false,
    this.badge = 0,
    this.besideRail = false,
    super.key,
  });

  final String icon;

  /// Says what it does, to the pointer and to a screen reader.
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  /// Its popover is open.
  final bool open;

  /// The bell's unread notices.
  final int badge;

  /// Its tooltip at the rail's side, not under it.
  final bool besideRail;

  @override
  State<SidebarIconButton> createState() => _SidebarIconButtonState();
}

class _SidebarIconButtonState extends State<SidebarIconButton> {
  bool _hovered = false;
  bool _focused = false;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(ShellMetrics.itemRadius),
  );

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final lit = _hovered || w.open;
    return Tooltip(
      message: w.tooltip,
      positionDelegate: w.besideRail ? besideRail : null,
      child: Semantics(
        button: true,
        expanded: w.open,
        child: InkWell(
          onTap: w.onPressed,
          onHover: (value) {
            if (_hovered != value) setState(() => _hovered = value);
          },
          onFocusChange: (value) {
            final ring = value && keyboardFocus;
            if (_focused != ring) setState(() => _focused = ring);
          },
          borderRadius: _radius,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashColor: SidebarColors.splash,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: motionDuration(context, ShellMetrics.stateDuration),
                width: w.size,
                height: w.size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: lit ? SidebarColors.hover : Colors.transparent,
                  borderRadius: _radius,
                ),
                foregroundDecoration: focusRing(
                  focused: _focused,
                  radius: ShellMetrics.itemRadius,
                  color: SidebarColors.focusRing,
                ),
                child: ShellIcon(
                  w.icon,
                  color: lit ? SidebarColors.ink : SidebarColors.icon,
                ),
              ),
              if (w.badge > 0)
                PositionedDirectional(
                  top: -ShellMetrics.badgeDotOffset,
                  end: -ShellMetrics.badgeDotOffset,
                  child: _CountChip(count: w.badge),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An unread count over a button's corner, in a ring of the canvas.
class _CountChip extends StatelessWidget {
  const _CountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Container(
        height: ShellMetrics.badgeHeight,
        constraints: const BoxConstraints(minWidth: ShellMetrics.badgeHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: ShellMetrics.badgePadding - ShellMetrics.badgeDotRing,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: SidebarColors.badgeFill,
          borderRadius: const BorderRadius.all(
            Radius.circular(ShellMetrics.badgeHeight / 2),
          ),
          border: Border.fromBorderSide(
            BorderSide(
              color: SidebarColors.canvas,
              width: ShellMetrics.badgeDotRing,
            ),
          ),
        ),
        child: Text(count > 99 ? '99+' : '$count', style: ShellText.badge),
      ),
    ),
  );
}

/// The search at the sidebar's head: a 40 field with a magnifier and the
/// console's hint, drawn as the top bar's field is, with no key cap. It is a way into the console's one
/// search, not a second one: pressing it does what "/" does, focusing the
/// top bar's search and opening its panel ([ConsoleSearchRequests]).
/// Folded, the magnifier alone, its name in a tooltip at the rail's side.
class SidebarSearchField extends ConsumerStatefulWidget {
  const SidebarSearchField({
    required this.labelOpacity,
    this.showLabel = true,
    this.rail = false,
    super.key,
  });

  final Animation<double> labelOpacity;
  final bool showLabel;
  final bool rail;

  /// The hint, as the top bar's field words it.
  static const String hint = 'Search the console';

  /// What follows the magnifier in the open sidebar.
  static const double revealWidth =
      ShellMetrics.sidebarWidth -
      2 * ShellMetrics.itemInset -
      ShellMetrics.itemPadding -
      SidebarMetrics.searchIcon;

  @override
  ConsumerState<SidebarSearchField> createState() => _SidebarSearchFieldState();
}

class _SidebarSearchFieldState extends ConsumerState<SidebarSearchField> {
  bool _hovered = false;
  bool _focused = false;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(ShellMetrics.itemRadius),
  );

  void _open() => ref.read(consoleSearchRequestsProvider.notifier).open();

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final field = Semantics(
      button: true,
      label: SidebarSearchField.hint,
      onTap: _open,
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('sidebar-search'),
        onTap: _open,
        onHover: (value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        onFocusChange: (value) {
          final ring = value && keyboardFocus;
          if (_focused != ring) setState(() => _focused = ring);
        },
        mouseCursor: SystemMouseCursors.click,
        borderRadius: _radius,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: SidebarColors.splash,
        child: AnimatedContainer(
          duration: motionDuration(context, ShellMetrics.stateDuration),
          height: SidebarMetrics.searchHeight,
          // The magnifier sits where the items' icons do, so it holds
          // still while the width changes.
          padding: const EdgeInsetsDirectional.only(
            start:
                ShellMetrics.itemPadding +
                (ShellMetrics.iconSize - SidebarMetrics.searchIcon) / 2,
          ),
          decoration: BoxDecoration(
            color: SidebarColors.field,
            borderRadius: _radius,
            border: Border.fromBorderSide(
              BorderSide(
                color: _hovered
                    ? SidebarColors.fieldBorderHover
                    : SidebarColors.fieldBorder,
              ),
            ),
          ),
          foregroundDecoration: focusRing(
            focused: _focused,
            radius: ShellMetrics.itemRadius,
            color: SidebarColors.focusRing,
          ),
          child: Row(
            children: [
              ShellIcon(
                ShellIcons.search,
                color: _hovered ? SidebarColors.ink : SidebarColors.subtle,
              ),
              if (w.showLabel)
                Expanded(
                  child: SidebarReveal(
                    openWidth: SidebarSearchField.revealWidth,
                    opacity: w.labelOpacity,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: SidebarMetrics.searchGap,
                        end: SidebarMetrics.searchGap,
                      ),
                      child: Text(
                        SidebarSearchField.hint,
                        style: SidebarText.hint,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShellMetrics.itemInset,
        0,
        ShellMetrics.itemInset,
        SidebarMetrics.searchBelow,
      ),
      child: w.rail
          ? Tooltip(
              message: SidebarSearchField.hint,
              positionDelegate: besideRail,
              child: field,
            )
          : field,
    );
  }
}
