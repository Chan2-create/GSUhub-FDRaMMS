import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/themed_svg.dart';
import '../../../features/user_management/presentation/profile_providers.dart';
import '../../page_refresh.dart';
import '../onboarding_tour.dart';
import 'admin_nav_items.dart';

// The sidebar's colours are tokens (2026-12-05; were constants here): the
// groupmates' indigo (3a67920), with dark values.
Color get _sidebarSurface => AppColors.sidebarSurface;
Color get _sidebarFooterSurface => AppColors.sidebarSurfaceDeep;
Color get _sidebarSelected => AppColors.sidebarSelected;
Color get _sidebarSelectedHover => AppColors.sidebarSelectedHover;
const Color _sidebarAccent = AppColors.accentGold;
Color get _sidebarBrandIcon => AppColors.sidebarBrandIcon;
const Color _sidebarInk = AppColors.sidebarInk;
const Color _sidebarMuted = AppColors.sidebarMuted;
Color get _sidebarHover => AppColors.sidebarHover;

/// Persistent admin navigation rail (Figma node `196:534`).
///
/// A deep-indigo, grouped navigation panel with a gold active marker and a
/// user block pinned to the bottom. Narrower than the design allows
/// (Breakpoints.expanded), [rail] draws the same items as icons with
/// their names in tooltips; on a phone the shell puts the full panel in
/// a drawer.
///
/// **2026-11-25:** the active item can be pressed again: from a page
/// inside its module (a report's details) it returns to the module's own
/// page, and on that page it reads the page's data again
/// ([navigateFromNav]).
class AdminSidebar extends StatelessWidget {
  const AdminSidebar({
    required this.currentLocation,
    required this.user,
    this.badges = const {},
    this.rail = false,
    this.onToggleCollapsed,
    super.key,
  });

  /// Folds the sidebar to its icons, or opens it again (2026-12-01);
  /// null where the window leaves no choice (the rail on a tablet, the
  /// drawer on a phone), which hides the toggle.
  final VoidCallback? onToggleCollapsed;

  static const double width = 305;

  /// The icon rail's width.
  static const double railWidth = 76;

  /// Counts drawn on items, by path: the low-stock alerts on Inventory
  /// Management (Objective 6.A, §1.5).
  final Map<String, int> badges;

  final String currentLocation;
  final AuthUser? user;

  /// Icons only.
  final bool rail;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: rail ? railWidth : width,
    child: Container(
      decoration: BoxDecoration(
        color: _sidebarSurface,
        border: const Border(
          right: BorderSide(color: AppColors.sidebarDivider),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!rail)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 8, 0),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _sidebarBrandIcon,
                      borderRadius: AppRadius.large,
                    ),
                    child: const Icon(
                      Icons.grid_view_rounded,
                      color: AppColors.onPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Text(
                      'GSU Administration',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _sidebarInk,
                      ),
                    ),
                  ),
                  if (onToggleCollapsed case final toggle?)
                    _CollapseButton(collapsed: false, onPressed: toggle),
                ],
              ),
            )
          else if (onToggleCollapsed case final toggle?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Center(
                child: _CollapseButton(collapsed: true, onPressed: toggle),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: rail ? 20 : 22, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final group in adminNavGroups) ...[
                    if (rail)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Divider(
                          height: 1,
                          color: AppColors.sidebarDivider,
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                        child: Text(
                          group.label,
                          style: AppTextStyles.sidebarGroupLabel.copyWith(
                            color: _sidebarMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    for (final item in group.items)
                      KeyedSubtree(
                        // What the first-time tour points at (2026-12-02).
                        key: TourTargets.forNav(item.path),
                        child: _NavTile(
                          item: item,
                          location: currentLocation,
                          isActive: currentLocation.startsWith(item.path),
                          badge: badges[item.path] ?? 0,
                          rail: rail,
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          _UserFooter(user: user, rail: rail),
        ],
      ),
    ),
  );
}

/// Folds or opens the sidebar.
class _CollapseButton extends StatelessWidget {
  const _CollapseButton({required this.collapsed, required this.onPressed});

  final bool collapsed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: collapsed ? 'Expand the sidebar' : 'Collapse the sidebar',
    onPressed: onPressed,
    icon: Icon(
      collapsed
          ? Icons.keyboard_double_arrow_right_rounded
          : Icons.keyboard_double_arrow_left_rounded,
      color: _sidebarMuted,
    ),
    style: IconButton.styleFrom(
      hoverColor: _sidebarSelected,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
    ),
  );
}

class _NavTile extends StatefulWidget {
  const _NavTile({
    required this.item,
    required this.location,
    required this.isActive,
    this.badge = 0,
    this.rail = false,
  });

  final AdminNavItem item;

  /// The path shown now.
  final String location;
  final bool isActive;

  /// Above zero, a red count after the label.
  final int badge;

  final bool rail;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isActive = widget.isActive;
    final badge = widget.badge;
    final rail = widget.rail;
    final foreground = isActive || _hovered ? _sidebarAccent : _sidebarInk;

    if (rail) return _railTile(context, foreground);

    final tile = Semantics(
      selected: isActive,
      button: true,
      enabled: item.isEnabled,
      label: badge > 0 ? '${item.label}, $badge unread' : null,
      child: InkWell(
        onTap: item.isEnabled ? () => _go(context) : null,
        onHover: item.isEnabled
            ? (hovered) {
                if (_hovered != hovered) setState(() => _hovered = hovered);
              }
            : null,
        mouseCursor: item.isEnabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        borderRadius: AppRadius.large,
        hoverColor: Colors.transparent,
        splashColor: AppColors.sidebarSplash,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: 46,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(
            color: isActive
                ? _hovered
                      ? _sidebarSelectedHover
                      : _sidebarSelected
                : _hovered
                ? _sidebarHover
                : Colors.transparent,
            borderRadius: AppRadius.large,
            border: Border.all(
              color: _hovered ? AppColors.sidebarHoverRing : Colors.transparent,
            ),
            boxShadow: _hovered
                ? const [
                    BoxShadow(
                      color: Color(0x33000000),
                      offset: Offset(0, 3),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              const SizedBox(width: 9),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: isActive || _hovered ? 3 : 0,
                height: 21,
                decoration: BoxDecoration(
                  color: isActive || _hovered
                      ? _sidebarAccent
                      : Colors.transparent,
                  borderRadius: AppRadius.small,
                ),
              ),
              const SizedBox(width: 10),
              AnimatedScale(
                scale: _hovered ? 1.12 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: _icon(foreground),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.label,
                  style: isActive
                      ? AppTextStyles.sidebarItemActive.copyWith(
                          color: _sidebarAccent,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        )
                      : AppTextStyles.sidebarItem.copyWith(
                          color: _hovered ? _sidebarAccent : _sidebarInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badge > 0)
                ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.notificationBadge,
                      borderRadius: AppRadius.large,
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: AppTextStyles.badgeText.copyWith(
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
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

  /// In the drawer, the panel closes as the page changes. Pressed again
  /// on its own module, the page is read again (2026-11-25).
  Future<void> _go(BuildContext context) async {
    final drawer = Scaffold.maybeOf(context);
    await navigateFromNav(
      context,
      location: widget.location,
      target: widget.item.path,
      inModule: widget.isActive,
    );
    drawer?.closeDrawer();
  }

  /// The rail's tile: the icon in the selected tint, the name in a tooltip,
  /// the count as a red bubble on the icon.
  Widget _railTile(BuildContext context, Color foreground) {
    final item = widget.item;
    final badge = widget.badge;
    final isActive = widget.isActive;
    final tile = Semantics(
      selected: isActive,
      button: true,
      enabled: item.isEnabled,
      label: badge > 0 ? '${item.label}, $badge unread' : item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: item.isEnabled ? () => _go(context) : null,
        onHover: item.isEnabled
            ? (hovered) {
                if (_hovered != hovered) setState(() => _hovered = hovered);
              }
            : null,
        mouseCursor: item.isEnabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        borderRadius: AppRadius.large,
        hoverColor: Colors.transparent,
        splashColor: AppColors.sidebarSplash,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: 48,
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: isActive
                ? _hovered
                      ? _sidebarSelectedHover
                      : _sidebarSelected
                : _hovered
                ? _sidebarHover
                : Colors.transparent,
            borderRadius: AppRadius.large,
            border: Border.all(
              color: _hovered ? AppColors.sidebarHoverRing : Colors.transparent,
            ),
            boxShadow: _hovered
                ? const [
                    BoxShadow(
                      color: Color(0x33000000),
                      offset: Offset(0, 3),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: _hovered ? 1.12 : 1,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: _icon(foreground),
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    top: -6,
                    right: -10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.notificationBadge,
                        borderRadius: AppRadius.large,
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: AppTextStyles.badgeText.copyWith(
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return Tooltip(
      message: item.isEnabled
          ? item.label
          : '${item.label}: ${item.disabledReason ?? 'Not available yet.'}',
      child: item.isEnabled ? tile : Opacity(opacity: 0.55, child: tile),
    );
  }

  Widget _icon(Color color) {
    final item = widget.item;
    final asset = item.iconAsset;
    if (asset == null) {
      return Icon(
        item.fallbackIcon ?? Icons.grid_view_rounded,
        size: 21,
        color: color,
      );
    }
    return SvgPicture.asset(
      colorMapper: themedSvgColors,
      asset,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

/// Who is signed in, pinned under the menu. Logout is no longer here: it
/// is in the header's account menu (2026-11-13).
class _UserFooter extends ConsumerWidget {
  const _UserFooter({required this.user, this.rail = false});

  final AuthUser? user;
  final bool rail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = switch (ref.watch(signedInProfileProvider).value) {
      Success(:final value) => value,
      _ => null,
    };
    final email = profile?.email ?? user?.email ?? '';
    final displayName =
        profile?.fullName ??
        (email.isEmpty ? 'Signed in' : email.split('@').first);
    // The whole name and address, which the panel may cut off.
    final whole = [displayName, if (email.isNotEmpty) email].join('\n');

    if (rail) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: _sidebarFooterSurface,
          border: const Border(
            top: BorderSide(color: AppColors.sidebarDivider),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Tooltip(
            message: '$whole\nSystem Administrator',
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: _sidebarAccent,
                shape: BoxShape.circle,
              ),
              child: Text(
                _initials(displayName),
                style: AppTextStyles.sidebarFooterName.copyWith(
                  color: AppColors.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: _sidebarFooterSurface,
        border: const Border(top: BorderSide(color: AppColors.sidebarDivider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: _sidebarAccent,
              shape: BoxShape.circle,
            ),
            child: Text(
              _initials(displayName),
              style: AppTextStyles.sidebarFooterName.copyWith(
                color: AppColors.onPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Tooltip(
              message: '$whole\nSystem Administrator',
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: AppTextStyles.sidebarFooterName.copyWith(
                      color: _sidebarInk,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'System Administrator',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: _sidebarMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
