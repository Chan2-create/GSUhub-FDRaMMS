import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/theme/theme_choice.dart';
import 'package:gsuhub/core/theme/web_look.dart';
import 'package:gsuhub/core/widgets/priority_chip.dart';
import 'package:gsuhub/core/widgets/status_chip.dart';

import '../support/fake_admin_backend.dart';

class _BlockedStorage implements BrowserStorage {
  @override
  String? read(String key) => throw StateError('blocked');

  @override
  void write(String key, String value) => throw StateError('full');
}

/// Phase 3 of the 2026-12-02 brief: dark mode for the console.
void main() {
  double luminance(Color c) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  double contrast(Color a, Color b) {
    final (la, lb) = (luminance(a), luminance(b));
    final (hi, lo) = la > lb ? (la, lb) : (lb, la);
    return (hi + 0.05) / (lo + 0.05);
  }

  tearDown(() => AppColors.brightness = Brightness.light);

  for (final brightness in Brightness.values) {
    group('the ${brightness.name} palette', () {
      setUp(() => AppColors.brightness = brightness);

      // White words on Material's light box, on every page that set only
      // the words (Chris, 2026-12-16).
      test('a tooltip reads, and nothing shows through it', () {
        WebLook.debugOverride = true;
        addTearDown(() => WebLook.debugOverride = null);
        final tooltip = GsuhubApp.theme(brightness).tooltipTheme;
        final box = (tooltip.decoration! as BoxDecoration).color!;
        expect(box.a, 1);
        expect(
          contrast(tooltip.textStyle!.color!, box),
          greaterThanOrEqualTo(7),
        );
        // It stands apart from the page it lies on.
        expect(
          contrast(box, AppColors.pageBackground),
          greaterThanOrEqualTo(3),
        );
      });

      test('every status reads at AA, ink on its fill', () {
        final looks = <String, StatusLook>{
          for (final status in ReportStatus.values)
            'report ${status.name}': StatusLook.of(status),
          for (final status in WorkOrderStatus.values)
            'work order ${status.name}': StatusLook.ofWorkOrder(status),
        };
        for (final MapEntry(key: name, value: look) in looks.entries) {
          expect(
            contrast(look.ink, look.fill),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
      });

      test('the lifecycle\'s statuses stay apart', () {
        const lifecycle = [
          ReportStatus.submitted,
          ReportStatus.underReview,
          ReportStatus.approved,
          ReportStatus.assigned,
          ReportStatus.inProgress,
          ReportStatus.forReview,
          ReportStatus.completed,
          ReportStatus.closed,
          ReportStatus.rejected,
        ];
        final fills = {for (final s in lifecycle) StatusLook.of(s).fill};
        final inks = {for (final s in lifecycle) StatusLook.of(s).ink};
        expect(fills, hasLength(lifecycle.length));
        expect(inks, hasLength(lifecycle.length));
      });

      test('every priority reads at AA, and each is its own colour', () {
        final palettes = [
          for (final level in PriorityLevel.values)
            PriorityChip.paletteFor(level),
        ];
        for (final (i, (background, foreground)) in palettes.indexed) {
          expect(
            contrast(foreground, background),
            greaterThanOrEqualTo(4.5),
            reason: PriorityLevel.values[i].name,
          );
        }
        expect({for (final (b, _) in palettes) b}, hasLength(palettes.length));
      });

      test('text and links read at AA on every surface', () {
        final inks = {
          'textPrimary': AppColors.textPrimary,
          'textSecondary': AppColors.textSecondary,
          'textMuted': AppColors.textMuted,
          'textFaint': AppColors.textFaint,
          'primary': AppColors.primary,
          'error': AppColors.error,
        };
        final papers = {
          'surface': AppColors.surface,
          'surfaceMuted': AppColors.surfaceMuted,
          'pageBackground': AppColors.pageBackground,
        };
        for (final MapEntry(key: ink, value: i) in inks.entries) {
          for (final MapEntry(key: paper, value: p) in papers.entries) {
            expect(
              contrast(i, p),
              greaterThanOrEqualTo(4.5),
              reason: '$ink on $paper',
            );
          }
        }
      });

      test('white reads on a primary-filled button', () {
        expect(
          contrast(Colors.white, AppColors.primaryFill),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('roles and stock labels read at AA', () {
        final pairs = {
          'requestor': (
            AppColors.roleRequestorForeground,
            AppColors.roleRequestorBackground,
          ),
          'maintenance': (
            AppColors.roleMaintenanceForeground,
            AppColors.roleMaintenanceBackground,
          ),
          'admin': (
            AppColors.roleAdminForeground,
            AppColors.roleAdminBackground,
          ),
          'in stock': (
            AppColors.inventoryInStockText,
            AppColors.inventoryInStockFill,
          ),
          'borrowed': (
            AppColors.inventoryBorrowedText,
            AppColors.inventoryBorrowedFill,
          ),
          'repair': (
            AppColors.inventoryRepairText,
            AppColors.inventoryRepairFill,
          ),
        };
        for (final MapEntry(key: name, value: (ink, fill)) in pairs.entries) {
          expect(contrast(ink, fill), greaterThanOrEqualTo(4.5), reason: name);
        }
      });
    });
  }

  test('the brand colours do not change', () {
    const light = (AppColors.sidebarBackground, AppColors.accentGold);
    AppColors.brightness = Brightness.dark;
    expect((AppColors.sidebarBackground, AppColors.accentGold), light);
  });

  group('the choice', () {
    test('resolves System to the computer\'s own', () {
      expect(ThemeChoice.system.resolve(Brightness.dark), Brightness.dark);
      expect(ThemeChoice.light.resolve(Brightness.dark), Brightness.light);
      expect(ThemeChoice.dark.resolve(Brightness.light), Brightness.dark);
    });

    test('is remembered per browser', () {
      final storage = MemoryBrowserStorage();
      final container = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);
      expect(container.read(themeChoiceProvider), ThemeChoice.light);
      container.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
      expect(storage.values[ThemeChoiceController.storageKey], 'dark');

      final again = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(again.dispose);
      expect(again.read(themeChoiceProvider), ThemeChoice.dark);
    });

    test('works without storage: light, and a choice still applies', () {
      final container = ProviderContainer(
        overrides: [
          browserStorageProvider.overrideWithValue(_BlockedStorage()),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(themeChoiceProvider), ThemeChoice.light);
      container.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
      expect(container.read(themeChoiceProvider), ThemeChoice.dark);
    });
  });

  Future<void> pumpApp(WidgetTester tester, {bool signedIn = true}) async {
    tester.view
      ..physicalSize = const Size(1440, 1024)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeAdminScope(
        user: signedIn ? fakeAdminUser : null,
        extraOverrides: [
          browserStorageProvider.overrideWithValue(MemoryBrowserStorage()),
        ],
        child: const GsuhubApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Dark in the account menu turns the console dark at once', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(
      Theme.of(tester.element(find.text('Dashboard').first)).brightness,
      Brightness.light,
    );

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(AppColors.brightness, Brightness.dark);
    expect(
      Theme.of(tester.element(find.text('Dashboard').first)).brightness,
      Brightness.dark,
    );
    // Back to light the same way.
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(AppColors.brightness, Brightness.light);
  });

  testWidgets('the sign-in page stays light, whatever is chosen', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1440, 1024)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeAdminScope(
        user: null,
        extraOverrides: [
          browserStorageProvider.overrideWithValue(
            MemoryBrowserStorage({ThemeChoiceController.storageKey: 'dark'}),
          ),
        ],
        child: const GsuhubApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(AppColors.brightness, Brightness.light);
  });
}
