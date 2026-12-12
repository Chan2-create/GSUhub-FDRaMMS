import 'package:flutter/material.dart';

import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import 'rail_peek.dart';
import 'shell_icon.dart';

/// One destination in the console's sidebar (2026-12-04).
///
/// At rest a muted icon and label; under the pointer the row takes a quiet
/// fill; the active row a soft pill of the accent (indigo in the light
/// theme, gold in the dark) with its icon and label in the accent at 600,
/// and no bar beside it ([SidebarColors]). A keyboard focus ring is drawn
/// over it without moving anything. Folded to the rail, the label gives
/// way to the count's dot, and the name comes out beside the icon with
/// the rest of the peek ([RailPeek]).
///
/// Its hover and focus are its own state, so the pointer moving down the
/// list redraws one row at a time, never the sidebar.
class SidebarItem extends StatefulWidget {
  const SidebarItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    required this.labelOpacity,
    this.showLabel = true,
    this.rail = false,
    this.badge = 0,
    this.isNew = false,
    this.disabledReason,
    this.peek,
    super.key,
  });

  final String label;

  /// The folded sidebar's peek: while it is out, this item's name sits
  /// beside its icon ([RailPeek]). Null shows none.
  final RailPeek? peek;

  /// A [ShellIcons] asset.
  final String icon;
  final bool active;

  /// Null for a destination that is not available, which shows dimmed
  /// with [disabledReason] in its tooltip.
  final VoidCallback? onTap;

  /// The label's fade while the sidebar opens or folds.
  final Animation<double> labelOpacity;

  /// Whether the label is in the tree at all: not once the rail has
  /// settled.
  final bool showLabel;

  /// Folded to icons: the name moves to a tooltip.
  final bool rail;

  /// Unread notices for this destination; above zero, a count (or the
  /// rail's dot).
  final int badge;

  /// A "New" tag after the label, where something says the destination
  /// is new. Nothing does yet, so no item shows one.
  final bool isNew;

  final String? disabledReason;

  /// What follows the icon in the open sidebar: the gap, the label and
  /// its count, and the space after them.
  static const double revealWidth =
      ShellMetrics.sidebarWidth -
      2 * ShellMetrics.itemInset -
      ShellMetrics.itemPadding -
      ShellMetrics.iconSize;

  @override
  State<SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<SidebarItem>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool _focused = false;

  /// Where the peek's name is pinned: the tile.
  final _link = LayerLink();
  final _portal = OverlayPortalController();

  /// The name coming out (1) or going away (0).
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    reverseDuration: AppMotion.fast,
  )..addStatusListener(_onReveal);

  @override
  void initState() {
    super.initState();
    widget.peek?.addListener(_onPeek);
  }

  @override
  void didUpdateWidget(SidebarItem old) {
    super.didUpdateWidget(old);
    if (old.peek != widget.peek) {
      old.peek?.removeListener(_onPeek);
      widget.peek?.addListener(_onPeek);
    }
  }

  @override
  void dispose() {
    widget.peek?.removeListener(_onPeek);
    _reveal.dispose();
    super.dispose();
  }

  void _onPeek() {
    final out = widget.rail && (widget.peek?.shown ?? false);
    _reveal.duration = motionDuration(context, AppMotion.fast);
    _reveal.reverseDuration = _reveal.duration;
    if (out) {
      if (!_portal.isShowing) _portal.show();
      _reveal.forward();
    } else if (!_reveal.isDismissed) {
      _reveal.reverse();
    }
  }

  void _onReveal(AnimationStatus status) {
    if (status.isDismissed && _portal.isShowing) _portal.hide();
  }

  void _setHovered(bool hovered) {
    if (_hovered != hovered) setState(() => _hovered = hovered);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final enabled = w.onTap != null;
    final fill = switch ((w.active, _hovered)) {
      (true, true) => SidebarColors.activeHover,
      (true, false) => SidebarColors.active,
      (false, true) => SidebarColors.hover,
      (false, false) => Colors.transparent,
    };
    final iconInk = w.active
        ? SidebarColors.activeInk
        : _hovered
        ? SidebarColors.ink
        : SidebarColors.icon;

    Widget icon = ShellIcon(w.icon, color: iconInk);
    if (w.badge > 0 && !w.showLabel) {
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          const PositionedDirectional(
            top: -ShellMetrics.badgeDotOffset,
            end: -ShellMetrics.badgeDotOffset,
            child: NavBadge.dot(),
          ),
        ],
      );
    }

    const radius = BorderRadius.all(Radius.circular(ShellMetrics.itemRadius));
    final tile = Semantics(
      container: true,
      button: true,
      selected: w.active,
      enabled: enabled,
      label: [
        w.label,
        if (w.isNew) 'new',
        if (w.badge > 0) '${w.badge} unread',
      ].join(', '),
      // Excluding the row's text excludes its InkWell's action too.
      onTap: w.onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: w.onTap,
        onHover: enabled ? _setHovered : null,
        onFocusChange: (focused) {
          final ring = focused && keyboardFocus;
          if (_focused != ring) setState(() => _focused = ring);
        },
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.forbidden,
        borderRadius: radius,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: SidebarColors.splash,
        child: AnimatedContainer(
          duration: ShellMetrics.stateDuration,
          curve: Curves.easeOut,
          height: ShellMetrics.itemHeight,
          padding: const EdgeInsetsDirectional.only(
            start: ShellMetrics.itemPadding,
          ),
          decoration: BoxDecoration(color: fill, borderRadius: radius),
          foregroundDecoration: focusRing(
            focused: _focused,
            radius: ShellMetrics.itemRadius,
            color: SidebarColors.focusRing,
          ),
          child: Row(
            children: [
              icon,
              // The gap, label and count are all part of what is
              // uncovered, so a narrow frame of the fold has nothing fixed
              // but the icon.
              if (w.showLabel)
                Expanded(
                  child: SidebarReveal(
                    openWidth: SidebarItem.revealWidth,
                    opacity: w.labelOpacity,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: ShellMetrics.labelGap,
                        end: ShellMetrics.labelEnd,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              w.label,
                              style: w.active
                                  ? SidebarText.itemActive
                                  : _hovered
                                  ? SidebarText.itemHover
                                  : SidebarText.item,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (w.isNew) ...[
                            const SizedBox(width: ShellMetrics.badgeGap),
                            const NavBadge.tag(),
                          ],
                          if (w.badge > 0) ...[
                            const SizedBox(width: ShellMetrics.badgeGap),
                            NavBadge(count: w.badge),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final shown = enabled
        ? tile
        : Opacity(opacity: ShellMetrics.disabledOpacity, child: tile);
    final reason = enabled ? null : (w.disabledReason ?? 'Not available yet.');

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShellMetrics.itemInset,
        0,
        ShellMetrics.itemInset,
        ShellMetrics.itemGap,
      ),
      // Folded, the name comes out beside the icon with the rest of the
      // peek (2026-12-11); open, only an unavailable row says
      // why. The portal is always in the tree, so folding and opening
      // keep the item's state.
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) =>
            w.rail ? _peekLabel(context, enabled) : const SizedBox.shrink(),
        child: CompositedTransformTarget(
          link: _link,
          child: w.rail || reason == null
              ? shown
              : Tooltip(message: '${w.label}: $reason', child: shown),
        ),
      ),
    );
  }

  /// This item's part of the peek, pinned beside its tile. The pointer on
  /// it keeps the peek out and lights the item; a click goes where the
  /// item goes. A screen reader has the item itself, so hears none of it.
  Widget _peekLabel(BuildContext context, bool enabled) {
    final w = widget;
    final peek = w.peek;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final slide = Tween<Offset>(
      begin: Offset(ltr ? -_peekSlide : _peekSlide, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _reveal, curve: Curves.easeOutCubic));
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        targetAnchor: ltr ? Alignment.centerRight : Alignment.centerLeft,
        followerAnchor: ltr ? Alignment.centerLeft : Alignment.centerRight,
        offset: Offset(ltr ? _peekGap : -_peekGap, 0),
        child: ExcludeSemantics(
          child: FadeTransition(
            opacity: _reveal,
            child: SlideTransition(
              position: slide,
              child: MouseRegion(
                cursor: enabled
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.forbidden,
                onEnter: (_) {
                  peek?.enter();
                  if (enabled) _setHovered(true);
                },
                onExit: (_) {
                  peek?.exit();
                  _setHovered(false);
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: w.onTap,
                  child: RailPeekLabel(
                    label: w.label,
                    active: w.active,
                    hovered: _hovered,
                    enabled: enabled,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// From the tile's edge to the name: past the rail's edge, and a
  /// little more.
  static const double _peekGap = ShellMetrics.itemInset + 12;

  /// How far, as a share of its width, the name slides in.
  static const double _peekSlide = 0.06;
}

/// A small count chip: unread notices on a sidebar item, on Damage Reports
/// and every other destination that has them (the counts the shell
/// already reads). [NavBadge.dot] is the folded rail's mark, whose count
/// the item's tooltip and screen reader label carry.
class NavBadge extends StatelessWidget {
  const NavBadge({required this.count, super.key}) : _dot = false, _tag = false;

  const NavBadge.dot({super.key}) : count = 0, _dot = true, _tag = false;

  /// "New": a quiet gold tag, for a destination something marks as new.
  const NavBadge.tag({super.key}) : count = 0, _dot = false, _tag = true;

  final int count;
  final bool _dot;
  final bool _tag;

  @override
  Widget build(BuildContext context) {
    if (_dot) {
      return Container(
        width: ShellMetrics.badgeDot,
        height: ShellMetrics.badgeDot,
        decoration: BoxDecoration(
          color: SidebarColors.badgeFill,
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(
              color: SidebarColors.canvas,
              width: ShellMetrics.badgeDotRing,
            ),
          ),
        ),
      );
    }
    if (_tag) {
      return ExcludeSemantics(
        child: Container(
          height: SidebarMetrics.tagHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: SidebarMetrics.tagPadding,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: SidebarColors.tagFill,
            borderRadius: const BorderRadius.all(
              Radius.circular(SidebarMetrics.tagHeight / 2),
            ),
          ),
          child: Text('New', style: SidebarText.tag),
        ),
      );
    }
    return ExcludeSemantics(
      child: Container(
        height: ShellMetrics.badgeHeight,
        constraints: const BoxConstraints(minWidth: ShellMetrics.badgeHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: ShellMetrics.badgePadding,
        ),
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: ShellColors.badgeFill,
          borderRadius: BorderRadius.all(
            Radius.circular(ShellMetrics.badgeHeight / 2),
          ),
        ),
        child: Text(count > 99 ? '99+' : '$count', style: ShellText.badge),
      ),
    );
  }
}
