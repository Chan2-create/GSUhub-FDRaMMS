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
}

/// The console's two shadows (2026-12-01).
abstract final class AppShadows {
  /// A raised card, as the dashboard's tiles draw it (Figma `196:571`).
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x40000000), offset: Offset(0, 4), blurRadius: 4),
  ];

  /// A card lying flat on the page: the KPI and inventory cards.
  static const List<BoxShadow> subtle = [
    BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 1),
  ];
}
