import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/preferences/data/models/admin_preferences.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_admin_preferences.dart';

/// Phase 8 of the 2026-12-02 brief: the weekly summary's settings.
void main() {
  test('settings read with defaults, and a day it does not know', () {
    expect(WeeklySummarySettings.of(AdminPreferences.empty).enabled, isFalse);
    final odd = WeeklySummarySettings.of(
      const AdminPreferences({
        'weeklySummary': {'enabled': true, 'day': 'Funday'},
      }),
    );
    expect((odd.enabled, odd.day), (true, 'monday'));
  });

  test('the preview reads what the database returns', () {
    final summary = WeeklySummary.fromJson({
      'newReports': 4,
      'completed': 1,
      'overdue': 2,
      'stuck': 3,
      'lowStock': [
        {'name': 'LED Bulbs', 'quantity': 2, 'unit': 'units'},
      ],
      'topBuildings': [
        {'building': 'Science Building', 'open': 4},
      ],
    });
    expect(summary.newReports, 4);
    expect(summary.lowStock, ['LED Bulbs: 2 units left']);
    expect(summary.topBuildings, ['Science Building: 4 open']);
  });

  testWidgets('an administrator turns it on, picks a day, and sees the '
      'preview, told sending is not on yet', (tester) async {
    tester.view
      ..physicalSize = const Size(1600, 2000)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prefs = FakeAdminPreferencesRepository()
      ..preview = const Result.success(
        WeeklySummary(
          newReports: 7,
          completed: 2,
          overdue: 1,
          stuck: 3,
          lowStock: ['LED Bulbs: 2 units left'],
        ),
      );
    final router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminSettings,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        preferences: prefs,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final tab = find.text('Weekly summary').first;
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Emails are not being sent yet'),
      findsOneWidget,
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.text('• LED Bulbs: 2 units left'), findsOneWidget);

    await tester.tap(find.text('Email me a weekly summary'));
    await tester.pumpAndSettle();
    expect(prefs.data[AdminPreferences.weeklySummaryKey], {
      'enabled': true,
      'day': 'monday',
    });
    expect(find.text('Weekly summary on, every Monday.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('weekly-summary-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friday').last);
    await tester.pumpAndSettle();
    expect(
      (prefs.data[AdminPreferences.weeklySummaryKey] as Map)['day'],
      'friday',
    );
  });
}
