import 'package:material_ui/material_ui.dart';

import 'brand_colors.dart';

/// The type scale for the sign-in and landing pages (2026-12-04), one
/// family, Plus Jakarta Sans, bundled with the app.
///
/// Sizes are logical pixels with their line heights (size / line):
///
/// | Slot | Size / line | Weight | Use |
/// |---|---|---|---|
/// | display L, M, S | 56/60, 44/50, 36/44 | 800 | page and hero headlines |
/// | headline L, M, S | 32/40, 28/36, 24/32 | 700 | section titles |
/// | title L, M, S | 20/28, 18/26, 16/24 | 600 | tile and card titles |
/// | body L, M, S | 18/30, 16/26, 14/22 | 400 | reading text; 16 is the default |
/// | label L, M, S | 15/20, 14/20, 13/18 | 600–700 | buttons, field labels, eyebrows |
///
/// 13px is the floor: nothing on these pages is set smaller.
abstract final class AppTypeScale {
  static const String family = 'PlusJakartaSans';

  /// The smallest size any text on the public pages may be.
  static const double minSize = 13;

  static const TextStyle displayLarge = TextStyle(
    fontFamily: family,
    fontSize: 56,
    height: 60 / 56,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.4,
  );
  static const TextStyle displayMedium = TextStyle(
    fontFamily: family,
    fontSize: 44,
    height: 50 / 44,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
  );
  static const TextStyle displaySmall = TextStyle(
    fontFamily: family,
    fontSize: 36,
    height: 44 / 36,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.7,
  );
  static const TextStyle headlineLarge = TextStyle(
    fontFamily: family,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
  );
  static const TextStyle headlineMedium = TextStyle(
    fontFamily: family,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );
  static const TextStyle headlineSmall = TextStyle(
    fontFamily: family,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );
  static const TextStyle titleLarge = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );
  static const TextStyle titleMedium = TextStyle(
    fontFamily: family,
    fontSize: 18,
    height: 26 / 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );
  static const TextStyle titleSmall = TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: family,
    fontSize: 18,
    height: 30 / 18,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 26 / 16,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle bodySmall = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 22 / 14,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle labelLarge = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );
  static const TextStyle labelMedium = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );

  /// Eyebrows and small caps labels: set in capitals by the caller.
  static const TextStyle labelSmall = TextStyle(
    fontFamily: family,
    fontSize: minSize,
    height: 18 / 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
  );

  /// The scale as a [TextTheme], coloured for a light surface.
  static TextTheme get textTheme => TextTheme(
    displayLarge: displayLarge.copyWith(color: BrandColors.ink900),
    displayMedium: displayMedium.copyWith(color: BrandColors.ink900),
    displaySmall: displaySmall.copyWith(color: BrandColors.ink900),
    headlineLarge: headlineLarge.copyWith(color: BrandColors.ink900),
    headlineMedium: headlineMedium.copyWith(color: BrandColors.ink900),
    headlineSmall: headlineSmall.copyWith(color: BrandColors.ink900),
    titleLarge: titleLarge.copyWith(color: BrandColors.ink900),
    titleMedium: titleMedium.copyWith(color: BrandColors.ink900),
    titleSmall: titleSmall.copyWith(color: BrandColors.ink900),
    bodyLarge: bodyLarge.copyWith(color: BrandColors.ink700),
    bodyMedium: bodyMedium.copyWith(color: BrandColors.ink700),
    bodySmall: bodySmall.copyWith(color: BrandColors.ink600),
    labelLarge: labelLarge.copyWith(color: BrandColors.ink900),
    labelMedium: labelMedium.copyWith(color: BrandColors.ink900),
    labelSmall: labelSmall.copyWith(color: BrandColors.ink600),
  );
}
