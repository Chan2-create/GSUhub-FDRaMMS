import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/breakpoints.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import 'shell_icon.dart';

/// The top bar's building blocks (2026-12-04): one height, one radius,
/// one hover, one focus ring for every control in the bar, and one kind
/// of popover for everything that opens from it.
///
/// Each control keeps its own hover and focus, so the pointer moving over
/// the bar rebuilds that control alone, never the bar or the shell.

/// Which edge of its control a popover lines up with; [anchor] leaves it
/// to the menu's own placement, which opens upward where there is no room
/// below (the sidebar's user block at the window's foot).
enum PopoverEdge { start, end, anchor }

/// What draws an icon control that opens a popover: the top bar's
/// [BarIconButton] by default.
typedef PopoverTrigger = Widget Function(
  BuildContext context, {
  required String icon,
  required String tooltip,
  required bool open,
  required VoidCallback onPressed,
  int badge,
});

/// The top bar's trigger: a [BarIconButton].
Widget barIconTrigger(
  BuildContext context, {
  required String icon,
  required String tooltip,
  required bool open,
  required VoidCallback onPressed,
  int badge = 0,
}) => BarIconButton(
  icon: icon,
  tooltip: tooltip,
  open: open,
  onPressed: onPressed,
  badge: badge,
);

/// The icon size of the bar's own controls (2026-12-04): the sidebar's,
/// so the two frames draw their icons alike; on a phone-width window,
/// where the console has no sidebar beside the bar, the bar's own 18.
double barControlIcon(BuildContext context) =>
    Breakpoints.widthOf(context) < Breakpoints.compact
    ? BarMetrics.icon
    : ShellMetrics.iconSize;

/// A popover under one of the bar's controls: a rounded panel on the
/// bar's surface, [width] wide, its [edge] level with the control's,
/// [BarMetrics.popoverGap] below it. Escape and a press outside close it.
///
/// Opening, it takes keyboard focus into the panel, so Escape, Tab and
/// the arrows work there however it was opened; closing, it gives focus
/// back to where it was, unless a dialog the panel opened has taken it.
/// The search keeps focus in its field instead ([takeFocus] false).
///
/// [builder] draws the control, told whether the panel is open and given
/// what opens or closes it; [panel] draws the panel, given what closes it.
class BarPopover extends StatefulWidget {
  const BarPopover({
    required this.width,
    required this.panel,
    required this.builder,
    this.edge = PopoverEdge.end,
    this.takeFocus = true,
    this.onOpen,
    this.onClose,
    super.key,
  });

  final double width;
  final PopoverEdge edge;
  final bool takeFocus;
  final Widget Function(BuildContext context, VoidCallback close) panel;
  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  builder;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  State<BarPopover> createState() => BarPopoverState();
}

class BarPopoverState extends State<BarPopover> {
  final MenuController _menu = MenuController();
  BuildContext? _anchor;

  /// Where focus was when the panel opened.
  FocusNode? _returnTo;

  bool get isOpen => _menu.isOpen;

  /// Opens the panel, lined up with the control and kept inside the
  /// window, [BarMetrics.padding] from its edges.
  void open() {
    _returnTo = FocusManager.instance.primaryFocus;
    final anchor = _anchor;
    final box = anchor?.findRenderObject() as RenderBox?;
    if (anchor == null ||
        box == null ||
        !box.hasSize ||
        widget.edge == PopoverEdge.anchor) {
      _menu.open();
      return;
    }
    final size = box.size;
    var dx = switch (widget.edge) {
      PopoverEdge.end => size.width - widget.width,
      _ => 0.0,
    };
    final overlay = Overlay.maybeOf(anchor)?.context.findRenderObject();
    if (overlay is RenderBox && overlay.hasSize) {
      final left = box.localToGlobal(Offset.zero, ancestor: overlay).dx;
      final room = overlay.size.width - BarMetrics.padding;
      dx = math.min(dx, room - left - widget.width);
      dx = math.max(dx, BarMetrics.padding - left);
    }
    _menu.open(position: Offset(dx, size.height + BarMetrics.popoverGap));
  }

  void close() => _menu.close();

  void _toggle() => _menu.isOpen ? close() : open();

  void _onClose() {
    widget.onClose?.call();
    final back = _returnTo;
    _returnTo = null;
    if (!widget.takeFocus || back == null || back.context == null) return;
    // Focus left with the panel, and fell back to the page's scope: give
    // it back. Held by a dialog the panel opened, it stays there.
    final now = FocusManager.instance.primaryFocus;
    if (now == null || now is FocusScopeNode || now.context == null) {
      back.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: _menu,
    onOpen: widget.onOpen,
    onClose: _onClose,
    style: barPopoverStyle(),
    menuChildren: [
      FocusScope(
        autofocus: widget.takeFocus,
        child: SizedBox(
          width: widget.width,
          child: Builder(builder: (context) => widget.panel(context, close)),
        ),
      ),
    ],
    builder: (context, controller, _) {
      _anchor = context;
      return widget.builder(context, controller.isOpen, _toggle);
    },
  );
}

/// The popovers' panel: the bar's surface, a 1px edge, 12px corners and a
/// soft shadow; the panel's content sets its own padding.
MenuStyle barPopoverStyle() => MenuStyle(
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  backgroundColor: WidgetStatePropertyAll(BarColors.surface),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  shadowColor: WidgetStatePropertyAll(BarColors.popoverShadow),
  elevation: const WidgetStatePropertyAll(BarMetrics.popoverElevation),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(
        Radius.circular(BarMetrics.popoverRadius),
      ),
      side: BorderSide(color: BarColors.border),
    ),
  ),
);

/// Hover and keyboard focus for one of the bar's controls, drawn by
/// [builder]; a press runs [onPressed]. Its own state, so only it
/// rebuilds as the pointer comes and goes.
class BarPressable extends StatefulWidget {
  const BarPressable({
    required this.onPressed,
    required this.builder,
    this.radius = BarMetrics.controlRadius,
    super.key,
  });

  final VoidCallback? onPressed;
  final double radius;
  final Widget Function(BuildContext context, bool hovered, bool focused)
  builder;

  @override
  State<BarPressable> createState() => _BarPressableState();
}

class _BarPressableState extends State<BarPressable> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.all(Radius.circular(widget.radius));
    return InkWell(
      onTap: widget.onPressed,
      onHover: (value) => setState(() => _hovered = value),
      onFocusChange: (value) => setState(() => _focused = value),
      mouseCursor: widget.onPressed == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      borderRadius: radius,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: BarColors.pressed,
      child: widget.builder(context, _hovered, _focused && keyboardFocus),
    );
  }
}

/// A square ghost button: an icon, no fill at rest, a fill under the
/// pointer and while its popover is open, and the focus ring.
class BarIconButton extends StatelessWidget {
  const BarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.open = false,
    this.badge = 0,
    super.key,
  });

  final String icon;

  /// Says what it does, to the pointer and to a screen reader.
  final String tooltip;
  final VoidCallback? onPressed;

  /// Its popover is open.
  final bool open;

  /// A count over its corner: the bell's unread notices.
  final int badge;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      expanded: open,
      child: BarPressable(
        onPressed: onPressed,
        builder: (context, hovered, focused) => Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: motionDuration(context, ShellMetrics.stateDuration),
              width: BarMetrics.control,
              height: BarMetrics.control,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: open
                    ? BarColors.pressed
                    : hovered
                    ? BarColors.hover
                    : Colors.transparent,
                borderRadius: const BorderRadius.all(
                  Radius.circular(BarMetrics.controlRadius),
                ),
              ),
              foregroundDecoration: focusRing(
                focused: focused,
                radius: BarMetrics.controlRadius,
                color: BarColors.focusRing,
              ),
              child: ShellIcon(
                icon,
                size: barControlIcon(context),
                color: hovered || open ? BarColors.iconActive : BarColors.icon,
              ),
            ),
            if (badge > 0)
              PositionedDirectional(
                top: -BarMetrics.badgeOffset,
                end: -BarMetrics.badgeOffset,
                child: BarBadge(count: badge),
              ),
          ],
        ),
      ),
    ),
  );
}

/// An unread count: white on red, in a ring of the bar's colour.
class BarBadge extends StatelessWidget {
  const BarBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Container(
        height: BarMetrics.badgeHeight + 2 * BarMetrics.badgeRing,
        constraints: const BoxConstraints(
          minWidth: BarMetrics.badgeHeight + 2 * BarMetrics.badgeRing,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: BarMetrics.badgePadding,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: BarColors.badgeFill,
          borderRadius: const BorderRadius.all(
            Radius.circular(BarMetrics.badgeHeight),
          ),
          border: Border.all(
            color: BarColors.surface,
            width: BarMetrics.badgeRing,
          ),
        ),
        child: Text(count > 99 ? '99+' : '$count', style: BarText.badge),
      ),
    ),
  );
}

/// The bar's outline button: an icon, a label, and a chevron when it opens
/// a popover. Quieter than a filled button, as nothing in the bar is the
/// page's main action. [busy] shows a spinner in place of the icon.
class BarButton extends StatelessWidget {
  const BarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.open = false,
    this.busy = false,
    this.chevron = false,
    super.key,
  });

  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool open;
  final bool busy;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      expanded: chevron ? open : null,
      enabled: onPressed != null,
      child: BarPressable(
        onPressed: busy ? null : onPressed,
        builder: (context, hovered, focused) => AnimatedContainer(
          duration: motionDuration(context, ShellMetrics.stateDuration),
          height: BarMetrics.control,
          padding: const EdgeInsets.symmetric(
            horizontal: BarMetrics.controlPadding,
          ),
          decoration: BoxDecoration(
            color: open
                ? BarColors.pressed
                : hovered
                ? BarColors.hover
                : BarColors.surface,
            borderRadius: const BorderRadius.all(
              Radius.circular(BarMetrics.controlRadius),
            ),
            border: Border.all(
              color: hovered || open ? BarColors.fieldHover : BarColors.border,
            ),
          ),
          foregroundDecoration: focusRing(
            focused: focused,
            radius: BarMetrics.controlRadius,
            color: BarColors.focusRing,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox.square(
                  dimension: BarMetrics.iconSmall,
                  child: CircularProgressIndicator(
                    strokeWidth: ShellMetrics.focusRingWidth,
                    color: BarColors.iconActive,
                  ),
                )
              else
                ShellIcon(
                  icon,
                  size: barControlIcon(context),
                  color: BarColors.iconActive,
                ),
              const SizedBox(width: BarMetrics.iconGap),
              Text(label, style: BarText.button),
              if (chevron) ...[
                const SizedBox(width: BarMetrics.iconGapTight),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: motionDuration(context, ShellMetrics.stateDuration),
                  child: ShellIcon(
                    ShellIcons.chevronDown,
                    size: BarMetrics.iconSmall,
                    color: BarColors.icon,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}

/// A key cap: "/", "Ctrl K", "Esc", "↵".
class Kbd extends StatelessWidget {
  const Kbd(this.label, {this.icon, super.key});

  final String label;

  /// An icon in place of [label]: the arrows and Enter.
  final String? icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: BarMetrics.kbdHeight,
      constraints: const BoxConstraints(minWidth: BarMetrics.kbdHeight),
      padding: const EdgeInsets.symmetric(horizontal: BarMetrics.kbdPadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: BarColors.surface,
        borderRadius: const BorderRadius.all(
          Radius.circular(BarMetrics.kbdRadius),
        ),
        border: Border.all(color: BarColors.border),
      ),
      child: switch (icon) {
        final asset? => ShellIcon(
          asset,
          size: BarMetrics.kbdIcon,
          color: BarColors.icon,
        ),
        null => Text(label, style: BarText.kbd),
      },
    ),
  );
}

/// The square at a popover row's start: an icon on a quiet tile.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {this.color, this.fill, super.key});

  final String icon;
  final Color? color;
  final Color? fill;

  @override
  Widget build(BuildContext context) => Container(
    width: BarMetrics.tile,
    height: BarMetrics.tile,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill ?? BarColors.tile,
      borderRadius: const BorderRadius.all(
        Radius.circular(BarMetrics.tileRadius),
      ),
    ),
    child: ShellIcon(
      icon,
      size: BarMetrics.iconSmall,
      color: color ?? BarColors.tileIcon,
    ),
  );
}

/// One row in a popover: [leading], a title and an optional [caption],
/// and [trailing]. A fill under the pointer and when [highlighted] (the
/// row the arrow keys are on), and the focus ring.
class PopoverRow extends StatelessWidget {
  const PopoverRow({
    required this.title,
    required this.onTap,
    this.leading,
    this.caption,
    this.captionLines = 1,
    this.footnote,
    this.trailing,
    this.titleWidget,
    this.highlighted = false,
    this.danger = false,
    this.strong = false,
    this.autofocus = false,
    this.semanticLabel,
    super.key,
  });

  final String title;

  /// Drawn in place of [title], which a screen reader still reads.
  final Widget? titleWidget;
  final String? caption;
  final int captionLines;

  /// A third, quiet line: when a notice came.
  final String? footnote;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool highlighted;
  final bool danger;
  final bool strong;
  final bool autofocus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = danger ? BarColors.danger : null;
    final titleStyle = (strong ? BarText.rowTitleStrong : BarText.rowTitle)
        .copyWith(color: ink);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BarMetrics.popoverInset),
      child: Semantics(
        button: true,
        label: semanticLabel ?? [title, ?caption, ?footnote].join('. '),
        excludeSemantics: true,
        child: _PopoverPressable(
          onTap: onTap,
          autofocus: autofocus,
          highlighted: highlighted,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: caption == null ? BarMetrics.row : BarMetrics.richRow,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BarMetrics.rowPadding,
                vertical: BarMetrics.popoverInset,
              ),
              child: Row(
                crossAxisAlignment: footnote == null
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  if (leading case final leading?) ...[
                    leading,
                    const SizedBox(width: BarMetrics.controlPadding),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleWidget ??
                            Text(
                              title,
                              style: titleStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        if (caption case final caption?)
                          Text(
                            caption,
                            style: BarText.caption,
                            maxLines: captionLines,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (footnote case final footnote?)
                          Text(footnote, style: BarText.footnote),
                      ],
                    ),
                  ),
                  if (trailing case final trailing?) ...[
                    const SizedBox(width: BarMetrics.gap),
                    trailing,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PopoverPressable extends StatefulWidget {
  const _PopoverPressable({
    required this.onTap,
    required this.child,
    required this.highlighted,
    required this.autofocus,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool highlighted;
  final bool autofocus;

  @override
  State<_PopoverPressable> createState() => _PopoverPressableState();
}

class _PopoverPressableState extends State<_PopoverPressable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(BarMetrics.rowRadius));
    return Container(
      foregroundDecoration: focusRing(
        focused: _focused && keyboardFocus,
        radius: BarMetrics.rowRadius,
        color: BarColors.focusRing,
      ),
      decoration: BoxDecoration(
        color: widget.highlighted ? BarColors.hover : Colors.transparent,
        borderRadius: radius,
      ),
      child: InkWell(
        onTap: widget.onTap,
        autofocus: widget.autofocus,
        onFocusChange: (value) => setState(() => _focused = value),
        borderRadius: radius,
        mouseCursor: widget.onTap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        hoverColor: BarColors.hover,
        focusColor: BarColors.hover,
        highlightColor: BarColors.pressed,
        splashColor: Colors.transparent,
        child: widget.child,
      ),
    );
  }
}

/// A popover's heading: its title, and an action at the end.
class PopoverHeader extends StatelessWidget {
  const PopoverHeader({required this.title, this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: BarMetrics.popoverHeader,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: BarMetrics.popoverPadding,
        end: BarMetrics.popoverInset,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: BarText.panelTitle),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A group's name inside a popover: sentence case, muted.
class PopoverLabel extends StatelessWidget {
  const PopoverLabel(this.label, {this.trailing, super.key});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      BarMetrics.popoverPadding,
      BarMetrics.controlPadding,
      BarMetrics.popoverPadding,
      BarMetrics.popoverInset,
    ),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(child: Text(label, style: BarText.group)),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A hairline across a popover.
class PopoverDivider extends StatelessWidget {
  const PopoverDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: BarMetrics.popoverInset * 2 + 1,
    thickness: 1,
    color: BarColors.border,
  );
}

/// A popover's quiet text button: Mark all as read, Today.
class PopoverTextButton extends StatelessWidget {
  const PopoverTextButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = onPressed == null ? BarColors.icon : BarColors.focusRing;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: BarPressable(
        onPressed: onPressed,
        radius: BarMetrics.rowRadius,
        builder: (context, hovered, focused) => AnimatedContainer(
          duration: motionDuration(context, ShellMetrics.stateDuration),
          height: BarMetrics.row - BarMetrics.gap,
          padding: const EdgeInsets.symmetric(
            horizontal: BarMetrics.rowPadding,
          ),
          decoration: BoxDecoration(
            color: hovered && onPressed != null
                ? BarColors.hover
                : Colors.transparent,
            borderRadius: const BorderRadius.all(
              Radius.circular(BarMetrics.rowRadius),
            ),
          ),
          foregroundDecoration: focusRing(
            focused: focused,
            radius: BarMetrics.rowRadius,
            color: BarColors.focusRing,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[
                ShellIcon(icon, size: BarMetrics.iconSmall, color: ink),
                const SizedBox(width: BarMetrics.iconGapTight),
              ],
              Text(
                label,
                style: BarText.button.copyWith(
                  color: ink,
                  fontSize: BarText.caption.fontSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether a popover is being opened from the keyboard: then its first
/// row takes focus, so the arrow keys and Enter carry on from there. A
/// pointer leaves focus where it is.
bool keyboardOpened() => keyboardFocus;
