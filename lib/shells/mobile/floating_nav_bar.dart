import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/mobile_tokens.dart';
import '../../core/widgets/press_scale.dart';
import '../page_refresh.dart';

/// One tab of [FloatingNavBar].
class FloatingNavTab {
  const FloatingNavTab({
    required this.label,
    required this.path,
    required this.icon,
    required this.selectedIcon,
    this.badge = 0,
  });

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;
  final int badge;
}

/// The shared floating bottom navigation bar for mobile apps (Objective 7,
/// Phase 2): a white/dark rounded pill floating above the bottom of the
/// screen, with tabs on either side of a raised center action button.
///
/// Layout: [2 tabs] [center action] [2 tabs]
/// - Active tab: navy icon + gold indicator + label
/// - Inactive tab: ink500 icon + label
/// - Center button: navy circle with gold accent, label below
/// - Re-tapping the active tab scrolls to top and refreshes
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    required this.tabs,
    required this.location,
    required this.selected,
    required this.centerLabel,
    this.centerTooltip,
    required this.onCenterAction,
    super.key,
  }) : assert(tabs.length == 4, 'Must have exactly 4 tabs (2 per side)');

  /// The app's current location path.
  final String location;

  /// All tabs: left and right sides.
  final List<FloatingNavTab> tabs;

  /// The currently selected tab, or null.
  final FloatingNavTab? selected;

  /// Label for the center action button.
  final String centerLabel;

  /// What the center button does, in full: its tooltip and what a screen
  /// reader says ("Report damage" for the short "Report"). The label when
  /// null.
  final String? centerTooltip;

  /// Callback when center button is pressed.
  final VoidCallback onCenterAction;

  /// The pill's height, button diameter, and rise.
  static const double _pillHeight = 65;
  static const double _buttonSize = 55;
  static const double _buttonRise = 28;
  static const double _buttonMargin = 12;

  /// The button's slot width in the pill.
  static const double _buttonSlot = _buttonSize + 2 * _buttonMargin;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: _pillHeight + _buttonRise,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            // The pill container
            Container(
              height: _pillHeight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: AppColors.navBar,
                borderRadius: BorderRadius.circular(_pillHeight / 2),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.indigo950.withValues(alpha: 0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Left tabs (2)
                  _half(tabs.sublist(0, 2)),
                  // Center button slot
                  SizedBox(width: _buttonSlot),
                  // Right tabs (2)
                  _half(tabs.sublist(2, 4)),
                ],
              ),
            ),
            // Center action button
            Positioned(
              top: 0,
              child: _CenterActionButton(
                label: centerLabel,
                tooltip: centerTooltip ?? centerLabel,
                onPressed: onCenterAction,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One tab in the navigation bar.
extension on FloatingNavBar {
  /// One half of the pill: its two tabs spread evenly at their own widths.
  /// Should they not fit (a long label, a larger font), the half is scaled
  /// down as a whole rather than overflow or cut a label, as the bar
  /// before it did (2026-12-07).
  Widget _half(List<FloatingNavTab> half) => Expanded(
    child: LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final tab in half)
                _TabItem(
                  tab: tab,
                  isSelected: tab.path == selected?.path,
                  location: location,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.isSelected,
    required this.location,
  });

  final FloatingNavTab tab;
  final bool isSelected;
  final String location;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      isSelected ? tab.selectedIcon : tab.icon,
      size: 22,
      color: isSelected ? AppColors.primary : AppColors.textMuted,
    );

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: tab.badge > 0 ? '${tab.label}, ${tab.badge} unread' : tab.label,
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('nav-tab-${tab.path}'),
        onTap: () => navigateFromNav(
          context,
          location: location,
          target: tab.path,
          inModule: isSelected,
        ),
        radius: 30,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tab.badge > 0)
                Badge(
                  label: Text(
                    tab.badge > 99 ? '99+' : '${tab.badge}',
                    style: const TextStyle(fontSize: 10),
                  ),
                  backgroundColor: AppColors.notificationBadge,
                  textColor: Colors.white,
                  child: icon,
                )
              else
                icon,
              if (isSelected)
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: const BoxDecoration(
                    color: AppColors.accentGold,
                    shape: BoxShape.circle,
                  ),
                )
              else
                const SizedBox(height: 4),
              Text(
                tab.label,
                style: AppTextStyles.navLabel.copyWith(
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The raised center action button (navy with gold accent).
class _CenterActionButton extends StatelessWidget {
  const _CenterActionButton({
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  static const double _size = 55;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: PressScale(
      scale: 0.94,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Container(
              width: _size,
              height: _size,
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_rounded,
                    color: AppColors.accentGold,
                    size: 24,
                  ),
                  Text(
                    label.split(' ').length > 1
                        ? label.split(' ').sublist(0, 1).join()
                        : label,
                    style: const TextStyle(
                      color: AppColors.accentGold,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The bottom padding a page needs to clear the floating bar.
double floatingNavBarBottomInset(BuildContext context) =>
    MobileTokens.bottomBarHeight + MediaQuery.paddingOf(context).bottom;
