import 'package:material_ui/material_ui.dart';

import '../constants/app_spacing.dart';
import 'app_type_scale.dart';
import 'brand_colors.dart';

/// Themes built from the brand tokens (2026-12-04).
abstract final class AppTheme {
  /// The sign-in and landing pages: the full type scale, the brand scheme,
  /// and controls styled once here. Light only: the sign-in page is drawn
  /// light whatever the console's theme.
  static ThemeData public() {
    final colors = BrandColors.lightScheme;
    final text = AppTypeScale.textTheme;
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: AppTypeScale.family,
      textTheme: text,
      scaffoldBackgroundColor: BrandColors.white,
      focusColor: BrandColors.navy800.withValues(alpha: 0.12),
      hoverColor: BrandColors.navy800.withValues(alpha: 0.04),
      dividerTheme: const DividerThemeData(
        color: BrandColors.line,
        space: 1,
        thickness: 1,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        textStyle: AppTypeScale.labelSmall.copyWith(
          color: BrandColors.white,
          letterSpacing: 0,
          fontWeight: FontWeight.w500,
        ),
        decoration: const BoxDecoration(
          color: BrandColors.ink900,
          borderRadius: AppRadius.medium,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (states.contains(WidgetState.disabled)
                    ? BrandColors.ink400
                    : BrandColors.navy800)
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(BrandColors.white),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide.none
              : BorderSide(
                  color: states.contains(WidgetState.hovered)
                      ? BrandColors.navy800
                      : BrandColors.ink500,
                  width: 1.5,
                ),
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: BrandColors.navy800,
        selectionColor: BrandColors.navy800.withValues(alpha: 0.18),
        selectionHandleColor: BrandColors.navy800,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: BrandColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.extraLarge),
        titleTextStyle: text.headlineSmall,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.ink900,
        contentTextStyle: text.bodySmall?.copyWith(color: BrandColors.white),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
      ),
      inputDecorationTheme: inputDecorationTheme,
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(BrandColors.navy800),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.large),
          ),
          side: _focusRing(BrandColors.navy800),
        ),
      ),
    );
  }

  /// Text fields: 52 tall, a 3:1 border at rest, the navy at 2px when
  /// focused, the error red when invalid.
  static InputDecorationTheme get inputDecorationTheme => InputDecorationTheme(
    filled: true,
    fillColor: BrandColors.white,
    hoverColor: BrandColors.navy50,
    isDense: true,
    constraints: const BoxConstraints(minHeight: fieldHeight),
    // 13 + 24 (16px text at 1.5) + 13, and the outline's own 2px: 52.
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md + 1,
    ),
    hintStyle: AppTypeScale.bodyMedium.copyWith(color: BrandColors.ink500),
    errorStyle: AppTypeScale.bodySmall.copyWith(
      color: BrandColors.error,
      fontWeight: FontWeight.w500,
    ),
    errorMaxLines: 2,
    prefixIconColor: WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.error)
          ? BrandColors.error
          : states.contains(WidgetState.focused)
          ? BrandColors.navy800
          : BrandColors.ink500,
    ),
    suffixIconColor: BrandColors.ink500,
    border: _border(BrandColors.ink400),
    enabledBorder: _border(BrandColors.ink400),
    disabledBorder: _border(BrandColors.line),
    focusedBorder: _border(BrandColors.navy800, width: 2),
    errorBorder: _border(BrandColors.error),
    focusedErrorBorder: _border(BrandColors.error, width: 2),
  );

  /// Every text field's height on the public pages.
  static const double fieldHeight = 52;

  static OutlineInputBorder _border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: AppRadius.large,
        borderSide: BorderSide(color: color, width: width),
      );

  /// A 2px [color] ring while focused by keyboard, nothing otherwise.
  static WidgetStateProperty<BorderSide?> _focusRing(Color color) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: color, width: 2)
            : null,
      );
}
