import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/routing/route_paths.dart';

import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart';

/// The phone apps follow the phone's light or dark setting (redesign,
/// 2026-12-05); their sign-in stays light, as the console's does.
void main() {
  tearDown(() => AppColors.brightness = Brightness.light);

  void phoneSetTo(WidgetTester tester, Brightness brightness) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  Color pageOf(WidgetTester tester) =>
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor ??
      Theme.of(tester.element(find.byType(Scaffold).first))
          .scaffoldBackgroundColor;

  testWidgets('the faculty app goes dark with the phone', (tester) async {
    phoneSetTo(tester, Brightness.dark);
    await RequestorHarness().pump(tester);

    expect(AppColors.brightness, Brightness.dark);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('the Utility app goes dark with the phone', (tester) async {
    phoneSetTo(tester, Brightness.dark);
    final app = PersonnelHarness();
    await app.seedJob();
    await app.pump(tester);

    expect(AppColors.brightness, Brightness.dark);
  });

  testWidgets('and stays light while the phone is light', (tester) async {
    phoneSetTo(tester, Brightness.light);
    await RequestorHarness().pump(tester);

    expect(AppColors.brightness, Brightness.light);
  });

  testWidgets('the sign-in stays light on a dark phone', (tester) async {
    phoneSetTo(tester, Brightness.dark);
    await RequestorHarness(signedIn: null)
        .pump(tester, start: RoutePaths.staffLogin);

    expect(AppColors.brightness, Brightness.light);
    expect(pageOf(tester).computeLuminance(), greaterThan(0.5));
  });

  testWidgets('a test (or a build) can still hold the phone apps light', (
    tester,
  ) async {
    phoneSetTo(tester, Brightness.dark);
    await RequestorHarness().pump(
      tester,
      overrides: [phoneAppsFollowSystemThemeProvider.overrideWithValue(false)],
    );

    expect(AppColors.brightness, Brightness.light);
  });
}
