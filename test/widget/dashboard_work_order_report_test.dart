import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_header.dart';

import '../support/fake_admin_backend.dart';

/// Export report on the dashboard (2026-12-11): the work order report of a
/// week, a month or a year, opened as a PDF in a new tab.
void main() {
  testWidgets('offers a week, a month and a year, and opens the PDF', (
    tester,
  ) async {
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

    await tester.tap(find.byKey(DashboardReportButton.buttonKey));
    await tester.pumpAndSettle();
    for (final range in [
      DashboardRange.weekly,
      DashboardRange.monthly,
      DashboardRange.yearly,
    ]) {
      expect(find.byKey(DashboardReportButton.rowKey(range)), findsOneWidget);
    }

    // The PDF's fonts load in real time.
    await tester.runAsync(() async {
      await tester.tap(
        find.byKey(DashboardReportButton.rowKey(DashboardRange.monthly)),
      );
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
