// Every screen of the three apps, light and dark, for the redesign's final
// check (2026-12-05). Not part of `flutter test`: it lives outside test/
// and writes PNGs. Run from the repo root:
//
//   flutter test tool/screenshots/all_screens_test.dart --update-goldens \
//     --dart-define=SHOTS_DIR=docs/screenshots/redesign/final
//
// The console at a desktop and a phone width; the phone apps at a phone's.
// Drawn by Flutter with the app's real fonts and icons, from the sample
// data the tests use (test/support): no account or database is touched.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';

import '../../test/support/app_fonts.dart';
import '../../test/support/fake_firestore_repositories.dart';
import '../../test/support/fake_notifications.dart';
import '../../test/support/fake_personnel_app.dart';
import '../../test/support/fake_requestor_app.dart';
import '../../test/support/seeded_console.dart';
import 'shot_support.dart';

const String _dir = String.fromEnvironment(
  'SHOTS_DIR',
  defaultValue: 'docs/screenshots/redesign/final',
);

String _slug(String name) =>
    name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');

/// The phone (or computer) set to dark.
void _phoneDark(WidgetTester tester) {
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIconFont();
  });
  tearDown(() => AppColors.brightness = Brightness.light);

  // ------------------------------------------------------------ console

  const consolePages = {
    'Dashboard': RoutePaths.adminDashboard,
    'Damage Reports': RoutePaths.adminReports,
    'Report detail': '/admin/reports/rep-2',
    'Report to review': '/admin/reports/rep-new',
    // The requestor says it is not fixed: Reopen for rework (2026-12-05).
    'Report not fixed': '/admin/reports/rep-7',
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
    'Audit Log': RoutePaths.adminAudit,
    'Settings': RoutePaths.adminSettings,
    'My profile': RoutePaths.adminProfile,
    'Help': RoutePaths.adminHelp,
  };

  for (final MapEntry(key: page, value: path) in consolePages.entries) {
    for (final (label, size) in [
      ('desktop', const Size(1440, 1000)),
      ('phone', const Size(390, 844)),
    ]) {
      for (final dark in [false, true]) {
        final name =
            'console_${_slug(page)}_${label}_${dark ? 'dark' : 'light'}';
        testWidgets(name, (tester) async {
          // The harness boots the app at a route, which the app takes for
          // a phone app; so dark comes the phone apps' way here, from the
          // system's setting. The same tokens draw it.
          if (dark) _phoneDark(tester);
          final app = await seededConsole();
          await app.pump(tester, start: path, size: size);
          await shoot(tester, _dir, name);
        });
      }
    }
  }

  // ------------------------------------------------------------ faculty

  const facultyPages = {
    'Sign in': RoutePaths.staffLogin,
    'Sign up': RoutePaths.staffSignUp,
    'Home': RoutePaths.staffHome,
    'Report damage': RoutePaths.staffSubmitReport,
    'My reports': RoutePaths.staffMyReports,
    'Report tracking': '/staff/reports/r-1',
    // 2026-12-05: on hold with its reason; "Is it fixed?".
    'Report on hold': '/staff/reports/r-4',
    'Is it fixed': '/staff/reports/r-5',
    'Rate the service': '/staff/reports/r-2/rate',
    'Notifications': RoutePaths.staffAlerts,
    'Profile': RoutePaths.staffProfile,
    'Help': RoutePaths.staffHelp,
  };

  for (final MapEntry(key: page, value: path) in facultyPages.entries) {
    final signedOut =
        path == RoutePaths.staffLogin || path == RoutePaths.staffSignUp;
    // Signed out, the sign-in pages are light whatever the phone is set to.
    for (final dark in [false, if (!signedOut) true]) {
      final name = 'faculty_${_slug(page)}_phone_${dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        if (dark) _phoneDark(tester);
        final app = RequestorHarness(
          signedIn: signedOut ? null : fakeRequestor,
          reports: [
            fakeMyReport(
              'r-1',
              status: ReportStatus.inProgress,
              location:
                  'College of Engineering and Technology Building, '
                  'Room 302',
              title: 'Air conditioner leaking water onto the projector',
              workOrderId: 'wo-1',
            ),
            fakeMyReport(
              'r-2',
              status: ReportStatus.completed,
              workOrderId: 'wo-2',
            ).copyWith(
              requestorConfirmation: RepairConfirmation.fixed,
              confirmedAt: DateTime.now(),
            ),
            fakeMyReport(
              'r-4',
              status: ReportStatus.onHold,
              title: 'Leaking faucet in the faculty restroom',
              workOrderId: 'wo-4',
            ),
            fakeMyReport(
              'r-5',
              status: ReportStatus.completed,
              title: 'Flickering lights in Room 101',
              workOrderId: 'wo-5',
            ),
            fakeMyReport(
              'r-3',
              status: ReportStatus.rejected,
              rejectionReason: 'Already reported by another faculty member.',
            ),
          ],
          notices: [
            fakeNotice('n-1', reportId: 'r-1'),
            fakeNotice('n-2'),
          ],
        );
        app.reports.record(
          'r-4',
          StatusChange(
            id: 'hold-1',
            status: ReportStatus.onHold,
            changedAt: DateTime.now().subtract(const Duration(hours: 2)),
            changedBy: fakeTechnician.uid,
            note: 'Parts not available: a replacement valve is on order',
          ),
        );
        await app.pump(tester, start: path);
        await shoot(tester, _dir, name);
      });
    }
  }

  // ------------------------------------------------------------ utility

  const utilityPages = {
    'Home': RoutePaths.personnelDashboard,
    'Tasks': RoutePaths.personnelTasks,
    'My work orders': RoutePaths.personnelWorkOrders,
    'Work order': '/personnel/work-orders/wo-1',
    // 2026-12-05: the same work on hold, with issued material.
    'Work order on hold': '/personnel/work-orders/wo-1?hold',
    'Record materials': '/personnel/work-orders/wo-1/materials',
    'Materials and tools': RoutePaths.personnelMaterials,
    'Notifications': RoutePaths.personnelAlerts,
    'Profile': RoutePaths.personnelProfile,
  };

  for (final MapEntry(key: page, value: path) in utilityPages.entries) {
    for (final dark in [false, true]) {
      final name = 'utility_${_slug(page)}_phone_${dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        if (dark) _phoneDark(tester);
        final app = PersonnelHarness();
        final onHold = page == 'Work order on hold';
        await app.seedJob(
          status: onHold ? WorkOrderStatus.onHold : WorkOrderStatus.inProgress,
          diagnosed: page != 'Work order',
        );
        if (onHold) {
          await app.data.firestore
              .collection(TableNames.workOrders)
              .doc('wo-1')
              .update({
                'holdReason': 'Parts not available: ballast on order',
                'heldAt': DateTime.now().subtract(const Duration(hours: 1)),
              });
          await app.data.allocations.allocate(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 4,
            actor: FirestoreHarness.admin,
          );
          await app.data.allocations.issue(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 4,
            actor: FirestoreHarness.admin,
          );
        }
        // Something on every part of Materials & Tools: a tool out, one
        // GSU wants back, and a material recorded.
        await app.data.addTool(
          'tool-2',
          toolCode: 'TL-0002',
          name: 'Pipe Wrench',
        );
        for (final (id, code) in [
          ('tool-1', 'TOOL-TL-0001'),
          ('tool-2', 'TOOL-TL-0002'),
        ]) {
          await app.data.tools.borrowTool(
            toolId: id,
            scannedCode: code,
            borrower: FirestoreHarness.technician,
            workOrderId: 'wo-1',
          );
        }
        final loans = await app.data.tools
            .watchOpenLoansFor(fakeTechnician.uid)
            .first;
        final wrench = loans.fold(
          (list) => list.firstWhere((loan) => loan.toolId == 'tool-2'),
          (_) => null,
        );
        if (wrench != null) {
          await app.data.tools.requestReturn(
            loanId: wrench.id,
            dueAt: DateTime.now().add(const Duration(hours: 3)),
            message: 'Please bring it to the GSU office.',
            actor: FirestoreHarness.admin,
          );
        }
        await app.data.materials.record(
          workOrderId: 'wo-1',
          inventoryItemId: 'inv-led',
          quantity: 3,
          actor: FirestoreHarness.technician,
        );
        await app.pump(tester, start: path.replaceFirst('?hold', ''));
        await shoot(tester, _dir, name);
      });
    }
  }
}
