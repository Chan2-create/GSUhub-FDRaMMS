import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/route_paths.dart';
import '../mobile/floating_nav_bar.dart';

/// The four tabs of the faculty and staff app around the gold +
/// (2026-12-08): Home and Feed, then History and Settings.
///
/// Arranged after SmartMati, the city's own reporting app: Feed is the
/// requestor's reports still under way, as cards; History the finished
/// ones. Notifications and Profile moved to the header (the bell and the
/// avatar) and Help into Settings, so every tab is a place, not an
/// action. Feed keeps the address My Reports had, so a notification's
/// link to a report still lands under it.
enum RequestorTab {
  home('Home', RoutePaths.staffHome, Icons.home_outlined, Icons.home_rounded),
  feed(
    'Feed',
    RoutePaths.staffMyReports,
    Icons.feed_outlined,
    Icons.feed_rounded,
  ),
  history(
    'History',
    RoutePaths.staffHistory,
    Icons.history_rounded,
    Icons.history_rounded,
  ),
  settings(
    'Settings',
    RoutePaths.staffSettings,
    Icons.settings_outlined,
    Icons.settings_rounded,
  );

  const RequestorTab(this.label, this.path, this.icon, this.selectedIcon);

  final String label;
  final String path;

  /// Material stand-ins for the design's glyphs, whose SVGs could not be
  /// exported. The design fills the current tab's glyph (Home, filled,
  /// beside outlined others), so the stand-ins do the same.
  final IconData icon;
  final IconData selectedIcon;

  /// The tab [location] belongs to, or null for a page outside the tabs.
  /// A report's detail page sits under Reports.
  static RequestorTab? of(String location) {
    for (final tab in values) {
      if (location == tab.path || location.startsWith('${tab.path}/')) {
        return tab;
      }
    }
    return null;
  }
}

/// The floating bottom bar: the tabs on a rounded pill with the raised
/// button between them that opens the report form (Objective 7, Phase 2).
/// The shared [FloatingNavBar], with the faculty tabs.
class RequestorBottomBar extends StatelessWidget {
  const RequestorBottomBar({
    required this.location,
    super.key,
    this.badges = const {},
  });

  /// Where the app is. Its tab is highlighted; tapping that tab again from
  /// a page under it (a report's detail) returns to the tab's own page.
  final String location;

  /// A number to show on a tab, by its path. None since 2026-12-08: the
  /// unread notifications are counted on the header's bell.
  final Map<String, int> badges;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      for (final tab in RequestorTab.values)
        FloatingNavTab(
          label: tab.label,
          path: tab.path,
          icon: tab.icon,
          selectedIcon: tab.selectedIcon,
          badge: badges[tab.path] ?? 0,
        ),
    ];
    final current = RequestorTab.of(location);
    return FloatingNavBar(
      tabs: tabs,
      location: location,
      selected: current == null ? null : tabs[current.index],
      centerLabel: 'Report',
      centerTooltip: 'Report damage',
      onCenterAction: () => context.push(RoutePaths.staffSubmitReport),
    );
  }
}
