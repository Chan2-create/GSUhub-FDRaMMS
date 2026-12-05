import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../widgets/reduced_motion_transitions.dart';
import 'app_type_scale.dart';
import 'brand_colors.dart';

/// The app's theme (2026-12-05; docs/design_system.md): the design system
/// set once on Material's components, so a button, a field, a chip, a
/// card, a dialog or a menu takes the new look without being styled where
/// it is used.
///
/// The colour tokens must already answer for [brightness]
/// ([AppColors.brightness]), as they do once the app has set it.
ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.indigo700,
        brightness: brightness,
      ).copyWith(
        primary: AppColors.primaryFill,
        onPrimary: AppColors.onPrimary,
        primaryContainer: AppColors.primaryTintStrong,
        onPrimaryContainer: AppColors.primary,
        secondary: AppColors.accentGold,
        onSecondary: AppColors.indigo950,
        secondaryContainer: AppColors.accentGoldSoft,
        onSecondaryContainer: AppColors.accentGoldInk,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        surfaceContainerLowest: AppColors.surface,
        surfaceContainerLow: AppColors.surfaceTint,
        surfaceContainer: AppColors.surfaceMuted,
        surfaceContainerHigh: AppColors.surfaceSunken,
        surfaceContainerHighest: AppColors.surfaceControl,
        outline: AppColors.borderStrong,
        outlineVariant: AppColors.border,
        error: AppColors.danger,
        onError: AppColors.onPrimary,
        errorContainer: AppColors.dangerFill,
        onErrorContainer: AppColors.danger,
        shadow: AppColors.indigo950,
        scrim: const Color(0x99110E33),
      );

  final textTheme = AppType.textTheme();
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: AppRadius.medium,
        borderSide: BorderSide(color: color, width: width),
      );

  // Keyboard focus, visible on every control (2026-12-01): a 2px ring.
  BorderSide? focusSide(Set<WidgetState> states, BorderSide? normal) =>
      states.contains(WidgetState.focused)
      ? BorderSide(color: AppColors.primary, width: 2)
      : normal;

  const buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
    RoundedRectangleBorder(borderRadius: AppRadius.medium),
  );
  const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
    EdgeInsets.symmetric(horizontal: 18, vertical: 10),
  );
  const buttonSize = WidgetStatePropertyAll<Size>(Size(64, 40));
  final buttonText = WidgetStatePropertyAll<TextStyle?>(AppType.label);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.pageBackground,
    canvasColor: AppColors.surface,
    fontFamily: AppType.ui,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    iconTheme: IconThemeData(color: AppColors.textSecondary, size: 22),
    dividerColor: AppColors.border,
    focusColor: AppColors.primary.withValues(alpha: 0.16),
    hoverColor: AppColors.primary.withValues(alpha: 0.05),
    splashFactory: InkSparkle.splashFactory,
    // Each platform's own page transition, and none under reduced motion,
    // which the framework does not do by itself (§39).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ReducedMotionTransitions(
          PredictiveBackPageTransitionsBuilder(),
        ),
        TargetPlatform.iOS: ReducedMotionTransitions(
          CupertinoPageTransitionsBuilder(),
        ),
        TargetPlatform.macOS: ReducedMotionTransitions(
          CupertinoPageTransitionsBuilder(),
        ),
        TargetPlatform.windows: ReducedMotionTransitions(
          ZoomPageTransitionsBuilder(),
        ),
        TargetPlatform.linux: ReducedMotionTransitions(
          ZoomPageTransitionsBuilder(),
        ),
        TargetPlatform.fuchsia: ReducedMotionTransitions(
          ZoomPageTransitionsBuilder(),
        ),
      },
    ),

    // --- buttons: filled for the page's main action, tonal and outlined
    // for the rest, text for the least ---
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: buttonPadding,
        minimumSize: buttonSize,
        textStyle: buttonText,
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStateProperty.resolveWith((s) => focusSide(s, null)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: buttonPadding,
        minimumSize: buttonSize,
        textStyle: buttonText,
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(AppColors.primaryTintStrong),
        foregroundColor: WidgetStatePropertyAll(AppColors.primary),
        side: WidgetStateProperty.resolveWith((s) => focusSide(s, null)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: buttonPadding,
        minimumSize: buttonSize,
        textStyle: buttonText,
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? AppColors.textFaint
              : AppColors.textPrimary,
        ),
        backgroundColor: WidgetStatePropertyAll(AppColors.surface),
        side: WidgetStateProperty.resolveWith(
          (s) => focusSide(s, BorderSide(color: AppColors.borderStrong)),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        textStyle: buttonText,
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? AppColors.textFaint
              : AppColors.primary,
        ),
        side: WidgetStateProperty.resolveWith((s) => focusSide(s, null)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        side: WidgetStateProperty.resolveWith((s) => focusSide(s, null)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        textStyle: buttonText,
        side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryTintStrong
              : AppColors.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.textSecondary,
        ),
      ),
    ),

    // --- fields ---
    // One border that changes with the field's state, rather than a border
    // per state: a state border in the theme would override a field that
    // turns its border off (border: InputBorder.none) or draws its own box.
    // Not filled by default, for the same reason; a field asks for
    // filled: true and gets the surface colour.
    inputDecorationTheme: InputDecorationTheme(
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: WidgetStateInputBorder.resolveWith((states) {
        final error = states.contains(WidgetState.error);
        if (states.contains(WidgetState.disabled)) {
          return outline(AppColors.border);
        }
        if (states.contains(WidgetState.focused)) {
          return outline(error ? AppColors.danger : AppColors.primary, 2);
        }
        return outline(error ? AppColors.danger : AppColors.inputOutline);
      }),
      labelStyle: AppType.body,
      floatingLabelStyle: AppType.bodySmall.copyWith(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: AppType.body.copyWith(color: AppColors.textFaint),
      helperStyle: AppType.bodySmall,
      errorStyle: AppType.bodySmall.copyWith(color: AppColors.danger),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.primary,
      selectionColor: AppColors.primary.withValues(alpha: 0.24),
      selectionHandleColor: AppColors.primary,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primaryFill : null,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primaryFill : null,
      ),
    ),

    // --- chips, badges ---
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryTintStrong,
      checkmarkColor: AppColors.primary,
      side: BorderSide(color: AppColors.border),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.medium),
      labelStyle: AppType.label.copyWith(
        fontSize: 13,
        color: AppColors.textSecondary,
      ),
      secondaryLabelStyle: AppType.label.copyWith(
        fontSize: 13,
        color: AppColors.primary,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: AppColors.danger,
      textColor: AppColors.onPrimary,
    ),

    // --- surfaces ---
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: AppColors.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: dark ? 4 : 8,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.xLarge),
      titleTextStyle: AppType.title,
      contentTextStyle: AppType.body,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.borderStrong,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x33110E33),
      textStyle: AppType.body.copyWith(color: AppColors.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(color: AppColors.border),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(AppColors.surfaceRaised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: const WidgetStatePropertyAll(Color(0x33110E33)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: AppRadius.large,
            side: BorderSide(color: AppColors.border),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(
          AppType.body.copyWith(color: AppColors.textPrimary),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
      ),
    ),
    // Disabled controls appear throughout the admin UI, so their tooltips
    // show at once (2.A).
    tooltipTheme: TooltipThemeData(
      waitDuration: Duration.zero,
      textStyle: AppType.bodySmall.copyWith(
        color: dark ? AppColors.neutral900 : AppColors.neutral0,
      ),
      decoration: BoxDecoration(
        color: dark ? AppColors.neutral100 : AppColors.neutral800,
        borderRadius: AppRadius.medium,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? AppColors.neutral100 : AppColors.neutral900,
      contentTextStyle: AppType.body.copyWith(
        color: dark ? AppColors.neutral900 : AppColors.neutral0,
      ),
      actionTextColor: dark ? AppColors.indigo700 : AppColors.gold400,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.medium),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.border,
      space: 1,
      thickness: 1,
    ),
    // No tile colour here, not even for selected tiles: Flutter then treats
    // every ListTile as painting a background, and asserts wherever one sits
    // on a coloured card. A screen that highlights a selection sets it.
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.textMuted,
      titleTextStyle: AppType.subtitle,
      subtitleTextStyle: AppType.bodySmall,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.medium),
      selectedColor: AppColors.primary,
    ),
    dataTableTheme: DataTableThemeData(
      headingTextStyle: AppType.caps,
      dataTextStyle: AppType.body,
      headingRowColor: WidgetStatePropertyAll(AppColors.surfaceMuted),
      dividerThickness: 1,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.primaryFill,
      linearTrackColor: AppColors.trackBackground,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primaryTintStrong,
      labelTextStyle: WidgetStatePropertyAll(
        AppType.label.copyWith(fontSize: 12),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.textMuted,
      indicatorColor: AppColors.accentGold,
      labelStyle: AppType.label,
      unselectedLabelStyle: AppType.label,
      dividerColor: AppColors.border,
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(AppRadius.full),
      thumbColor: WidgetStatePropertyAll(AppColors.borderStrong),
    ),
  );
}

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
