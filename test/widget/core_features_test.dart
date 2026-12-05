import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/classification/data/models/stuck_report_limits.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/widgets/stuck_badge.dart';
import 'package:gsuhub/features/facilities/presentation/maintenance_history.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_config_repository.dart';

/// Stuck reports, the Audit Log and maintenance history (2026-12-01).
void main() {
  late GoRouter router;
  final now = DateTime.now();

  DamageReport report(
    String id, {
    ReportStatus status = ReportStatus.submitted,
    int daysAgo = 0,
    String? facilityId,
    String? workOrderId,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Report $id',
    description: 'x',
    category: DamageCategory.electrical,
    facilityId: facilityId,
    facilityName: 'Engineering Building',
    requestorPriority: PriorityLevel.medium,
    status: status,
    workOrderId: workOrderId,
    submittedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
    updatedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
  );

  Future<FakeConfigRepository> pump(
    WidgetTester tester, {
    required String start,
    List<DamageReport> reports = const [],
    List<AuditLogEntry> activity = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(1800, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final config = FakeConfigRepository();
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        config: config,
        reports: Result.success(reports),
        activity: Result.success(activity),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return config;
  }

  group('stuck reports', () {
    testWidgets('a report pending too long is flagged on its row, counted on '
        'the dashboard, and filtered', (tester) async {
      await pump(
        tester,
        start: RoutePaths.adminDashboard,
        reports: [report('old', daysAgo: 10), report('new')],
      );
      final card = tester
          .widgetList<KpiTile>(find.byType(KpiTile))
          .singleWhere((c) => c.label == 'Stuck reports');
      expect(card.value, 1);
      expect(find.text('Follow up'), findsOneWidget);

      await tester.tap(find.text('Stuck reports'));
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.queryParameters['stuck'],
        '1',
      );
      expect(
        find.descendant(
          of: find.byType(StuckBadge),
          matching: find.text('Stuck'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(StuckBadge),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
      expect(find.text(DisplayId.report('old')), findsOneWidget);
      expect(find.text(DisplayId.report('new')), findsNothing);
    });

    testWidgets('Settings saves the limits', (tester) async {
      final config = await pump(tester, start: RoutePaths.adminSettings);
      await tester.tap(find.text('Stuck reports'));
      await tester.pumpAndSettle();

      final pending = find.widgetWithText(
        TextFormField,
        'Pending for more than',
      );
      await tester.enterText(pending, '0');
      await tester.pump();
      expect(
        find.text('A whole number of working days from 1 to 60.'),
        findsOneWidget,
      );

      await tester.enterText(pending, '5');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(config.savedStuckLimits, [
        const StuckReportLimits(pendingDays: 5),
      ]);
    });
  });

  group('the Audit Log', () {
    AuditLogEntry entry(
      String id,
      String actor,
      AuditAction action,
      String description, {
      String entityType = 'damage_reports',
      String entityId = 'r-1',
    }) => AuditLogEntry(
      id: id,
      actorId: 'id-$actor',
      actorName: actor,
      action: action,
      entityType: entityType,
      entityId: entityId,
      description: description,
      timestamp: now.subtract(Duration(hours: int.parse(id))),
    );

    final activity = [
      entry('1', 'Ramon', AuditAction.statusChanged, 'Approved the report'),
      entry('2', 'Ana', AuditAction.created, 'Filed a report'),
      entry(
        '3',
        'Ramon',
        AuditAction.updated,
        'Archived work order',
        entityType: 'work_orders',
        entityId: 'wo-1',
      ),
    ];

    testWidgets('lists who did what to which record, newest first, and '
        'filters by person and search', (tester) async {
      await pump(tester, start: RoutePaths.adminAudit, activity: activity);

      expect(find.text('Audit Log'), findsWidgets);
      expect(find.text('Approved the report'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Approved the report')).dy,
        lessThan(tester.getTopLeft(find.text('Filed a report')).dy),
      );

      // The console's filter menu since 2026-12-05.
      await tester.tap(find.text('Person: Everyone'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Ana'));
      await tester.pumpAndSettle();
      expect(find.text('Filed a report'), findsOneWidget);
      expect(find.text('Approved the report'), findsNothing);
    });

    testWidgets('a record opens its page; nothing can be changed', (
      tester,
    ) async {
      await pump(tester, start: RoutePaths.adminAudit, activity: activity);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Edit'), findsNothing);

      await tester.tap(find.text('Work order ${DisplayId.workOrder('wo-1')}'));
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        RoutePaths.adminWorkOrderDetailFor('wo-1'),
      );
    });

    testWidgets('the sidebar has it under System', (tester) async {
      await pump(tester, start: RoutePaths.adminDashboard);
      await tester.tap(find.text('Audit Log'));
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        RoutePaths.adminAudit,
      );
    });
  });

  group('maintenance history', () {
    final workOrder = WorkOrder(
      id: 'wo-9',
      reportIds: const ['r-a'],
      title: 'Fix',
      description: 'x',
      category: DamageCategory.electrical,
      priority: PriorityLevel.medium,
      status: WorkOrderStatus.completed,
      assignedPersonnelIds: const ['p-1'],
      completedAt: DateTime.utc(2026, 11, 20),
      createdBy: 'admin-1',
      createdAt: DateTime.utc(2026, 11, 18),
      updatedAt: DateTime.utc(2026, 11, 20),
    );

    test(
      'a room\'s reports, a building\'s through its rooms, newest first',
      () {
        final reports = [
          report('r-a', facilityId: 'room-1', workOrderId: 'wo-9', daysAgo: 9),
          report('r-b', facilityId: 'room-2', daysAgo: 1),
          report('r-c', facilityId: 'room-1', daysAgo: 2),
        ];
        final room = maintenanceHistoryOf(
          scope: HistoryScope.room,
          id: 'room-1',
          reports: reports,
          workOrders: [workOrder],
        );
        expect(room.map((e) => e.report.id), ['r-c', 'r-a']);
        expect(room.last.workOrder?.id, 'wo-9');

        final building = maintenanceHistoryOf(
          scope: HistoryScope.building,
          id: 'b-1',
          reports: reports,
          workOrders: [workOrder],
          roomBuildings: {'room-1': 'b-1', 'room-2': 'b-2'},
        );
        expect(building, hasLength(2));
      },
    );

    testWidgets('the dialog shows the work, who did it and how it ended', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1600, 1200)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        fakeAdminScope(
          reports: Result.success([
            report(
              'r-a',
              status: ReportStatus.closed,
              facilityId: 'room-1',
              workOrderId: 'wo-9',
            ),
          ]),
          workOrders: Result.success([workOrder]),
          personnel: Result.success([
            fakePersonnel(id: 'p-1', fullName: 'Ana Reyes'),
          ]),
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => showMaintenanceHistory(
                    context,
                    scope: HistoryScope.room,
                    id: 'room-1',
                    name: 'Room 101',
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Maintenance history: Room 101'), findsOneWidget);
      expect(find.textContaining('Done by Ana Reyes'), findsOneWidget);
      expect(find.textContaining('Completed Nov 20, 2026'), findsOneWidget);
      expect(find.textContaining(DisplayId.workOrder('wo-9')), findsOneWidget);
    });
  });
}
