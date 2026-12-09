import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_layout.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_providers.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/facilities/presentation/facility_directory.dart';
import 'package:gsuhub/features/preferences/data/models/admin_preferences.dart';
import 'package:gsuhub/shells/admin/dashboard/attention_queue.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_admin_preferences.dart';

/// Phase 5 of the 2026-12-02 brief: arranging the dashboard, and open
/// reports by building.
void main() {
  DamageReport report(
    String id, {
    ReportStatus status = ReportStatus.submitted,
    String? room,
  }) => DamageReport(
    id: id,
    reporterId: 'f',
    reporterName: 'Maria Santos',
    title: 'Report $id',
    description: 'x',
    category: DamageCategory.electrical,
    facilityId: room,
    facilityName: room,
    requestorPriority: PriorityLevel.high,
    status: status,
    submittedAt: clock.now().toUtc(),
    updatedAt: clock.now().toUtc(),
  );

  group('DashboardLayout', () {
    test('a saved order keeps its own, then adds widgets it did not know', () {
      final layout = DashboardLayout.from(
        const AdminPreferences({
          'dashboardLayout': {
            'order': ['priority', 'summary', 'retired-widget'],
            'hidden': ['activity'],
          },
        }),
      );
      expect(layout.order.take(2), [
        DashboardWidget.priority,
        DashboardWidget.summary,
      ]);
      expect(layout.order, hasLength(DashboardWidget.values.length));
      expect(layout.hidden, {DashboardWidget.activity});
      expect(layout.visible, isNot(contains(DashboardWidget.activity)));
    });

    test('moves stop at the ends; the standard layout saves as nothing', () {
      final standard = DashboardLayout.standard;
      expect(standard.toPreference(), isNull);
      expect(standard.move(DashboardWidget.summary, -1).order, standard.order);
      final moved = standard.move(DashboardWidget.categories, -1);
      expect(
        moved.order.indexOf(DashboardWidget.categories),
        standard.order.indexOf(DashboardWidget.categories) - 1,
      );
      expect(moved.toPreference(), isNotNull);
      expect(moved.move(DashboardWidget.categories, 1).isStandard, isTrue);
      final hidden = standard.toggle(DashboardWidget.overdue);
      expect(hidden.toPreference()!['hidden'], ['overdue']);
      expect(hidden.toggle(DashboardWidget.overdue).isStandard, isTrue);
    });
  });

  test('buildings are ranked by open reports; unplaced ones last', () {
    final loads = buildingLoadsOf(
      [
        report('a', room: 'r1'),
        report('b', room: 'r1'),
        report('c', room: 'r2'),
        report('d', room: 'r2', status: ReportStatus.closed),
        report('e'),
      ],
      buildingOf: (room) => switch (room) {
        'r1' => 'b-sci',
        'r2' => 'b-eng',
        _ => null,
      },
      nameOf: (id) => {'b-sci': 'Science', 'b-eng': 'Engineering'}[id],
    );
    expect(
      [for (final l in loads) (l.name, l.open)],
      [('Science', 2), ('Engineering', 1), ('No building on record', 1)],
    );
  });

  late GoRouter router;

  Future<FakeAdminPreferencesRepository> pump(
    WidgetTester tester, {
    FakeAdminPreferencesRepository? preferences,
  }) async {
    tester.view
      ..physicalSize = const Size(1600, 3200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prefs = preferences ?? FakeAdminPreferencesRepository();
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminDashboard,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success([
          report('a', room: 'r1'),
          report('b', room: 'r1'),
          report('c', room: 'r2'),
        ]),
        preferences: prefs,
        extraOverrides: [
          roomBuildingsProvider.overrideWithValue({
            'r1': 'b-sci',
            'r2': 'b-eng',
          }),
          buildingsProvider.overrideWith(
            (ref) => Stream.value(
              Result.success([
                Building(
                  id: 'b-sci',
                  name: 'Science Building',
                  createdAt: DateTime(2026),
                  updatedAt: DateTime(2026),
                ),
                Building(
                  id: 'b-eng',
                  name: 'Engineering Building',
                  createdAt: DateTime(2026),
                  updatedAt: DateTime(2026),
                ),
              ]),
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('open reports by building, each opening its reports', (
    tester,
  ) async {
    await pump(tester);
    // A tab of Insights since 2026-12-04.
    final tab = find.byKey(const ValueKey('insights-tab-buildings'));
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('insights-buildings')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Science Building')).dy,
      lessThan(tester.getTopLeft(find.text('Engineering Building')).dy),
    );
    expect(find.text('2 open'), findsOneWidget);

    await tester.tap(find.text('Science Building'));
    await tester.pumpAndSettle();
    final uri = router.routerDelegate.currentConfiguration.uri;
    expect(uri.path, RoutePaths.adminReports);
    expect(uri.queryParameters['building'], 'b-sci');
    // The dashboard's period goes with it.
    expect(uri.queryParameters['from'], isNotNull);
  });

  testWidgets('Edit dashboard hides, moves and resets, saved per account', (
    tester,
  ) async {
    final prefs = await pump(tester);
    // Overdue reports is the Needs attention queue since 2026-12-04.
    expect(find.text('Needs attention'), findsOneWidget);

    await tester.tap(find.text('Edit dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    // Hide Overdue reports.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('dashboard-edit-overdue')),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    expect((prefs.data[AdminPreferences.dashboardLayoutKey] as Map)['hidden'], [
      'overdue',
    ]);
    // Only its line in the panel is left, under the page's name for it
    // (2026-12-04).
    expect(find.byType(AttentionQueue), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dashboard-edit-overdue')),
        matching: find.text('Needs attention'),
      ),
      findsOneWidget,
    );

    // Move the Category tab up, past Status: within Insights, the only
    // order that shows (2026-12-04).
    await tester.tap(find.byTooltip('Move Category up'));
    await tester.pumpAndSettle();
    final order =
        (prefs.data[AdminPreferences.dashboardLayoutKey] as Map)['order']
            as List;
    expect(
      order.indexOf('categories'),
      lessThan(order.indexOf('statusBreakdown')),
    );
    expect(
      find.byKey(const ValueKey('insights-categories')),
      findsOneWidget,
      reason: 'the first tab is shown',
    );

    await tester.tap(find.text('Reset to default'));
    await tester.pumpAndSettle();
    expect(
      prefs.data.containsKey(AdminPreferences.dashboardLayoutKey),
      isFalse,
    );

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Edit dashboard'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
  });

  testWidgets('Edit dashboard orders only inside Team and Insights, past '
      'the next entry of the same area', (tester) async {
    final prefs = await pump(tester);
    await tester.tap(find.text('Edit dashboard'));
    await tester.pumpAndSettle();

    // One entry to an area: nothing to order. (Recently filed shares its
    // area with the Report log since 2026-12-10.)
    for (final name in ['Key numbers', 'Needs attention']) {
      expect(find.byTooltip('Move $name up'), findsNothing, reason: name);
    }
    // The ends of an area cannot move past them.
    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button('Move Utility personnel up').onPressed, isNull);
    expect(button('Move Priority down').onPressed, isNull);

    // Recent activity before the personnel: one press, though other
    // areas' entries lie between them in the saved order.
    await tester.tap(find.byTooltip('Move Recent activity up'));
    await tester.pumpAndSettle();
    final order =
        (prefs.data[AdminPreferences.dashboardLayoutKey] as Map)['order']
            as List;
    expect(order.indexOf('activity'), lessThan(order.indexOf('workload')));
    expect(button('Move Recent activity up').onPressed, isNull);
  });

  testWidgets('an arrangement saved on another computer is used here', (
    tester,
  ) async {
    await pump(
      tester,
      preferences: FakeAdminPreferencesRepository(
        preferences: {
          'dashboardLayout': {
            'order': [for (final w in DashboardWidget.values) w.name],
            'hidden': ['recentReports', 'buildings'],
          },
        },
      ),
    );
    // Hidden parts are absent from Insights' tabs (2026-12-04).
    expect(find.byKey(const ValueKey('insights-tab-buildings')), findsNothing);
    expect(find.text('Recently filed'), findsNothing);
    expect(find.byKey(const ValueKey('insights-tab-priority')), findsOneWidget);
  });
}
