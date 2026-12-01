import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';
import 'package:gsuhub/features/facilities/presentation/facility_directory.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

import '../support/fake_admin_backend.dart';

/// The Damage Reports table (2026-12-01): Assigned To, sorting, search,
/// the Building filter, page size, bulk archive, the row and its menu.
void main() {
  late GoRouter router;
  late FakeDamageReportRepository repository;

  DamageReport report(
    String id, {
    ReportStatus status = ReportStatus.submitted,
    String reporter = 'Maria Santos',
    String description = 'Seeded for test.',
    String location = 'Engineering Building',
    int day = 1,
    String? facilityId,
    String? workOrderId,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: reporter,
    title: 'Report $id',
    description: description,
    category: DamageCategory.electrical,
    facilityId: facilityId,
    facilityName: location,
    requestorPriority: PriorityLevel.medium,
    status: status,
    workOrderId: workOrderId,
    submittedAt: DateTime.utc(2026, 11, day),
    updatedAt: DateTime.utc(2026, 11, day),
  );

  Future<void> pump(
    WidgetTester tester,
    List<DamageReport> reports, {
    List<WorkOrder> workOrders = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(1800, 2600)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    repository = FakeDamageReportRepository(Result.success(reports));
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminReports,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reportRepository: repository,
        workOrders: Result.success(workOrders),
        personnel: Result.success([
          fakePersonnel(id: 'p-1', fullName: 'Ana Reyes'),
        ]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Uri where() => router.routerDelegate.currentConfiguration.uri;

  List<String> shownIds(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(find.byType(Text)))
      if (text.data?.startsWith('#') ?? false) text.data!,
  ];

  testWidgets('Assigned To names who holds the work, or a dash', (
    tester,
  ) async {
    await pump(
      tester,
      [
        report('r-1', status: ReportStatus.assigned, workOrderId: 'wo-1'),
        report('r-2'),
      ],
      workOrders: [
        WorkOrder(
          id: 'wo-1',
          reportIds: const ['r-1'],
          title: 'Fix',
          description: 'x',
          category: DamageCategory.electrical,
          priority: PriorityLevel.medium,
          status: WorkOrderStatus.pending,
          assignedPersonnelIds: const ['p-1'],
          createdBy: 'admin-1',
          createdAt: DateTime.utc(2026, 11),
          updatedAt: DateTime.utc(2026, 11),
        ),
      ],
    );

    expect(find.text('ASSIGNED TO'), findsOneWidget);
    expect(find.text('Ana Reyes'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('a header sorts, again the other way, with an arrow, and the '
      'address keeps it', (tester) async {
    await pump(tester, [
      report('r-a', day: 13),
      report('r-b', day: 11),
      report('r-c', day: 12),
    ]);

    await tester.tap(find.text('DATE SUBMITTED'));
    await tester.pumpAndSettle();
    expect(shownIds(tester), [
      DisplayId.report('r-b'),
      DisplayId.report('r-c'),
      DisplayId.report('r-a'),
    ]);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    expect(where().queryParameters['sort'], 'submitted');

    await tester.tap(find.text('DATE SUBMITTED'));
    await tester.pumpAndSettle();
    expect(shownIds(tester).first, DisplayId.report('r-a'));
    expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    expect(where().queryParameters['dir'], 'desc');
  });

  testWidgets('search matches the reporter, the description and the location, '
      'as the person types', (tester) async {
    await pump(tester, [
      report('r-1', reporter: 'Jose Rizal'),
      report('r-2', description: 'Water drips from the ceiling'),
      report('r-3', location: 'Gymnasium'),
    ]);
    final box = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText ==
              'Search ID, description, location, reporter',
    );

    await tester.enterText(box, 'rizal');
    await tester.pumpAndSettle();
    expect(shownIds(tester), [DisplayId.report('r-1')]);

    await tester.enterText(box, 'drips');
    await tester.pumpAndSettle();
    expect(shownIds(tester), [DisplayId.report('r-2')]);

    await tester.enterText(box, 'gymnas');
    await tester.pumpAndSettle();
    expect(shownIds(tester), [DisplayId.report('r-3')]);
    // Still what was typed: the address follows without a reload.
    expect(find.text('gymnas'), findsOneWidget);
    expect(where().queryParameters['q'], 'gymnas');
  });

  testWidgets('25 rows a page, said in words', (tester) async {
    await pump(tester, [for (var i = 1; i <= 12; i++) report('r-$i', day: i)]);
    expect(find.text('Showing 1 to 10 of 12 reports'), findsOneWidget);

    await tester.tap(find.text('10').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('25').last);
    await tester.pumpAndSettle();

    expect(find.text('Showing 1 to 12 of 12 reports'), findsOneWidget);
    expect(shownIds(tester), hasLength(12));
    expect(where().queryParameters['size'], '25');
  });

  testWidgets('only finished reports can be ticked, and they archive '
      'together after saying how many', (tester) async {
    await pump(tester, [
      report('r-1', status: ReportStatus.closed),
      report('r-2', status: ReportStatus.rejected),
      report('r-3'),
    ]);

    final boxes = find.byType(Checkbox);
    // Select-all, then one per row.
    expect(boxes, findsNWidgets(4));
    await tester.tap(boxes.first);
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.text('Archive selected'));
    await tester.pumpAndSettle();
    expect(find.text('Archive 2 reports?'), findsOneWidget);
    await tester.tap(find.text('Archive 2'));
    await tester.pumpAndSettle();

    expect(repository.archived, ['r-1', 'r-2']);
    expect(find.text('Archived 2 reports.'), findsOneWidget);
    expect(shownIds(tester), [DisplayId.report('r-3')]);
  });

  testWidgets('a row opens its report; its menu opens the assignment', (
    tester,
  ) async {
    await pump(tester, [report('r-1', status: ReportStatus.approved)]);

    await tester.tap(find.text('Maria Santos'));
    await tester.pumpAndSettle();
    expect(where().path, RoutePaths.adminReportDetailFor('r-1'));

    router.go(RoutePaths.adminReports);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Actions for ${DisplayId.report('r-1')}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign or schedule'));
    await tester.pumpAndSettle();
    expect(where().toString(), RoutePaths.adminReportAssignmentFor('r-1'));
  });

  test('the Building filter matches a room by its building, or by the '
      'building of its name', () async {
    final container = ProviderContainer(
      overrides: [
        facilitiesStreamProvider.overrideWith(
          (ref) => Stream.value(
            Result.success([
              Facility(
                id: 'room-1',
                name: 'Room 101',
                buildingName: 'Engineering Building',
                buildingId: 'b-eng',
                qrCode: 'QR-ROOM-1',
                isActive: true,
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
              Facility(
                id: 'room-2',
                name: 'Lab 2',
                buildingName: 'Science Building',
                qrCode: 'QR-ROOM-2',
                isActive: true,
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            ]),
          ),
        ),
        buildingsProvider.overrideWith(
          (ref) => Stream.value(
            Result.success([
              Building(
                id: 'b-eng',
                name: 'Engineering Building',
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
              Building(
                id: 'b-sci',
                name: 'Science Building',
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            ]),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(facilitiesStreamProvider, (_, _) {})
      ..listen(buildingsProvider, (_, _) {});
    await container.read(facilitiesStreamProvider.future);
    await container.read(buildingsProvider.future);

    final rooms = container.read(roomBuildingsProvider);
    expect(rooms, {'room-1': 'b-eng', 'room-2': 'b-sci'});

    const view = ReportsView(buildingId: 'b-sci');
    String? buildingOf(DamageReport r) => rooms[r.facilityId];
    expect(
      view.matches(report('x', facilityId: 'room-2'), buildingOf: buildingOf),
      isTrue,
    );
    expect(
      view.matches(report('y', facilityId: 'room-1'), buildingOf: buildingOf),
      isFalse,
    );
  });
}
