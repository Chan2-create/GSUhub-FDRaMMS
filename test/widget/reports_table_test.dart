import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/core/widgets/priority_chip.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import 'package:gsuhub/features/damage_reports/presentation/desktop/reports_desktop_table.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';
import 'package:gsuhub/features/facilities/presentation/facility_directory.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/geo_tag_map.dart';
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
    PriorityLevel priority = PriorityLevel.medium,
    PriorityLevel? officialPriority,
    String? facilityId,
    String? workOrderId,
    GeoCoordinates? coordinates,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: reporter,
    title: 'Report $id',
    description: description,
    category: DamageCategory.electrical,
    facilityId: facilityId,
    facilityName: location,
    requestorPriority: priority,
    officialPriority: officialPriority,
    status: status,
    workOrderId: workOrderId,
    coordinates: coordinates,
    submittedAt: DateTime.utc(2026, 11, day),
    updatedAt: DateTime.utc(2026, 11, day),
  );

  Future<void> pump(
    WidgetTester tester,
    List<DamageReport> reports, {
    List<WorkOrder> workOrders = const [],
    double width = 1800,
    double height = 2600,
  }) async {
    tester.view
      ..physicalSize = Size(width, height)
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
        extraOverrides: [
          mapTileLayerProvider.overrideWithValue(const SizedBox.expand()),
        ],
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

  Future<TestGesture> hover(WidgetTester tester, Finder finder) async {
    final position = tester.getCenter(finder);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: position);
    await mouse.moveTo(position);
    await tester.pumpAndSettle();
    return mouse;
  }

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

    expect(find.text('Assigned to'), findsOneWidget);
    expect(find.text('Ana Reyes'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('priority is text-led and status tint is subtle', (tester) async {
    await pump(tester, [
      report(
        'critical',
        status: ReportStatus.approved,
        priority: PriorityLevel.critical,
        officialPriority: PriorityLevel.critical,
      ),
      report(
        'high',
        priority: PriorityLevel.high,
        officialPriority: PriorityLevel.high,
      ),
    ]);

    expect(find.byType(PriorityChip), findsNothing);
    expect(find.text('Critical'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.byTooltip('Critical priority, confirmed'), findsOneWidget);
    expect(find.byTooltip('High priority, confirmed'), findsOneWidget);

    expect(find.text('Approved'), findsOneWidget);
  });

  testWidgets('compact screens use report cards with sorting and selection', (
    tester,
  ) async {
    await pump(tester, [
      report('r-1', status: ReportStatus.closed),
      report('r-2', reporter: 'John Cruz'),
    ], width: 390);

    expect(find.byKey(const ValueKey('report-card-r-1')), findsOneWidget);
    expect(find.byTooltip('Sort reports'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('report-card-r-1')),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.text('John Cruz'));
    await tester.pumpAndSettle();
    expect(where().path, RoutePaths.adminReportDetailFor('r-2'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desktop map controls and markers are accessible and fullscreen',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, [
        report(
          'map-1',
          coordinates: const GeoCoordinates(latitude: 6.93, longitude: 126.25),
        ),
      ]);

      expect(find.text('Campus map'), findsOneWidget);
      // The legend is the map's key, inside the map (2026-12-08): each
      // priority's pins and the buildings, with a checkbox each.
      expect(find.text('Map key'), findsOneWidget);
      for (final name in ['Critical', 'High', 'Medium', 'Low', 'Building']) {
        expect(find.text(name), findsWidgets, reason: name);
      }
      expect(find.byType(Checkbox), findsWidgets);
      expect(find.byTooltip('Zoom in'), findsOneWidget);
      expect(find.byTooltip('Zoom out'), findsOneWidget);
      // The wheel scrolls the page, not the map in it (2026-12-19); the
      // fullscreen map, with no page behind it, zooms by the wheel.
      bool wheelZooms() => InteractiveFlag.hasScrollWheelZoom(
        tester
            .widget<FlutterMap>(find.byType(FlutterMap).last)
            .options
            .interactionOptions
            .flags,
      );
      expect(wheelZooms(), isFalse);
      expect(
        find.byTooltip('Show every report and building marker'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Interactive campus map')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Open fullscreen map'));
      await tester.pumpAndSettle();
      expect(find.text('Close map'), findsOneWidget);
      expect(wheelZooms(), isTrue);

      await tester.tap(find.text('Close map'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Open fullscreen map'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets('desktop sections reveal when scrolled into view', (
    tester,
  ) async {
    await pump(tester, [
      report(
        'scroll-map',
        coordinates: const GeoCoordinates(latitude: 6.93, longitude: 126.25),
      ),
    ], height: 500);

    final mapTitle = find.text('Campus map');
    final reveal = find.ancestor(
      of: mapTitle,
      matching: find.byType(AnimatedOpacity),
    );
    expect(tester.widget<AnimatedOpacity>(reveal).opacity, 0);

    await tester.ensureVisible(mapTitle);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedOpacity>(reveal).opacity, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('geo-tagged map fits desktop widths and keeps the compact map', (
    tester,
  ) async {
    final mapReport = report(
      'responsive-map',
      coordinates: const GeoCoordinates(latitude: 6.93, longitude: 126.25),
    );

    for (final width in [1024.0, 1280.0, 1920.0, 390.0]) {
      await pump(tester, [mapReport], width: width);

      expect(tester.takeException(), isNull, reason: 'width $width');
      if (width < 720) {
        expect(find.byTooltip('Open fullscreen map'), findsNothing);
        expect(find.byTooltip('Show every pin'), findsOneWidget);
      } else {
        expect(find.byTooltip('Open fullscreen map'), findsOneWidget);
        expect(
          find.byTooltip('Show every report and building marker'),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets('a laptop shows the whole row and its ⋮ without scrolling '
      'sideways (2026-12-16)', (tester) async {
    // Screens 1280, 1366, 1440 and 1536 wide, which the console lays out
    // at ten ninths (ShellMetrics.consoleScale).
    for (final screen in [1280, 1366, 1440, 1536]) {
      final width = screen / ShellMetrics.consoleScale;
      await pump(tester, [
        report('r-1', status: ReportStatus.inProgress),
      ], width: width);
      expect(tester.takeException(), isNull, reason: 'width $width');

      final card = tester.getRect(find.byType(ReportsDesktopTableCard));
      final actions = tester.getRect(
        find.byType(ReportsDesktopRowMenu, skipOffstage: false),
      );
      expect(
        actions.right,
        lessThanOrEqualTo(card.right),
        reason: 'width $width',
      );
      for (final scroll in tester.widgetList<Scrollable>(
        find.descendant(
          of: find.byType(ReportsDesktopTableCard),
          matching: find.byType(Scrollable),
        ),
      )) {
        if (scroll.axisDirection != AxisDirection.right) continue;
        expect(
          scroll.controller!.position.maxScrollExtent,
          moreOrLessEquals(0, epsilon: 0.01),
          reason: 'width $width',
        );
      }
    }
  });

  testWidgets('a narrowed column has a short heading, a full one its whole '
      'heading (2026-12-16)', (tester) async {
    await pump(tester, [
      report('r-1'),
    ], width: 1366 / ShellMetrics.consoleScale);
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Date submitted'), findsNothing);
    expect(find.text('Actions'), findsNothing);

    await pump(tester, [
      report('r-1'),
    ], width: 1920 / ShellMetrics.consoleScale);
    expect(find.text('Date submitted'), findsOneWidget);
    expect(find.text('Actions'), findsOneWidget);
  });

  testWidgets('desktop reveal respects reduced motion', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SingleChildScrollView(
              child: ReportsDesktopReveal(child: Text('Reduced motion')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('finished reports toggle adds completed pins to the map', (
    tester,
  ) async {
    await pump(tester, [
      report(
        'done-1',
        status: ReportStatus.completed,
        coordinates: const GeoCoordinates(latitude: 6.93, longitude: 126.25),
      ),
    ]);

    expect(
      find.text('No open reports have a geo-tag to show.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Finished reports'));
    await tester.pumpAndSettle();

    expect(find.text('Report done-1'), findsNWidgets(2));
    expect(find.byTooltip('Show open reports only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop map uses theme-aware surfaces in dark mode', (
    tester,
  ) async {
    final previousBrightness = AppColors.brightness;
    AppColors.brightness = Brightness.dark;
    addTearDown(() => AppColors.brightness = previousBrightness);

    await pump(tester, [
      report(
        'dark-map',
        coordinates: const GeoCoordinates(latitude: 6.93, longitude: 126.25),
      ),
    ]);

    expect(find.text('Campus map'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == AppColors.surface,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a header sorts, again the other way, with an arrow, and the '
      'address keeps it', (tester) async {
    await pump(tester, [
      report('r-a', day: 13),
      report('r-b', day: 11),
      report('r-c', day: 12),
    ]);

    await tester.tap(find.text('Submitted'));
    await tester.pumpAndSettle();
    expect(shownIds(tester), [
      DisplayId.report('r-b'),
      DisplayId.report('r-c'),
      DisplayId.report('r-a'),
    ]);
    expect(where().queryParameters['sort'], 'submitted');

    await tester.tap(find.text('Submitted'));
    await tester.pumpAndSettle();
    expect(shownIds(tester).first, DisplayId.report('r-a'));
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
              'Search reports, issues, locations or reporters',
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
    expect(find.text('1-10 of 12'), findsOneWidget);

    await tester.tap(find.text('10').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('25').last);
    await tester.pumpAndSettle();

    expect(find.text('1-12 of 12'), findsOneWidget);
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
    final mouse = await hover(tester, find.text('Maria Santos'));
    final menu = find.byTooltip('Actions for ${DisplayId.report('r-1')}');
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await mouse.removePointer();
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
