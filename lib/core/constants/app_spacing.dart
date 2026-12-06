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
  // The larger steps, for the web sign-in and landing pages (2026-12-04).

  /// Between a section's title block and its content.
  static const double xxxl = 48;

  /// Between sections on a phone; inside large panels.
  static const double huge = 64;

  /// Between sections on a desktop.
  static const double section = 96;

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

  /// The web sign-in page's large panels and dialogs (2026-12-04): 20.
  static const BorderRadius extraLarge = BorderRadius.all(Radius.circular(20));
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

  // The web console's and sign-in page's fixed shadows (2026-12-01 and
  // 2026-12-04), drawn the same in either theme.

  /// A raised card with soft ambient elevation.
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 2), blurRadius: 8),
    BoxShadow(color: Color(0x050F172A), offset: Offset(0, 1), blurRadius: 2),
  ];

  /// Elevated shadow when hovering over a stat card.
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

  // The sign-in and landing pages' three elevations, tinted with the brand
  // navy (#081A33) rather than black.

  /// Level 1: resting tiles and the sticky header once scrolled.
  static const List<BoxShadow> rest = [
    BoxShadow(color: Color(0x0F081A33), offset: Offset(0, 1), blurRadius: 2),
  ];

  /// Level 2: a hovered clickable element.
  static const List<BoxShadow> lifted = [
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
