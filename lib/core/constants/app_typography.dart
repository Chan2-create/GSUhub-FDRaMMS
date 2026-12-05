import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The type scale (2026-12-05; docs/design_system.md): ten named styles for
/// every piece of text in the three apps, in the bundled fonts.
///
///   Poppins       display, headline, title: the page's and a card's names
///   Public Sans   subtitle, body, label, caps: everything read
///   Roboto Mono   mono: report and work-order numbers, codes
///
/// Each answers in the current palette ([AppColors.brightness]). A screen
/// that needs another colour copies a style with one (`AppType.body
/// .copyWith(color: AppColors.textMuted)`), never another size: a size not
/// here is a style the scale is missing, to be added here.
abstract final class AppType {
  static const String display_ = 'Poppins';
  static const String ui = 'Public Sans';
  static const String mono_ = 'Roboto Mono';

  /// The largest number or name on a page: a stat card's value, the
  /// sign-in page's heading. Poppins 30.
  static TextStyle get display => TextStyle(
    fontFamily: display_,
    fontSize: 30,
    height: 38 / 30,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
  );

  /// A page's title. Poppins 24.
  static TextStyle get headline => TextStyle(
    fontFamily: display_,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: AppColors.textPrimary,
  );

  /// A card's or a section's title, a dialog's. Poppins 17.
  static TextStyle get title => TextStyle(
    fontFamily: display_,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// A list item's name, a field's value that matters. Public Sans 15.
  static TextStyle get subtitle => TextStyle(
    fontFamily: ui,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Reading text on the phones. Public Sans 15.
  static TextStyle get bodyLarge => TextStyle(
    fontFamily: ui,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  /// Reading text, table cells. Public Sans 14.
  static TextStyle get body => TextStyle(
    fontFamily: ui,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  /// Captions, helper text, timestamps. Public Sans 13, muted.
  static TextStyle get bodySmall => TextStyle(
    fontFamily: ui,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
  );

  /// Buttons, tabs, menu items, chips. Public Sans 14, semibold.
  static TextStyle get label => TextStyle(
    fontFamily: ui,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Small capitals: table headers, a section's kicker, status chips.
  /// Public Sans 12, tracked out; written in capitals by the caller.
  static TextStyle get caps => TextStyle(
    fontFamily: ui,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: AppColors.textMuted,
  );

  /// Report and work-order numbers, codes. Roboto Mono 13.
  static TextStyle get mono => TextStyle(
    fontFamily: mono_,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  /// [style] without its colour: for text that takes its colour from where
  /// it sits, such as a button's label or a chip's word.
  static TextStyle uncoloured(TextStyle style) => TextStyle(
    fontFamily: style.fontFamily,
    fontFamilyFallback: style.fontFamilyFallback,
    fontSize: style.fontSize,
    height: style.height,
    fontWeight: style.fontWeight,
    letterSpacing: style.letterSpacing,
  );

  /// Material's text theme from the scale, so a widget that reads the
  /// theme's text gets these.
  static TextTheme textTheme() => TextTheme(
    displayLarge: display.copyWith(fontSize: 40, height: 48 / 40),
    displayMedium: display.copyWith(fontSize: 34, height: 42 / 34),
    displaySmall: display,
    headlineLarge: headline.copyWith(fontSize: 28, height: 36 / 28),
    headlineMedium: headline,
    headlineSmall: title.copyWith(fontSize: 20, height: 28 / 20),
    titleLarge: title,
    titleMedium: subtitle,
    titleSmall: label,
    bodyLarge: bodyLarge,
    bodyMedium: body.copyWith(color: AppColors.textPrimary),
    bodySmall: bodySmall,
    labelLarge: label,
    labelMedium: label.copyWith(fontSize: 13, height: 18 / 13),
    labelSmall: caps.copyWith(letterSpacing: 0.3),
  );
}
