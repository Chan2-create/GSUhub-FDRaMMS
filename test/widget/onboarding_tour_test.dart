import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/preferences/data/models/admin_preferences.dart';
import 'package:gsuhub/shells/admin/onboarding_tour.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';
import '../support/fake_admin_preferences.dart';

/// Phase 7 of the 2026-12-02 brief: the first-time tour.
void main() {
  late GoRouter router;

  Future<FakeAdminPreferencesRepository> pump(
    WidgetTester tester, {
    Map<String, dynamic>? preferences,
    String start = RoutePaths.adminDashboard,
  }) async {
    tester.view
      ..physicalSize = const Size(1600, 1200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prefs = FakeAdminPreferencesRepository(
      preferences: preferences,
      tourSeen: false,
    );
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        preferences: prefs,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  Finder card() => find.byKey(OnboardingTourOverlay.cardKey);

  test('five to seven steps, each saying what it points at', () {
    expect(tourSteps.length, inInclusiveRange(5, 7));
    expect(tourSteps.first.title, 'The sidebar');
    expect(tourSteps.last.title, 'Help');
  });

  testWidgets('a new administrator is walked through, Back and Next, '
      'and it is saved as seen', (tester) async {
    final prefs = await pump(tester);
    expect(card(), findsOneWidget);
    expect(find.text('Step 1 of ${tourSteps.length}'), findsOneWidget);
    expect(find.text('The sidebar'), findsOneWidget);
    expect(find.text('Back'), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('The dashboard\'s cards'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('The sidebar'), findsOneWidget);

    for (var i = 1; i < tourSteps.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Help').last, findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    expect(card(), findsNothing);
    expect(prefs.data[AdminPreferences.tourSeenAtKey], isA<String>());
  });

  testWidgets('Skip ends it, and saves it as seen', (tester) async {
    final prefs = await pump(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(card(), findsNothing);
    expect(prefs.data.containsKey(AdminPreferences.tourSeenAtKey), isTrue);
  });

  testWidgets('Escape skips it too', (tester) async {
    final prefs = await pump(tester);
    await simulateKeyDownEvent(LogicalKeyboardKey.escape);
    await simulateKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(card(), findsNothing);
    expect(prefs.data.containsKey(AdminPreferences.tourSeenAtKey), isTrue);
  });

  testWidgets('seen once, on any computer: not offered again', (tester) async {
    await pump(tester, preferences: {'tourSeenAt': '2026-11-30T08:00:00Z'});
    expect(card(), findsNothing);
  });

  testWidgets('Help replays it, from the dashboard', (tester) async {
    await pump(
      tester,
      preferences: {'tourSeenAt': '2026-11-30T08:00:00Z'},
      start: RoutePaths.adminHelp,
    );
    await tester.ensureVisible(find.text('Replay tour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replay tour'));
    await tester.pumpAndSettle();
    expect(card(), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      RoutePaths.adminDashboard,
    );
  });

  testWidgets('the card does not glide under reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);
    final card = tester.widget<AnimatedPositioned>(
      find.ancestor(
        of: find.byKey(OnboardingTourOverlay.cardKey),
        matching: find.byType(AnimatedPositioned),
      ),
    );
    expect(card.duration, Duration.zero);
  });
}
