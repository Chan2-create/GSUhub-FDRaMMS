import 'package:flutter/widgets.dart';

/// The console's one spacing scale (2026-12-01): gaps and padding come
/// from these steps rather than one-off numbers.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  // The larger steps of the same 8px system, for the sign-in and landing
  // pages (2026-12-04).

  /// Between a section's title block and its content.
  static const double xxxl = 48;

  /// Between sections on a phone; inside large panels.
  static const double huge = 64;

  /// Between sections on a desktop.
  static const double section = 96;
}

/// The console's one radius scale (2026-12-01).
abstract final class AppRadius {
  /// Chips, badges, small fields.
  static const double sm = 4;

  /// Buttons, inputs, menus.
  static const double md = 8;

  /// Cards and panels.
  static const double lg = 12;

  static const BorderRadius small = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius medium = BorderRadius.all(Radius.circular(md));
  static const BorderRadius large = BorderRadius.all(Radius.circular(lg));

  /// Large panels: the dashboard preview's frame, the closing banner
  /// (2026-12-04). With [lg] the only two radii the public pages use.
  static const double xl = 20;

  static const BorderRadius extraLarge = BorderRadius.all(Radius.circular(xl));
}

/// The console's elevation shadows (2026-12-01).
abstract final class AppShadows {
  /// A raised card with soft modern ambient elevation.
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 2), blurRadius: 8),
    BoxShadow(color: Color(0x050F172A), offset: Offset(0, 1), blurRadius: 2),
  ];

  /// Elevated shadow when hovering over a [StatCard].
  static const List<BoxShadow> cardHover = [
    BoxShadow(color: Color(0x140F172A), offset: Offset(0, 6), blurRadius: 16),
    BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 2), blurRadius: 4),
  ];

  /// A card lying lightly on the page: section panels, KPI and inventory cards.
  static const List<BoxShadow> subtle = [
    BoxShadow(color: Color(0x080F172A), offset: Offset(0, 1), blurRadius: 3),
  ];

  /// Soft hover elevation for section panels and interactive tiles.
  static const List<BoxShadow> subtleHover = [
    BoxShadow(color: Color(0x0F0F172A), offset: Offset(0, 4), blurRadius: 12),
  ];

  // The sign-in and landing pages' three elevations (2026-12-04), tinted
  // with the brand navy (#081A33) rather than black.

  /// Level 1: resting tiles and the sticky header once scrolled.
  static const List<BoxShadow> rest = [
    BoxShadow(color: Color(0x0F081A33), offset: Offset(0, 1), blurRadius: 2),
  ];

  /// Level 2: a hovered clickable element.
  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x14081A33), offset: Offset(0, 4), blurRadius: 12),
    BoxShadow(color: Color(0x0F081A33), offset: Offset(0, 1), blurRadius: 3),
  ];

  /// Level 3: dialogs and the dashboard preview's frame.
  static const List<BoxShadow> overlay = [
    BoxShadow(
      color: Color(0x2E081A33),
      offset: Offset(0, 24),
      blurRadius: 48,
      spreadRadius: -12,
    ),
    BoxShadow(color: Color(0x14081A33), offset: Offset(0, 8), blurRadius: 16),
  ];
}
