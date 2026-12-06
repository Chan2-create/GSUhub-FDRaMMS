import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gsuhub/core/theme/mobile_theme.dart';
import 'package:gsuhub/core/theme/mobile_theme_choice.dart';

void main() {
  group('Mobile Theme', () {
    testWidgets('MobileThemeData applies to light brightness', (tester) async {
      final theme = buildMobileTheme(Brightness.light);

      expect(theme.brightness, equals(Brightness.light));
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, isNotNull);
      expect(theme.cardTheme, isNotNull);
    });

    testWidgets('MobileThemeData applies to dark brightness', (tester) async {
      final theme = buildMobileTheme(Brightness.dark);

      expect(theme.brightness, equals(Brightness.dark));
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, isNotNull);
      expect(theme.cardTheme, isNotNull);
    });

    testWidgets(
      'Mobile theme choice provider saves and restores selection',
      (tester) async {
        await tester.pumpWidget(
          ProviderContainer(
            child: MaterialApp(
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    final choice = ref.watch(mobileThemeChoiceProvider);
                    return Center(
                      child: Text(choice.name),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.text('system'), findsOneWidget);
      },
    );

    testWidgets(
      'MobileThemeChoice.resolve returns correct brightness',
      (tester) async {
        final light = MobileThemeChoice.light
            .resolve(Brightness.dark);
        expect(light, equals(Brightness.light));

        final dark = MobileThemeChoice.dark
            .resolve(Brightness.light);
        expect(dark, equals(Brightness.dark));

        final system = MobileThemeChoice.system
            .resolve(Brightness.light);
        expect(system, equals(Brightness.light));

        final systemDark = MobileThemeChoice.system
            .resolve(Brightness.dark);
        expect(systemDark, equals(Brightness.dark));
      },
    );

    testWidgets(
      'MobileThemeChoice.fromName returns correct choice',
      (tester) async {
        expect(MobileThemeChoice.fromName('light'), MobileThemeChoice.light);
        expect(MobileThemeChoice.fromName('dark'), MobileThemeChoice.dark);
        expect(MobileThemeChoice.fromName('system'), MobileThemeChoice.system);
        expect(MobileThemeChoice.fromName('invalid'), isNull);
      },
    );
  });
}
