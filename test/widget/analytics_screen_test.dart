import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/analytics/presentation/analytics_export.dart';
import 'package:gsuhub/features/analytics/presentation/analytics_screen.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/inventory/presentation/desktop/inventory_desk_parts.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_card.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// Analytics (Objective 2.C; Figma `61:5086`).
void main() {
  final now = DateTime.now();

  DamageReport report(
    String id, {
    required int daysAgo,
    DamageCategory category = DamageCategory.electrical,
    String facility = 'Engineering Building',
    ReportStatus status = ReportStatus.completed,
    String? workOrderId,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Damage $id',
    description: 'Seeded for test.',
    requestorPriority: PriorityLevel.medium,
    status: status,
    category: category,
    facilityName: facility,
    workOrderId: workOrderId,
    submittedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
    updatedAt: now.toUtc(),
  );

  WorkOrder completed(String id, String reportId, {required int daysAgo}) =>
      WorkOrder(
        id: id,
        reportIds: [reportId],
        title: 'Repair $id',
        description: 'Seeded for test.',
        category: DamageCategory.electrical,
        priority: PriorityLevel.medium,
        status: WorkOrderStatus.completed,
        assignedPersonnelIds: const ['p1'],
        completedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
        createdBy: 'admin-1',
        createdAt: now.subtract(Duration(days: daysAgo + 1)).toUtc(),
        updatedAt: now.toUtc(),
      );

  Future<void> pump(
    WidgetTester tester, {
    required List<DamageReport> reports,
    List<WorkOrder> workOrders = const [],
    List<AppUser> personnel = const [],
    FakeFileDownloadService? downloads,
    Widget? child,
  }) async {
    tester.view
      ..physicalSize = const Size(1800, 3200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success(reports),
        workOrders: Result.success(workOrders),
        personnel: Result.success(personnel),
        downloads: downloads,
        child: MaterialApp(
          home: Scaffold(body: child ?? const AnalyticsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows figures computed from the data', (tester) async {
    await pump(
      tester,
      reports: [
        report('a', daysAgo: 3, workOrderId: 'w1'),
        report('b', daysAgo: 4, category: DamageCategory.plumbing),
        report('c', daysAgo: 5, facility: 'Main Library'),
        report('old', daysAgo: 120),
      ],
      workOrders: [completed('w1', 'a', daysAgo: 1)],
    );

    final total = find.widgetWithText(KpiTile, 'Total reports');
    expect(total, findsOneWidget);
    // Three in the last 30 days, compared with the month before.
    expect(
      find.descendant(of: total, matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: total, matching: find.textContaining('last month')),
      findsOneWidget,
    );
    // Each chart is present and fed.
    expect(find.text('Monthly report volume'), findsOneWidget);
    expect(find.text('Reports by damage type'), findsOneWidget);
    expect(find.text('Engineering Building'), findsWidgets);
    expect(find.text('Top reported issues this month'), findsOneWidget);
    expect(find.text('View detailed report'), findsOneWidget);
  });

  testWidgets('says so rather than drawing empty charts', (tester) async {
    await pump(tester, reports: const []);

    expect(find.text('No reports in the last 30 days.'), findsNWidgets(2));
    expect(
      find.text('No work orders completed in the last 12 months.'),
      findsOneWidget,
    );
    // The issues table says so in place of its rows.
    expect(
      find.descendant(
        of: find.byType(InventoryTableState),
        matching: find.text('No reports have been submitted this month yet.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('building chart sits level with the resolution trend, no '
      'taller', (tester) async {
    await pump(
      tester,
      reports: [report('r1', daysAgo: 3)],
      workOrders: [completed('w1', 'r1', daysAgo: 1)],
    );

    final buildingCard = find.ancestor(
      of: find.text('Reports by building'),
      matching: find.byType(DashboardCard),
    );
    final resolutionCard = find.ancestor(
      of: find.text('Average resolution time by month'),
      matching: find.byType(DashboardCard),
    );

    // Side by side, from the same top.
    expect(
      tester.getTopLeft(buildingCard).dy,
      tester.getTopLeft(resolutionCard).dy,
    );
    expect(
      tester.getTopLeft(buildingCard).dx,
      lessThan(tester.getTopLeft(resolutionCard).dx),
    );
    expect(
      tester.getSize(buildingCard).height,
      lessThanOrEqualTo(tester.getSize(resolutionCard).height),
    );
  });

  testWidgets('personnel table names each person, strong, over their trade', (
    tester,
  ) async {
    await pump(
      tester,
      reports: const [],
      personnel: [fakePersonnel(id: 'p1', fullName: 'James Landoy')],
    );

    final name = tester.widget<Text>(find.text('James Landoy'));
    expect(name.style!.fontWeight, FontWeight.w600);
    expect(find.text('Not rated'), findsOneWidget);
    expect(
      find.textContaining('Open work now, and work finished in the period'),
      findsOneWidget,
    );
  });

  testWidgets('exports the period as a CSV through the download service', (
    tester,
  ) async {
    final downloads = FakeFileDownloadService();
    await pump(
      tester,
      reports: [report('rep-0001', daysAgo: 2)],
      downloads: downloads,
      child: Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () =>
              ref.read(analyticsExportControllerProvider).export(context),
          child: const Text('Export'),
        ),
      ),
    );

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    final file = downloads.saved.single;
    expect(file.fileName, startsWith('gsuhub-analytics-last-30-days-'));
    expect(file.contents, contains('#REP-0001'));
    expect(find.textContaining('Exported 1 report'), findsOneWidget);
  });
}
