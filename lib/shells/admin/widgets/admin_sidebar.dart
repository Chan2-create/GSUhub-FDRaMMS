import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../page_refresh.dart';
import '../onboarding_tour.dart';
import '../shell/sidebar_brand.dart';
import '../shell/sidebar_controls.dart';
import '../shell/sidebar_item.dart';
import '../shell/sidebar_section.dart';
import 'admin_nav_items.dart';

/// The console's navigation (inset layout, 2026-12-04; second pass the
/// same day): no panel of its own, set straight on the canvas the main
/// panel is inset into, which follows the theme ([SidebarColors]). Pinned
/// at its head, the brand, with the three groups of [adminNavGroups] in a list that
/// scrolls on its own. A round
/// handle on its edge folds it and opens it again.
///
/// Open it is [width] wide with names; folded, [railWidth] with icons
/// and the names in tooltips. Folding, the labels fade first and the
/// width follows; opening, the width comes first and the labels after.
/// Nothing is laid out again mid-way, so nothing is cut or overflows, and
/// the icons hold still. Narrower than Breakpoints.expanded the shell
/// keeps it folded; on a phone-width window it sits, open, in a drawer,
/// where it paints the canvas itself.
///
/// Up and down arrow keys move between its items; Tab moves through them
/// in order; Enter opens one.
///
/// **2026-11-25:** the active item can be pressed again: from a page
/// inside its module (a report's details) it returns to the module's own
/// page, and on that page it reads the page's data again
/// ([navigateFromNav]).
class AdminSidebar extends StatefulWidget {
  const AdminSidebar({
    required this.currentLocation,
    required this.user,
    this.badges = const {},
    this.rail = false,
    this.onToggleCollapsed,
    this.onSignOut,
    super.key,
  });

  /// Folds the sidebar to its icons, or opens it again (2026-12-01);
  /// null where the window leaves no choice (the rail on a tablet, the
  /// drawer on a phone), which hides the toggle.
  final VoidCallback? onToggleCollapsed;

  /// Ends the session, once Logout in the user block's menu is
  /// confirmed.
  final Future<void> Function()? onSignOut;

  static const double width = ShellMetrics.sidebarWidth;

  /// The icon rail's width.
  static const double railWidth = ShellMetrics.railWidth;

  /// Unread notices drawn on items, by path.
  final Map<String, int> badges;

  final String currentLocation;
  final AuthUser? user;

  /// Icons only.
  final bool rail;

  @override
  State<AdminSidebar> createState() => _AdminSidebarState();
}

class _AdminSidebarState extends State<AdminSidebar>
    with SingleTickerProviderStateMixin {
  /// 0 folded, 1 open.
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: ShellMetrics.collapseDuration,
    value: widget.rail ? 0 : 1,
  )..addStatusListener(_onStatus);

  /// Opening: the width over the first 70%. Folding: held while the
  /// labels fade, then over the remaining 60%.
  late final Animation<double> _width = CurvedAnimation(
    parent: _open,
    curve: const Interval(0, 0.7, curve: ShellMetrics.collapseCurve),
    reverseCurve: Interval(0, 0.6, curve: ShellMetrics.collapseCurve.flipped),
  );

  /// Opening: the labels over the last half. Folding: gone in the first
  /// 40%, before the width moves.
  late final Animation<double> _labels = CurvedAnimation(
    parent: _open,
    curve: const Interval(0.5, 1, curve: Curves.easeOut),
    reverseCurve: const Interval(0.6, 1, curve: Curves.easeIn),
  );

  /// Whether the labels are in the tree: from the start of opening until
  /// the end of folding.
  late bool _labelsShown = !widget.rail;

  @override
  void didUpdateWidget(AdminSidebar old) {
    super.didUpdateWidget(old);
    if (old.rail == widget.rail) return;
    _open.duration = motionDuration(context, ShellMetrics.collapseDuration);
    if (widget.rail) {
      _open.reverse();
    } else {
      _labelsShown = true;
      _open.forward();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _labelsShown) {
      setState(() => _labelsShown = false);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rail = widget.rail;
    final showLabels = _labelsShown;

    final toggle = widget.onToggleCollapsed;

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SidebarBrand(labelOpacity: _labels, showLabel: showLabels, rail: rail),
        Expanded(
          child: Shortcuts(
            // On the web the arrows scroll by default; in the sidebar
            // they move between items.
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
              SingleActivator(LogicalKeyboardKey.arrowUp):
                  PreviousFocusIntent(),
            },
            child: FocusTraversalGroup(
              // Scrolls on its own on a short window, with no bar.
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final group in adminNavGroups) ...[
                        SidebarSection(
                          label: group.label,
                          labelOpacity: _labels,
                          showLabel: showLabels,
                          first: group == adminNavGroups.first,
                        ),
                        for (final item in group.items)
                          KeyedSubtree(
                            // What the first-time tour points at
                            // (2026-12-02).
                            key: TourTargets.forNav(item.path),
                            child: _NavItem(
                              item: item,
                              location: widget.currentLocation,
                              badge: widget.badges[item.path] ?? 0,
                              rail: rail,
                              showLabel: showLabels,
                              labelOpacity: _labels,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final panel = Material(
      color: SidebarColors.canvas,
      child: toggle == null
          ? column
          : Stack(
              children: [
                Positioned.fill(child: column),
                // Where the round handle is pinned: the sidebar's edge,
                // level with the brand's row.
                PositionedDirectional(
                  end: 0,
                  top: SidebarMetrics.handleCentre,
                  child: SidebarEdgeHandle(folded: rail, onPressed: toggle),
                ),
              ],
            ),
    );

    // Only this box is rebuilt each frame of the fold; the panel inside is
    // built once and laid out at each width.
    return AnimatedBuilder(
      animation: _width,
      builder: (context, child) => SizedBox(
        width: lerpDouble(
          AdminSidebar.railWidth,
          AdminSidebar.width,
          _width.value,
        ),
        child: child,
      ),
      child: panel,
    );
  }
}

/// A [SidebarItem] bound to its destination.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.item,
    required this.location,
    required this.badge,
    required this.rail,
    required this.showLabel,
    required this.labelOpacity,
  });

  final AdminNavItem item;

  /// The path shown now.
  final String location;
  final int badge;
  final bool rail;
  final bool showLabel;
  final Animation<double> labelOpacity;

  bool get _active => location.startsWith(item.path);

  @override
  Widget build(BuildContext context) => SidebarItem(
    label: item.label,
    icon: item.iconAsset ?? ShellIcons.dashboard,
    active: _active,
    badge: badge,
    rail: rail,
    showLabel: showLabel,
    labelOpacity: labelOpacity,
    disabledReason: item.disabledReason,
    onTap: item.isEnabled ? () => _go(context) : null,
  );

  /// In the drawer, the panel closes as the page changes. Pressed again
  /// on its own module, the page is read again (2026-11-25).
  Future<void> _go(BuildContext context) async {
    final drawer = Scaffold.maybeOf(context);
    await navigateFromNav(
      context,
      location: location,
      target: item.path,
      inModule: _active,
    );
    drawer?.closeDrawer();
  }
}
