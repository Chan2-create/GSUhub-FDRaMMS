import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// The one spacing scale (2026-12-01; extended 2026-12-05): gaps and
/// padding come from these steps rather than one-off numbers. Four-pixel
/// steps; docs/design_system.md says which is for what.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xlSm = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 48;

  /// Inside a card.
  static const EdgeInsets card = EdgeInsets.all(20);

  /// Inside a compact card: a stat tile, a list row.
  static const EdgeInsets cardCompact = EdgeInsets.all(16);

  /// Between cards on a page.
  static const double gap = 16;
}

/// The one radius scale (2026-12-01; extended 2026-12-05).
abstract final class AppRadius {
  /// Badges, status chips, small tags.
  static const double sm = 4;

  /// Buttons, inputs, menus, table rows.
  static const double md = 8;

  /// Cards and panels.
  static const double lg = 12;

  /// Dialogs, bottom sheets, large panels.
  static const double xl = 16;

  /// Pills: filter chips, count badges, the search field.
  static const double full = 999;

  static const BorderRadius small = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius medium = BorderRadius.all(Radius.circular(md));
  static const BorderRadius large = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xLarge = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pill = BorderRadius.all(Radius.circular(full));
}

/// The elevation scale (2026-12-05): four steps, soft and indigo-tinted in
/// the light theme; in the dark, surfaces are told apart by tone, so the
/// shadows only deepen.
abstract final class AppShadows {
  static bool get _dark => AppColors.brightness == Brightness.dark;

  /// A card resting on the page.
  static List<BoxShadow> get resting => _dark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0A110E33),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
          BoxShadow(
            color: Color(0x0F110E33),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ];

  /// A card being pointed at, a dragged card.
  static List<BoxShadow> get raised => _dark
      ? const [
          BoxShadow(
            color: Color(0x80000000),
            offset: Offset(0, 6),
            blurRadius: 16,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x14110E33),
            offset: Offset(0, 6),
            blurRadius: 16,
          ),
        ];

  /// Menus and popovers.
  static List<BoxShadow> get floating => _dark
      ? const [
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(0, 10),
            blurRadius: 28,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x1F110E33),
            offset: Offset(0, 10),
            blurRadius: 28,
          ),
        ];

  /// Dialogs and sheets.
  static List<BoxShadow> get modal => _dark
      ? const [
          BoxShadow(
            color: Color(0xB3000000),
            offset: Offset(0, 20),
            blurRadius: 48,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x2E110E33),
            offset: Offset(0, 20),
            blurRadius: 48,
          ),
        ];

  /// Former names (2026-12-01), now steps of the scale.
  static List<BoxShadow> get card => raised;
  static List<BoxShadow> get subtle => resting;
}
