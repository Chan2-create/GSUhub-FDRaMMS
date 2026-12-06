import 'package:flutter/material.dart';

import '../../core/routing/route_paths.dart';
import '../mobile/floating_nav_bar.dart';
import 'personnel_shell.dart';

/// The floating bottom bar for the personnel (Utility) app: the tabs on a
/// rounded pill with the raised Scan button between them (Objective 7,
/// Phase 2). The shared [FloatingNavBar], with the personnel tabs.
class PersonnelBottomBar extends StatelessWidget {
  const PersonnelBottomBar({
    required this.location,
    required this.onScan,
    super.key,
    this.badges = const {},
  });

  /// Where the app is. Its tab is highlighted; tapping that tab again from
  /// a page under it (a work order's detail) returns to the tab's own page.
  final String location;

  /// Unread notices by tab path, each shown as a number on its tab.
  final Map<String, int> badges;

  /// Callback when Scan button is pressed.
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      FloatingNavTab(
        label: PersonnelTab.home.label,
        path: PersonnelTab.home.path,
        icon: PersonnelTab.home.icon,
        selectedIcon: PersonnelTab.home.selectedIcon,
        badge: badges[PersonnelTab.home.path] ?? 0,
      ),
      FloatingNavTab(
        label: PersonnelTab.tasks.label,
        path: PersonnelTab.tasks.path,
        icon: PersonnelTab.tasks.icon,
        selectedIcon: PersonnelTab.tasks.selectedIcon,
        badge: badges[PersonnelTab.tasks.path] ?? 0,
      ),
      FloatingNavTab(
        label: PersonnelTab.materials.label,
        path: PersonnelTab.materials.path,
        icon: PersonnelTab.materials.icon,
        selectedIcon: PersonnelTab.materials.selectedIcon,
        badge: badges[PersonnelTab.materials.path] ?? 0,
      ),
      FloatingNavTab(
        label: PersonnelTab.profile.label,
        path: PersonnelTab.profile.path,
        icon: PersonnelTab.profile.icon,
        selectedIcon: PersonnelTab.profile.selectedIcon,
        badge: badges[PersonnelTab.profile.path] ?? 0,
      ),
    ];
    final current = PersonnelTab.of(location);
    return FloatingNavBar(
      tabs: tabs,
      location: location,
      selected: current == null ? null : tabs[current.index],
      centerLabel: 'Scan',
      onCenterAction: onScan,
    );
  }
}
