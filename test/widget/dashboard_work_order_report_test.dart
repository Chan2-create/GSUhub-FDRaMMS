import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:gsuhub/features/reports/presentation/report_window.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_header.dart';

import '../support/fake_admin_backend.dart';

/// View report on the dashboard (2026-12-13; Export report, 2026-12-11):
/// the report window opens on the period the dashboard shows, any period
/// can be chosen, and Print report opens the PDF in a new tab.
void main() {
  testWidgets('opens the window on the dashboard\'s period, changes period, '
      'and prints', (tester) async {
    tester.view
      ..physicalSize = const Size(1440, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final GoRouter router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminDashboard,
    );
    addTearDown(router.dispose);
    final downloads = FakeFileDownloadService();
    await tester.pumpWidget(
      fakeAdminScope(
        downloads: downloads,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Export report'), findsNothing);
    await tester.tap(find.byKey(DashboardReportButton.buttonKey));
    await tester.pumpAndSettle();

    // The dashboard shows this month; so does the report.
    expect(find.byType(ReportWindow), findsOneWidget);
    expect(find.text('Monthly Work Order Report'), findsOneWidget);
    expect(find.text('Work orders (0)'), findsOneWidget);

    // Every period the dashboard has, Daily to Custom.
    final window = find.byType(ReportWindow);
    for (final range in DashboardRange.values) {
      expect(
        find.descendant(of: window, matching: find.text(range.label)),
        findsOneWidget,
      );
    }
    await tester.tap(
      find.descendant(of: window, matching: find.text('Weekly')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Weekly Work Order Report'), findsOneWidget);
    await tester.tap(
      find.descendant(of: window, matching: find.text('Monthly')),
    );
    await tester.pumpAndSettle();

    // The PDF's fonts load in real time.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ReportWindow.printKey));
      for (var i = 0; i < 50 && downloads.opened.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final opened = downloads.opened.single;
    expect(opened.fileName, startsWith('gsuhub-work-orders-monthly-'));
    expect(opened.mimeType, 'application/pdf');
    expect(String.fromCharCodes(opened.bytes.take(5)), '%PDF-');
    expect(
      find.text('Opened the monthly work order report in a new tab.'),
      findsOneWidget,
    );
  });
}
