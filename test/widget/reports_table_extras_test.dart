import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/core/widgets/photo_thumbnail.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_columns.dart';
import 'package:gsuhub/features/preferences/data/models/admin_preferences.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_admin_preferences.dart';

/// Phase 4 of the 2026-12-02 brief: photos in the Damage Reports table,
/// saved filters, and the columns an administrator chooses.
void main() {
  group('AdminPreferences', () {
    test('reads each preference with a default', () {
      const none = AdminPreferences.empty;
      expect(none.hiddenReportColumns, isEmpty);
      expect(none.dashboardOrder, isNull);
      expect(none.tourSeenAt, isNull);

      const some = AdminPreferences({
        'reportColumns': {
          'hidden': ['reporter', 7],
        },
        'tourSeenAt': '2026-12-02T08:00:00Z',
      });
      expect(some.hiddenReportColumns, {'reporter'});
      expect(some.tourSeenAt, DateTime.utc(2026, 12, 2, 8));
    });

    test('a column preference is null when nothing is hidden', () {
      expect(reportColumnsPreference(const {}), isNull);
      expect(
        reportColumnsPreference({ReportColumn.status, ReportColumn.photo}),
        {
          'hidden': ['photo', 'status'],
        },
      );
    });
  });

  late GoRouter router;

  DamageReport report(String id, {List<String> photos = const []}) =>
      DamageReport(
        id: id,
        reporterId: 'faculty-1',
        reporterName: 'Maria Santos',
        title: 'Report $id',
        description: 'Seeded for test.',
        category: DamageCategory.electrical,
        requestorPriority: PriorityLevel.critical,
        status: ReportStatus.submitted,
        photoUrls: photos,
        submittedAt: DateTime.utc(2026, 11, 2),
        updatedAt: DateTime.utc(2026, 11, 2),
      );

  Future<FakeAdminPreferencesRepository> pump(
    WidgetTester tester, {
    String start = RoutePaths.adminReports,
    FakeAdminPreferencesRepository? preferences,
  }) async {
    tester.view
      ..physicalSize = const Size(1900, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prefs = preferences ?? FakeAdminPreferencesRepository();
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success([
          report('rpt-1', photos: const ['https://example.test/1.jpg']),
          report('rpt-2'),
        ]),
        preferences: prefs,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('each row shows its first photo, or that it has none', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Report'), findsOneWidget);
    expect(find.byType(PhotoThumbnail), findsOneWidget);
    expect(find.byTooltip('No photo attached'), findsOneWidget);

    await tester.tap(find.byType(PhotoThumbnail));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('a column hidden is saved for the administrator, and reset', (
    tester,
  ) async {
    final prefs = await pump(tester);
    expect(find.text('Maria Santos'), findsWidgets);

    await tester.tap(find.text('Columns'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxMenuButton, 'Reporter'));
    await tester.pumpAndSettle();

    expect(prefs.data[AdminPreferences.reportColumnsKey], {
      'hidden': ['reporter'],
    });
    expect(find.text('Maria Santos'), findsNothing);

    await tester.tap(find.text('Reset to default'));
    await tester.pumpAndSettle();
    expect(prefs.data.containsKey(AdminPreferences.reportColumnsKey), isFalse);
    expect(find.text('Maria Santos'), findsNWidgets(2));
  });

  testWidgets('columns hidden on another computer stay hidden here', (
    tester,
  ) async {
    await pump(
      tester,
      preferences: FakeAdminPreferencesRepository(
        preferences: {
          'reportColumns': {
            'hidden': ['photo', 'reporter'],
          },
        },
      ),
    );
    expect(find.byType(PhotoThumbnail), findsNothing);
    expect(find.text('Maria Santos'), findsNothing);
    expect(find.text('Columns (2 hidden)'), findsOneWidget);
    // The report identity and actions always show.
    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Actions'), findsOneWidget);
  });

  testWidgets('the filters are saved under a name and put back in one click', (
    tester,
  ) async {
    final prefs = await pump(
      tester,
      start: RoutePaths.adminReportsWith({
        'category': 'electrical',
        'priority': 'critical',
      }),
    );

    await tester.tap(find.text('Saved filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save current filters…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('saved-filter-name')),
      'Critical electrical',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final saved = prefs.filters.single;
    expect(saved.name, 'Critical electrical');
    expect(saved.query, containsPair('category', 'electrical'));
    expect(saved.query, containsPair('priority', 'critical'));
    expect(
      find.text('Saved "Critical electrical". Find it under Saved filters.'),
      findsOneWidget,
    );

    // Somewhere else, then back with one click.
    router.go(RoutePaths.adminReports);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Critical electrical'));
    await tester.pumpAndSettle();
    final query =
        router.routerDelegate.currentConfiguration.uri.queryParameters;
    expect(query['category'], 'electrical');
    expect(query['priority'], 'critical');

    // And removed.
    await tester.tap(find.text('Saved (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove "Critical electrical"'));
    await tester.pumpAndSettle();
    expect(prefs.filters, isEmpty);
  });
}
