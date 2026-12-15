import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/constants/service_groups.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:gsuhub/features/reports/presentation/report_export_menu.dart';
import 'package:gsuhub/features/reports/presentation/report_format.dart';
import 'package:gsuhub/features/reports/presentation/report_window.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_header.dart';

import '../support/fake_admin_backend.dart';

/// Export Report on the dashboard (2026-12-16; View report, 2026-12-13):
/// the report window opens on the period the dashboard shows, any period
/// can be chosen, and Export report, under the X, gives the report as a
/// PDF in a new tab, or saves it as Excel, Word or CSV.
void main() {
  testWidgets('opens the window on the dashboard\'s period, changes period, '
      'and exports each format, PDF first', (tester) async {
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

    expect(find.text('View report'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(DashboardReportButton.buttonKey),
        matching: find.text('Export Report'),
      ),
      findsOneWidget,
    );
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

    // One way out, the X, and one Export report under it: no Close or
    // Print report at the foot (Chris, 2026-12-16).
    expect(find.text('Print report'), findsNothing);
    expect(
      find.descendant(of: window, matching: find.text('Close')),
      findsNothing,
    );
    final export = find.byKey(ReportExportMenu.buttonKey);
    final x = find.descendant(of: window, matching: find.byTooltip('Close'));
    expect(tester.getRect(export).top, greaterThan(tester.getRect(x).bottom));
    expect(
      tester.getRect(export).right,
      moreOrLessEquals(tester.getRect(x).right, epsilon: 16),
    );

    /// Opens the menu and picks [format]; its file is made in real time.
    Future<void> pick(ReportFormat format, bool Function() made) async {
      await tester.tap(export);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ReportExportMenu.rowKey(format)));
        for (var i = 0; i < 50 && !made(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // What the last message left waiting in real time, while its page is
      // still there.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }

    await tester.tap(export);
    await tester.pumpAndSettle();
    // PDF first, then Excel, Word and CSV.
    final tops = [
      for (final label in ['PDF', 'Excel', 'Word', 'CSV'])
        tester.getTopLeft(find.text(label)).dy,
    ];
    expect(tops, [...tops]..sort());
    // Escape closes the menu and leaves the window open.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Excel'), findsNothing);
    expect(window, findsOneWidget);

    await pick(ReportFormat.pdf, () => downloads.opened.isNotEmpty);

    final opened = downloads.opened.single;
    expect(opened.fileName, startsWith('gsuhub-work-orders-monthly-'));
    expect(opened.mimeType, 'application/pdf');
    expect(String.fromCharCodes(opened.bytes.take(5)), '%PDF-');
    expect(
      find.text('Opened the monthly work order report in a new tab.'),
      findsOneWidget,
    );

    await pick(ReportFormat.excel, () => downloads.savedBytes.length == 1);
    await pick(ReportFormat.word, () => downloads.savedBytes.length == 2);
    await pick(ReportFormat.csv, () => downloads.saved.isNotEmpty);
    expect(
      [for (final file in downloads.savedBytes) file.fileName.split('.').last],
      ['xlsx', 'docx'],
    );
    // Both are zip files.
    for (final file in downloads.savedBytes) {
      expect(String.fromCharCodes(file.bytes.take(2)), 'PK');
      expect(file.fileName, startsWith('gsuhub-work-orders-monthly-'));
    }
    expect(downloads.saved.single.fileName, endsWith('.csv'));
    expect(
      downloads.saved.single.contents,
      startsWith('Monthly Work Order Report'),
    );

    // The X closes the window.
    await tester.tap(x);
    await tester.pumpAndSettle();
    expect(window, findsNothing);
  });

  // The GSU Administrator, 2026-12-14: the report by service.
  testWidgets('a service narrows the report, whatever the period', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1440, 1400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminDashboard,
    );
    addTearDown(router.dispose);
    WorkOrder order(
      String id,
      String title,
      DamageCategory category,
      WorkOrderStatus status,
    ) => WorkOrder(
      id: id,
      reportIds: ['rep-$id'],
      title: title,
      description: 'Seeded for test.',
      category: category,
      priority: PriorityLevel.medium,
      status: status,
      assignedPersonnelIds: const ['p1'],
      createdBy: 'admin-1',
      createdAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      updatedAt: DateTime.now().toUtc(),
    );
    await tester.pumpWidget(
      fakeAdminScope(
        workOrders: Result.success([
          order(
            'w1',
            'Flickering lights',
            DamageCategory.electrical,
            WorkOrderStatus.pending,
          ),
          order(
            'w2',
            'Aircon not cooling',
            DamageCategory.airConditioning,
            WorkOrderStatus.pending,
          ),
          order(
            'w3',
            'Broken door',
            DamageCategory.carpentry,
            WorkOrderStatus.inProgress,
          ),
        ]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DashboardReportButton.buttonKey));
    await tester.pumpAndSettle();

    final window = find.byType(ReportWindow);
    Finder inWindow(String text) =>
        find.descendant(of: window, matching: find.text(text));
    // Every service, then each of GSU's four.
    for (final group in [null, ...ServiceGroup.values]) {
      expect(find.byKey(ReportWindow.groupKey(group)), findsOneWidget);
    }
    await tester.tap(inWindow('Yearly'));
    await tester.pumpAndSettle();
    expect(inWindow('Work orders (3)'), findsOneWidget);
    expect(inWindow('By category'), findsOneWidget);
    expect(inWindow('Carried over from earlier'), findsOneWidget);

    await tester.tap(find.byKey(ReportWindow.groupKey(ServiceGroup.aircon)));
    await tester.pumpAndSettle();
    expect(inWindow('Work orders (1)'), findsOneWidget);
    expect(inWindow('Aircon not cooling'), findsOneWidget);
    expect(inWindow('Flickering lights'), findsNothing);
    expect(inWindow('By category'), findsNothing);

    await tester.tap(find.byKey(ReportWindow.groupKey(ServiceGroup.plumbing)));
    await tester.pumpAndSettle();
    expect(inWindow('Work orders (0)'), findsOneWidget);

    // Kept while the period changes.
    await tester.tap(find.byKey(ReportWindow.groupKey(ServiceGroup.general)));
    await tester.pumpAndSettle();
    await tester.tap(inWindow('Monthly'));
    await tester.pumpAndSettle();
    expect(inWindow('Broken door'), findsOneWidget);
    expect(inWindow('Aircon not cooling'), findsNothing);
  });
}
