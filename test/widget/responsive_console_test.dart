import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/routing/route_paths.dart';

import '../support/app_fonts.dart';
import '../support/fake_personnel_app.dart';
import '../support/seeded_console.dart';

/// Every console page at a phone's, a tablet's, a laptop's and the
/// design's width (360, 768, 1024, 1440): nothing overflows, nothing
/// throws, and the page itself never scrolls sideways.
void main() {
  // The app's real fonts, so the room text takes is the browser's.
  setUpAll(loadAppFonts);

  Future<PersonnelHarness> console() => seededConsole();

  const pages = {
    'Dashboard': RoutePaths.adminDashboard,
    'Reports': RoutePaths.adminReports,
    'Report detail': '/admin/reports/rep-2',
    'Report to review': '/admin/reports/rep-new',
    'Work Orders': RoutePaths.adminWorkOrders,
    'Work order detail': '/admin/work-orders/wo-2',
    'Task Assignment': RoutePaths.adminTaskAssignment,
    'Map View': RoutePaths.adminMapView,
    'Inventory': RoutePaths.adminInventory,
    'Facilities': RoutePaths.adminFacilities,
    'Personnel': RoutePaths.adminPersonnel,
    'Analytics': RoutePaths.adminAnalytics,
    'User Accounts': RoutePaths.adminUsers,
    'Notifications': RoutePaths.adminNotifications,
    'Settings': RoutePaths.adminSettings,
    'My profile': RoutePaths.adminProfile,
  };
  // Small, compact, common, modern and large phones; a tablet, a laptop
  // and the design's own width.
  const widths = [320.0, 360.0, 375.0, 390.0, 430.0, 768.0, 1024.0, 1440.0];

  for (final MapEntry(key: name, value: path) in pages.entries) {
    group(name, () {
      for (final width in widths) {
        testWidgets('fits at ${width.toInt()}px', (tester) async {
          final app = await console();
          // An overflow or any other error fails the test by itself, with
          // the widget and line that caused it.
          await app.pump(tester, start: path, size: Size(width, 900));

          // The page never scrolls sideways: whatever is wider than the
          // window scrolls inside its own card.
          // Measured on the glass: the console is drawn at 90% on
          // anything wider than a phone, in a window that much larger.
          final shell = tester.getRect(find.byType(Scaffold).first);
          expect(shell.left, closeTo(0, 0.01));
          expect(shell.width, closeTo(width, 0.01));
        });
      }
    });
  }
}
