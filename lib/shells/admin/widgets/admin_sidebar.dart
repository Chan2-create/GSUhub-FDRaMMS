import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/themed_svg.dart';
import '../../../features/user_management/presentation/profile_providers.dart';
import '../../page_refresh.dart';
import '../onboarding_tour.dart';
import 'admin_nav_items.dart';

/// Persistent admin navigation rail (Figma node `196:534`).
///
/// Indigo panel, gold pill on the active item, grouped sections, and a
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
    child: ColoredBox(
      color: AppColors.sidebarBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!rail)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 27, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'GSU Administration',
                      style: AppTextStyles.sidebarTitle,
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
              padding: EdgeInsets.only(top: rail ? 20 : 24, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final group in adminNavGroups) ...[
                    if (rail)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Divider(height: 1, color: Color(0x33FFFFFF)),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
                        child: Text(
                          group.label,
                          style: AppTextStyles.sidebarGroupLabel,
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
                    const SizedBox(height: 20),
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

/// The tint under the pointer on a menu item (2026-12-01).
const Color _hover = Color(0x26FFFFFF);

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
      color: AppColors.textOnDark,
    ),
  );
}

class _NavTile extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final foreground = isActive ? AppColors.onAccentGold : AppColors.textOnDark;

    if (rail) return _railTile(context, foreground);

    final tile = Semantics(
      selected: isActive,
      button: true,
      enabled: item.isEnabled,
      label: badge > 0 ? '${item.label}, $badge unread' : null,
      child: InkWell(
        onTap: item.isEnabled ? () => _go(context) : null,
        borderRadius: BorderRadius.circular(12),
        hoverColor: _hover,
        child: Container(
          height: 45,
          decoration: isActive
              ? BoxDecoration(
                  color: AppColors.accentGold,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      offset: Offset(0, 4),
                      blurRadius: 4,
                    ),
                  ],
                )
              : null,
          child: Row(
            children: [
              const SizedBox(width: 13),
              SizedBox(width: 24, height: 24, child: _icon(foreground)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  item.label,
                  style: isActive
                      ? AppTextStyles.sidebarItemActive
                      : AppTextStyles.sidebarItem,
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
                    decoration: BoxDecoration(
                      color: AppColors.notificationBadge,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: AppTextStyles.badgeText.copyWith(
                        color: Colors.white,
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

    if (item.isEnabled) return tile;

    return Tooltip(
      message: item.disabledReason ?? 'Not available yet.',
      child: Opacity(opacity: 0.55, child: tile),
    );
  }

  /// In the drawer, the panel closes as the page changes. Pressed again
  /// on its own module, the page is read again (2026-11-25).
  Future<void> _go(BuildContext context) async {
    final drawer = Scaffold.maybeOf(context);
    await navigateFromNav(
      context,
      location: location,
      target: item.path,
      inModule: isActive,
    );
    drawer?.closeDrawer();
  }

  /// The rail's tile: the icon in the gold pill, the name in a tooltip,
  /// the count as a red bubble on the icon.
  Widget _railTile(BuildContext context, Color foreground) {
    final tile = Semantics(
      selected: isActive,
      button: true,
      enabled: item.isEnabled,
      label: badge > 0 ? '${item.label}, $badge unread' : item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: item.isEnabled ? () => _go(context) : null,
        borderRadius: BorderRadius.circular(12),
        hoverColor: _hover,
        child: Container(
          height: 45,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: isActive
              ? BoxDecoration(
                  color: AppColors.accentGold,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      offset: Offset(0, 4),
                      blurRadius: 4,
                    ),
                  ],
                )
              : null,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(width: 24, height: 24, child: _icon(foreground)),
                if (badge > 0)
                  Positioned(
                    top: -6,
                    right: -10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.notificationBadge,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: AppTextStyles.badgeText.copyWith(
                          color: Colors.white,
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
    final asset = item.iconAsset;
    if (asset == null) {
      // Map View's Figma node has no glyph; Facilities & Equipment has no
      // design at all.
      return Icon(
        item.fallbackIcon ?? Icons.location_on_outlined,
        size: 22,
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
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: Color(0xB8000000))),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Tooltip(
            message: '$whole\nSystem Administrator',
            child: Container(
              width: 34,
              height: 31,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.sidebarBackground,
                shape: BoxShape.circle,
              ),
              child: Text(
                _initials(displayName),
                style: AppTextStyles.sidebarFooterName.copyWith(
                  color: AppColors.accentGold,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 67,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: Color(0xB8000000))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 21),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 31,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.sidebarBackground,
              shape: BoxShape.circle,
            ),
            child: Text(
              _initials(displayName),
              style: AppTextStyles.sidebarFooterName.copyWith(
                color: AppColors.accentGold,
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Tooltip(
              message: '$whole\nSystem Administrator',
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: AppTextStyles.sidebarFooterName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'System Administrator',
                    style: AppTextStyles.sidebarFooterRole,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.length == 1
        ? trimmed.toUpperCase()
        : trimmed.substring(0, 2).toUpperCase();
  }
}
