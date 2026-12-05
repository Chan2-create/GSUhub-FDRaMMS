import 'package:material_ui/material_ui.dart';

/// The DOrSU / GSUhub brand palette (2026-12-04), sampled from the two
/// marks rather than chosen by eye:
///
/// * **navy** from the university seal (`#00183C`), the primary colour;
/// * **gold** from the GSUhub logo's gear (`#D99E00`), the one accent;
/// * **indigo** from the logo's wordmark (`#1B0F7A`), for the wordmark's
///   text fallback and the preview's "assigned" status only.
///
/// Every colour the sign-in and landing pages draw comes from here, either
/// directly or through [lightScheme]. Contrast on white is noted where a
/// colour carries text; nothing below 4.5:1 is used for text.
abstract final class BrandColors {
  // Navy: primary actions, links, focus, the photo overlay.
  static const Color navy950 = Color(0xFF081A33);
  static const Color navy900 = Color(0xFF0D2347);

  /// The primary colour. White on it: 13:1.
  static const Color navy800 = Color(0xFF12305F);

  /// Hover on primary.
  static const Color navy700 = Color(0xFF1C4380);

  /// Connector lines and quiet chart bars. Never text.
  static const Color navy200 = Color(0xFFC3D0E6);
  static const Color navy100 = Color(0xFFE3EAF5);
  static const Color navy50 = Color(0xFFF3F6FB);

  // Gold: one accent per view. Never text on white except [gold700].
  static const Color gold900 = Color(0xFF5C4100);

  /// Gold text on white: 5.5:1.
  static const Color gold700 = Color(0xFF8A6100);

  /// The logo's gold. Navy 950 on it: 7.5:1.
  static const Color gold500 = Color(0xFFD99E00);

  /// Gold hover, and gold text on navy or indigo.
  static const Color gold300 = Color(0xFFF0C64D);
  static const Color gold100 = Color(0xFFFBF1D6);

  // Indigo: the logo's own colour, used sparingly.
  static const Color indigo950 = Color(0xFF140B52);
  static const Color indigo900 = Color(0xFF1B0F7A);
  static const Color indigo100 = Color(0xFFE8E6F7);

  // Neutrals, faintly navy so they sit with the brand.
  /// Headings. 17:1 on white.
  static const Color ink900 = Color(0xFF0F1A2E);

  /// Body text. 12:1 on white.
  static const Color ink700 = Color(0xFF2B3648);

  /// Secondary text, the smallest text's floor. 7.4:1 on white.
  static const Color ink600 = Color(0xFF4A5568);

  /// Placeholders and resting icons. 4.6:1 on white.
  static const Color ink500 = Color(0xFF6B7588);

  /// Input borders: 3:1 on white, the non-text minimum. Never text.
  static const Color ink400 = Color(0xFF8A94A6);

  /// Dividers and card borders.
  static const Color line = Color(0xFFDCE1E9);
  static const Color muted = Color(0xFFEEF1F5);
  static const Color page = Color(0xFFF6F7F9);
  static const Color white = Color(0xFFFFFFFF);

  // Status.
  static const Color error = Color(0xFFB42318);
  static const Color errorContainer = Color(0xFFFEE4E2);
  static const Color onErrorContainer = Color(0xFF7A271A);
  static const Color success = Color(0xFF067647);
  static const Color successContainer = Color(0xFFDCFAE6);
  static const Color onSuccessContainer = Color(0xFF054F31);
  static const Color warning = Color(0xFFB54708);

  /// The brand as a Material 3 scheme. Material's tonal surfaces come from
  /// the navy; every role a person sees named above is pinned to the exact
  /// brand value instead of a generated one.
  static final ColorScheme lightScheme =
      ColorScheme.fromSeed(
        seedColor: navy800,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).copyWith(
        primary: navy800,
        onPrimary: white,
        primaryContainer: navy100,
        onPrimaryContainer: navy900,
        secondary: gold500,
        onSecondary: navy950,
        secondaryContainer: gold100,
        onSecondaryContainer: gold900,
        tertiary: indigo900,
        onTertiary: white,
        tertiaryContainer: indigo100,
        onTertiaryContainer: indigo950,
        error: error,
        onError: white,
        errorContainer: errorContainer,
        onErrorContainer: onErrorContainer,
        surface: white,
        onSurface: ink900,
        onSurfaceVariant: ink600,
        surfaceContainerLowest: white,
        surfaceContainerLow: page,
        surfaceContainer: muted,
        surfaceContainerHigh: muted,
        surfaceContainerHighest: line,
        surfaceTint: Colors.transparent,
        outline: ink400,
        outlineVariant: line,
        inverseSurface: ink900,
        onInverseSurface: white,
        inversePrimary: navy100,
        shadow: navy950,
        scrim: navy950,
      );
}
