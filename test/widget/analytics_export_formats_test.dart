import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/date_range_filter.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/core/utils/xlsx_writer.dart';
import 'package:gsuhub/features/analytics/presentation/analytics_export.dart';
import 'package:gsuhub/features/analytics/presentation/analytics_pdf.dart';
import 'package:gsuhub/features/analytics/presentation/personnel_performance.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/feedback/data/models/service_feedback.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/shell/bar_export_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// Analytics export as CSV, Excel and PDF, the personnel performance table,
/// and reports per week (2026-12-01).
void main() {
  final now = DateTime.now();

  DamageReport report(String id, {int daysAgo = 1}) => DamageReport(
    id: id,
    reporterId: 'f',
    reporterName: 'Maria Santos',
    title: '=SUM(A1) $id',
    description: 'x',
    category: DamageCategory.electrical,
    facilityName: 'Engineering Building',
    requestorPriority: PriorityLevel.medium,
    status: ReportStatus.completed,
    workOrderId: 'wo-$id',
    submittedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
    updatedAt: now.toUtc(),
  );

  WorkOrder workOrder(
    String id, {
    required String person,
    int doneDaysAgo = 0,
  }) => WorkOrder(
    id: 'wo-$id',
    reportIds: [id],
    title: 'Fix $id',
    description: 'x',
    category: DamageCategory.electrical,
    priority: PriorityLevel.medium,
    status: WorkOrderStatus.completed,
    assignedPersonnelIds: [person],
    completedAt: now.subtract(Duration(days: doneDaysAgo)).toUtc(),
    createdBy: 'admin-1',
    createdAt: now.subtract(const Duration(days: 3)).toUtc(),
    updatedAt: now.toUtc(),
  );

  test('an .xlsx is a workbook: text stays text, numbers stay numbers', () {
    final bytes = buildXlsx([
      ['Report', 'Days'],
      ['=SUM(A1) & <b>', '2.5'],
    ], sheetName: 'Analytics');
    final zip = ZipDecoder().decodeBytes(bytes);
    final names = zip.files.map((f) => f.name).toSet();
    expect(names, containsAll(['[Content_Types].xml', 'xl/workbook.xml']));
    final sheet = utf8.decode(
      zip.findFile('xl/worksheets/sheet1.xml')!.content as List<int>,
    );
    expect(sheet, contains('t="inlineStr"'));
    expect(sheet, contains('=SUM(A1) &amp; &lt;b&gt;'));
    expect(sheet, contains('<c r="B2"><v>2.5</v></c>'));
  });

  test('a PDF of the export is made', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await buildAnalyticsPdf([
      ['GSUhub Analytics Export'],
      ['Period', 'Last 30 Days'],
      [],
      ['Total reports', '2'],
      [],
      ['Report ID', 'Title'],
      ['#DR-1', 'Lights'],
    ]);
    expect(utf8.decode(bytes.sublist(0, 4)), '%PDF');
  });

  testWidgets('Export Data offers CSV, Excel and PDF, each a file of the '
      'period', (tester) async {
    tester.view
      ..physicalSize = const Size(1600, 1200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final downloads = FakeFileDownloadService();
    final router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminAnalytics,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        downloads: downloads,
        reports: Result.success([report('r-1')]),
        workOrders: Result.success([workOrder('r-1', person: 'p-1')]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Each format a row of its own in the popover (2026-12-04).
    for (final format in [
      ExportFormat.xlsx,
      ExportFormat.pdf,
      ExportFormat.csv,
    ]) {
      await tester.tap(find.text('Export data'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(BarExportMenu.rowKey(format)));
      await tester.pumpAndSettle();
    }

    expect(downloads.savedBytes.map((f) => f.fileName.split('.').last), [
      'xlsx',
      'pdf',
    ]);
    expect(
      downloads.savedBytes.first.mimeType,
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    expect(downloads.saved.single.fileName, endsWith('.csv'));
    // The period in the name, as before.
    expect(downloads.saved.single.fileName, contains('last-30-days'));
  });

  test('personnel performance: open now, done in the period, how long, and '
      'how it was rated', () {
    final rows = personnelPerformance(
      people: [
        fakePersonnel(id: 'p-1', fullName: 'Ana Reyes'),
        fakePersonnel(id: 'p-2', fullName: 'Ben Cruz'),
      ],
      reports: [report('r-1', daysAgo: 4), report('r-2', daysAgo: 2)],
      workOrders: [
        workOrder('r-1', person: 'p-1', doneDaysAgo: 2),
        workOrder('r-2', person: 'p-1'),
        WorkOrder(
          id: 'wo-open',
          reportIds: const ['r-3'],
          title: 'Open',
          description: 'x',
          category: DamageCategory.electrical,
          priority: PriorityLevel.medium,
          status: WorkOrderStatus.inProgress,
          assignedPersonnelIds: const ['p-2'],
          createdBy: 'admin-1',
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
        ),
      ],
      feedback: [
        ServiceFeedback(
          id: 'f-1',
          workOrderId: 'wo-r-1',
          reportId: 'r-1',
          submittedBy: 'f',
          responseTimeRating: 4,
          serviceQualityRating: 5,
          overallSatisfactionRating: 3,
          submittedAt: now.toUtc(),
        ),
      ],
      range: DateRangeFilter.last30,
      now: now,
    );

    final ana = rows.first;
    expect(ana.person.fullName, 'Ana Reyes');
    expect(ana.completed, 2);
    expect(ana.open, 0);
    // (4 − 2) and (2 − 0) days from filing to sign-off.
    expect(ana.averageDays, closeTo(2, 0.01));
    expect(ana.averageRating, closeTo(4, 0.01));
    expect(ana.ratings, 1);
    expect(rows.last.open, 1);
    expect(rows.last.averageRating, isNull);
  });

  testWidgets('Analytics shows the performance table and reports per week', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1600, 3200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminAnalytics,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success([report('r-1')]),
        workOrders: Result.success([workOrder('r-1', person: 'p-1')]),
        personnel: Result.success([
          fakePersonnel(id: 'p-1', fullName: 'Ana Reyes'),
        ]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Utility personnel performance'), findsOneWidget);
    expect(find.text('Ana Reyes'), findsWidgets);
    expect(find.text('Not rated'), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly report volume'), findsOneWidget);
  });
}
