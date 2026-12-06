import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import 'mobile_tokens.dart';

/// Mobile theme for the Faculty and Utility apps (Objective 7, Phase 1).
/// Builds a ThemeData that matches the admin web's design system but
/// optimized for phones: larger tap targets, full-width cards, and
/// mobile-specific spacing.
///
/// Never edit [app_theme.dart]; this file is mobile-only. Use it by
/// wrapping [RequestorShell] and [PersonnelShell] in a Theme widget.
ThemeData buildMobileTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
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
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: color, width: width),
      );

  BorderSide? focusSide(Set<WidgetState> states, BorderSide? normal) =>
      states.contains(WidgetState.focused)
          ? BorderSide(color: AppColors.primary, width: 2)
          : normal;

  const buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
  );
  const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
    EdgeInsets.symmetric(horizontal: 18, vertical: 12),
  );
  final buttonMinSize = const WidgetStatePropertyAll<Size>(
    Size(MobileTokens.buttonMinWidth, MobileTokens.buttonMinHeight),
  );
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
    iconTheme: IconThemeData(color: AppColors.textSecondary, size: 24),
    dividerColor: AppColors.border,
    focusColor: AppColors.primary.withValues(alpha: 0.16),
    hoverColor: AppColors.primary.withValues(alpha: 0.05),
    splashFactory: InkSparkle.splashFactory,

    // --- buttons: larger tap targets on mobile ---
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: buttonPadding,
        minimumSize: buttonMinSize,
        textStyle: buttonText,
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStateProperty.resolveWith((s) => focusSide(s, null)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        shape: buttonShape,
        padding: buttonPadding,
        minimumSize: buttonMinSize,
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
        minimumSize: buttonMinSize,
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
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primaryFill : null,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primaryFill : null,
      ),
    ),

    // --- cards, chips ---
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: AppColors.border),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryTintStrong,
      checkmarkColor: AppColors.primary,
      side: BorderSide(color: AppColors.border),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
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

    // --- dialogs, sheets ---
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: dark ? 4 : 8,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      titleTextStyle: AppType.title,
      contentTextStyle: AppType.body,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.borderStrong,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),

    // --- navigation ---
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

    // --- misc ---
    dividerTheme: DividerThemeData(
      color: AppColors.border,
      space: 1,
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.textMuted,
      titleTextStyle: AppType.subtitle,
      subtitleTextStyle: AppType.bodySmall,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      selectedColor: AppColors.primary,
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(4),
      thumbColor: WidgetStatePropertyAll(AppColors.borderStrong),
    ),
  );
}
