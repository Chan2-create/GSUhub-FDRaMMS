import 'package:flutter/material.dart' show IconData;

import '../../../core/routing/route_paths.dart';
import '../../../core/theme/shell_tokens.dart';

/// One entry in the admin sidebar.
class AdminNavItem {
  const AdminNavItem({
    required this.label,
    required this.iconAsset,
    required this.path,
    required this.isEnabled,
    this.disabledReason,
    this.fallbackIcon,
  });

  final String label;

  /// The item's icon: one of the frame's Lucide set ([ShellIcons],
  /// 2026-12-04), which replaced the Figma exports and Material
  /// fallbacks, mixed filled and outlined, on four canvas sizes.
  final String? iconAsset;

  /// Drawn when [iconAsset] is null.
  final IconData? fallbackIcon;

  final String path;

  /// Whether the destination is built yet. Only Dashboard is, in 2.A.
  final bool isEnabled;

  /// Tooltip shown on a disabled item, naming the objective that builds
  /// it — so a teammate clicking around knows this is unfinished rather
  /// than broken.
  final String? disabledReason;
}

/// A titled group of sidebar entries ("Overview", "Management", "System").
class AdminNavGroup {
  const AdminNavGroup({required this.label, required this.items});

  final String label;
  final List<AdminNavItem> items;
}

/// The sidebar structure, read from Figma node `196:534` in the order and
/// grouping the design specifies.
///
/// Items resolve to a real screen as their objective landed: Dashboard in
/// 2.A; Damage Reports, Task Assignment and Work Order Management in 2.B;
/// Personnel, Analytics and User Accounts in 2.C; Inventory Management and
/// Facilities (named Facilities & Equipment until 2026-12-09) in 6. Notifications (7.A) and Map View
/// (2026-11-12) left the sidebar on 2026-11-26: the header's bell opens
/// the notifications, and the map is on Damage Reports. An item that is not built stays disabled with a tooltip
/// saying why: a tile that goes nowhere reads as broken; a tile that says
/// why reads as a decision.
const List<AdminNavGroup> adminNavGroups = [
  AdminNavGroup(
    label: 'Overview',
    items: [
      AdminNavItem(
        label: 'Dashboard',
        iconAsset: ShellIcons.dashboard,
        path: RoutePaths.adminDashboard,
        isEnabled: true,
      ),
      // Damage Reports until 2026-12-16: the GSU Administrator asked for
      // this name, as what is reported is not only damage. Comments
      // written before then still say Damage Reports.
      AdminNavItem(
        label: 'Work Order Reports',
        iconAsset: ShellIcons.reports,
        path: RoutePaths.adminReports,
        isEnabled: true,
      ),
      AdminNavItem(
        label: 'Inventory Management',
        iconAsset: ShellIcons.inventory,
        path: RoutePaths.adminInventory,
        isEnabled: true,
      ),
      AdminNavItem(
        label: 'Personnel',
        iconAsset: ShellIcons.personnel,
        path: RoutePaths.adminPersonnel,
        isEnabled: true,
      ),
    ],
  ),
  AdminNavGroup(
    label: 'Management',
    items: [
      AdminNavItem(
        label: 'Task Assignment',
        iconAsset: ShellIcons.tasks,
        path: RoutePaths.adminTaskAssignment,
        isEnabled: true,
      ),
      // Added from node 202:5355, which carries this item in its own
      // sidebar; the newer dashboard frame (196:534) never gained it, so
      // 2.A had no entry to build. Without it the screen has no way in.
      // The only deviation from the 2.A sidebar, and a deliberate one.
      AdminNavItem(
        label: 'Work Order Management',
        iconAsset: ShellIcons.workOrders,
        path: RoutePaths.adminWorkOrders,
        isEnabled: true,
      ),
      // No Map View item since 2026-11-26: the map is on Damage Reports.
      AdminNavItem(
        label: 'Analytics',
        iconAsset: ShellIcons.analytics,
        path: RoutePaths.adminAnalytics,
        isEnabled: true,
      ),
    ],
  ),
  AdminNavGroup(
    label: 'System',
    items: [
      AdminNavItem(
        label: 'User Accounts',
        iconAsset: ShellIcons.users,
        path: RoutePaths.adminUsers,
        isEnabled: true,
      ),
      // Objective 6.C, no design: the buildings and rooms reports are filed
      // against. Beside User Accounts, the other registry the system keeps.
      // Its equipment and room QR codes went on 2026-12-09.
      AdminNavItem(
        label: 'Facilities',
        iconAsset: ShellIcons.facilities,
        path: RoutePaths.adminFacilities,
        isEnabled: true,
      ),
      // No Notifications item since 2026-11-26: each item counts its own
      // unread notices, and the header's bell opens the whole list.
      // The audit trail, read-only (2026-12-01).
      AdminNavItem(
        label: 'Audit Log',
        iconAsset: ShellIcons.audit,
        path: RoutePaths.adminAudit,
        isEnabled: true,
      ),
      AdminNavItem(
        label: 'Settings',
        iconAsset: ShellIcons.settings,
        path: RoutePaths.adminSettings,
        isEnabled: true,
      ),
    ],
  ),
];
