import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme/web_look.dart';

/// GSUhub colour tokens, lifted from the Figma design
/// (`sKEnh4SncUyOQFT9JJgy3W`, nodes `194:504` login and `196:534` admin
/// dashboard).
///
/// The Figma file defines only one published variable (`icon-color`), so
/// every other value below was read from raw hex in the design. Names are
/// **semantic** — what the colour is for, not what it looks like or where
/// it happened to appear first — so that a future palette change is a
/// one-file edit rather than a hunt for `#241597` across the codebase.
/// Where the web console's redesign and the phone apps' design system
/// disagree, a token gives each its own ([WebLook]; 2026-12-05).
abstract final class AppColors {
  /// Which palette the themed colours answer with (2026-12-02): set by
  /// the app from the console's Light / Dark / System choice before
  /// anything is drawn. The phone apps stay light.
  static Brightness brightness = Brightness.light;

  static bool get _dark => brightness == Brightness.dark;

  // ================================================================
  // The redesign's system (2026-12-05; docs/design_system.md). The raw
  // scales are for building tokens, not for screens: a screen uses a
  // token below that says what the colour is for.

  // --- brand: DOrSU indigo, and gold as an accent only ---

  static const Color indigo50 = Color(0xFFF4F3FE);
  static const Color indigo100 = Color(0xFFE7E5FB);
  static const Color indigo200 = Color(0xFFCFCBF5);
  static const Color indigo300 = Color(0xFFA8A2EA);
  static const Color indigo400 = Color(0xFF7A72DB);
  static const Color indigo500 = Color(0xFF5249C7);
  static const Color indigo600 = Color(0xFF3B33A6);
  static const Color indigo700 = Color(0xFF2D2683);
  static const Color indigo800 = Color(0xFF211C5E);
  static const Color indigo900 = Color(0xFF1A1650);
  static const Color indigo950 = Color(0xFF110E33);

  static const Color gold50 = Color(0xFFFEF9EC);
  static const Color gold100 = Color(0xFFFCF1D3);
  static const Color gold400 = Color(0xFFE2B53B);
  static const Color gold500 = Color(0xFFC8960C);
  static const Color gold700 = Color(0xFF8A6508);

  // --- neutrals: a cool grey with a trace of the indigo ---

  static const Color neutral0 = Color(0xFFFFFFFF);
  static const Color neutral50 = Color(0xFFF6F6FB);
  static const Color neutral100 = Color(0xFFEEEEF5);
  static const Color neutral200 = Color(0xFFE2E2EC);
  static const Color neutral300 = Color(0xFFCBCBD9);
  static const Color neutral400 = Color(0xFF9D9DB2);
  static const Color neutral500 = Color(0xFF707088);
  static const Color neutral600 = Color(0xFF565670);
  static const Color neutral700 = Color(0xFF3F3F57);
  static const Color neutral800 = Color(0xFF2A2A40);
  static const Color neutral900 = Color(0xFF17172B);

  // --- surfaces in layers ---

  /// Menus, dialogs and popovers: above [surface].
  static Color get surfaceRaised =>
      _dark ? const Color(0xFF1E1D3D) : const Color(0xFFFFFFFF);

  /// A selected row, the active tab's ground, a tinted panel.
  static Color get primaryTint => _dark ? const Color(0xFF201E45) : indigo50;

  /// A stronger tint: an icon's tile, a selected chip.
  static Color get primaryTintStrong =>
      _dark ? const Color(0xFF2A2760) : indigo100;

  /// Text and icons on [primaryFill].
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// Gold as text on a light ground (gold itself is too light to read).
  static Color get accentGoldInk => _dark ? gold400 : gold700;

  /// A soft gold ground for a highlight.
  static Color get accentGoldSoft => _dark ? const Color(0xFF3A2E0D) : gold100;

  // --- semantic: what a message means ---

  static Color get success =>
      _dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get successFill =>
      _dark ? const Color(0xFF143524) : const Color(0xFFDCFCE7);
  static Color get warning =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
  static Color get warningFill =>
      _dark ? const Color(0xFF3D2E10) : const Color(0xFFFEF3C7);
  static Color get danger =>
      _dark ? const Color(0xFFFF8A80) : const Color(0xFFB91C1C);
  static Color get dangerFill =>
      _dark ? const Color(0xFF45191C) : const Color(0xFFFEE2E2);
  static Color get info =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
  static Color get infoFill =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);

  // --- the console's sidebar (was local to admin_sidebar.dart) ---

  static Color get sidebarSurface =>
      _dark ? const Color(0xFF15123F) : indigo800;
  static Color get sidebarSurfaceDeep =>
      _dark ? const Color(0xFF100E33) : const Color(0xFF1B174F);

  /// The open page's row: dark enough for its gold label at 4.5:1.
  static Color get sidebarSelected =>
      _dark ? const Color(0xFF2A2468) : const Color(0xFF312A73);
  static Color get sidebarSelectedHover =>
      _dark ? const Color(0xFF352E7C) : const Color(0xFF43398B);
  static Color get sidebarHover =>
      _dark ? const Color(0xFF221D58) : const Color(0xFF2C275F);
  static Color get sidebarBrandIcon =>
      _dark ? const Color(0xFF332B80) : const Color(0xFF40358F);
  static const Color sidebarInk = Color(0xFFF8F7FF);
  static const Color sidebarMuted = Color(0xFFC4C0DE);
  static const Color sidebarDivider = Color(0x29FFFFFF);
  static const Color sidebarHoverRing = Color(0x558E84D0);
  static const Color sidebarSplash = Color(0x22C8960C);

  // --- damage categories (were in category_chip.dart) ---

  static Color get categoryElectricalFill =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFEFF6FF);
  static Color get categoryElectricalInk =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
  static Color get categoryPlumbingFill =>
      _dark ? const Color(0xFF3B2412) : const Color(0xFFFFF7ED);
  static Color get categoryPlumbingInk =>
      _dark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412);
  static Color get categoryStructuralFill =>
      _dark ? const Color(0xFF2E2152) : const Color(0xFFF5F3FF);
  static Color get categoryStructuralInk =>
      _dark ? const Color(0xFFC4B5FD) : const Color(0xFF5B21B6);
  static Color get categoryCarpentryFill =>
      _dark ? const Color(0xFF3D2E10) : const Color(0xFFFFFBEB);
  static Color get categoryCarpentryInk =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
  static Color get categoryCoolingFill =>
      _dark ? const Color(0xFF123A37) : const Color(0xFFF0FDFA);
  static Color get categoryCoolingInk =>
      _dark ? const Color(0xFF5EEAD4) : const Color(0xFF115E59);
  static Color get categoryCleaningFill =>
      _dark ? const Color(0xFF143524) : const Color(0xFFF0FDF4);
  static Color get categoryCleaningInk =>
      _dark ? const Color(0xFF86EFAC) : const Color(0xFF166534);
  static Color get categoryGeneralFill =>
      _dark ? const Color(0xFF273041) : const Color(0xFFF1F5F9);
  static Color get categoryGeneralInk =>
      _dark ? const Color(0xFFCBD5E1) : const Color(0xFF1E293B);

  // --- brand ---

  /// Sidebar and login background. The DOrSU deep indigo (2026-12-05: the
  /// groupmates' sidebar colour, 3a67920, made the brand's).
  static const Color sidebarBackground = kIsWeb
      ? Color(0xFF241597)
      : Color(0xFF211C5E);

  /// Gold used for the sidebar's active item and the accent bar beneath
  /// the top app bar.
  static const Color accentGold = Color(0xFFC8960C);

  /// Primary action colour — outlined buttons, links, chart series.
  static Color get primary => WebLook.on
      ? (_dark ? const Color(0xFF9DB4FF) : const Color(0xFF00236F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF2D2683));

  /// [primary] where it fills a button or a badge under white text
  /// (2026-12-02): the same navy in the light theme; in the dark, a blue
  /// white still reads on, where [primary] is light enough to read as
  /// text.
  /// A navy panel under white text, as the faculty app's report form
  /// draws its sections (2026-12-05): deep navy in both themes, where
  /// [primary] turns light in the dark one.
  static Color get brandPanel =>
      _dark ? const Color(0xFF211C5E) : const Color(0xFF2D2683);

  static Color get primaryFill => WebLook.on
      ? (_dark ? const Color(0xFF3451C6) : const Color(0xFF00236F))
      : (_dark ? const Color(0xFF4A42C0) : const Color(0xFF2D2683));

  /// A card's outline (2026-12-02): a soft black in the light theme, which
  /// would vanish in the dark.
  static Color get cardOutline => WebLook.on
      ? (_dark ? const Color(0xFF2C3548) : const Color(0xFFE2E8F0))
      : (_dark ? const Color(0xFF2D2B4D) : const Color(0xFFE2E2EC));

  /// Call-to-action fill (the "Report New Damage" button).
  static const Color ctaAmber = Color(0xFFFDCC14);

  /// Foreground for text sitting on [ctaAmber].
  static const Color ctaAmberForeground = Color(0xFF6E5700);

  /// Foreground for text sitting on [accentGold] (the active nav item).
  static const Color onAccentGold = Color(0xB8000000);

  // --- surfaces ---

  static Color get surface => WebLook.on
      ? (_dark ? const Color(0xFF161C2A) : const Color(0xFFFFFFFF))
      : (_dark ? const Color(0xFF161530) : const Color(0xFFFFFFFF));
  static Color get pageBackground => WebLook.on
      ? (_dark ? const Color(0xFF0F1420) : const Color(0xFFF8FAFC))
      : (_dark ? const Color(0xFF0D0C1C) : const Color(0xFFF6F6FB));

  /// Table header fill.
  static Color get surfaceMuted => WebLook.on
      ? (_dark ? const Color(0xFF1B2232) : const Color(0xFFF8FAFC))
      : (_dark ? const Color(0xFF1C1B38) : const Color(0xFFF7F7FB));

  /// Card and panel borders.
  static Color get border => WebLook.on
      ? (_dark ? const Color(0xFF2C3548) : const Color(0xFFE2E8F0))
      : (_dark ? const Color(0xFF2D2B4D) : const Color(0xFFE2E2EC));

  /// Hairline rules inside tables.
  static Color get borderSubtle => WebLook.on
      ? (_dark ? const Color(0xFF222A3B) : const Color(0xFFF1F5F9))
      : (_dark ? const Color(0xFF232142) : const Color(0xFFEEEEF5));

  /// The faint shadow under the top bar's white card (Figma 196:743),
  /// the only edge it shows against the white header.
  static Color get topBarShadow => WebLook.on
      ? (_dark ? const Color(0x66000000) : const Color(0x1F0F172A))
      : (_dark ? const Color(0x66000000) : const Color(0x14110E33));

  /// Track behind a progress bar.
  static Color get trackBackground => WebLook.on
      ? (_dark ? const Color(0xFF222A3B) : const Color(0xFFF1F5F9))
      : (_dark ? const Color(0xFF232142) : const Color(0xFFEEEEF5));

  /// Filled portion of a "previous period" bar.
  static Color get trackComparison => WebLook.on
      ? (_dark ? const Color(0xFF2C3548) : const Color(0xFFE2E8F0))
      : (_dark ? const Color(0xFF2D2B4D) : const Color(0xFFE2E2EC));

  // --- text ---

  /// Headings and primary values.
  static Color get textPrimary => WebLook.on
      ? (_dark ? const Color(0xFFE6EAF2) : const Color(0xFF0B1C30))
      : (_dark ? const Color(0xFFEDECF8) : const Color(0xFF17172B));

  /// Body copy and table cells.
  static Color get textSecondary => WebLook.on
      ? (_dark ? const Color(0xFFC1C8D6) : const Color(0xFF475569))
      : (_dark ? const Color(0xFFC9C7DD) : const Color(0xFF45455C));

  /// Supporting copy, column headers.
  static Color get textMuted => WebLook.on
      ? (_dark ? const Color(0xFFA8B2C3) : const Color(0xFF64748B))
      : (_dark ? const Color(0xFFAEACC8) : const Color(0xFF5A5A73));

  /// Timestamps, unit labels, de-emphasised captions.
  /// Was #94A3B8, 2.6:1 on white (2026-12-01): too light for the category
  /// under a report's title or "4 DAYS AGO". Now 4.75:1 on white and 4.5:1
  /// on [surfaceMuted], WCAG AA; checked in text_contrast_test.dart.
  static Color get textFaint => WebLook.on
      ? (_dark ? const Color(0xFF9AA5B8) : const Color(0xFF667489))
      : (_dark ? const Color(0xFF9E9BBC) : const Color(0xFF686882));

  static const Color textOnDark = Color(0xFFFFFFFF);

  /// Placeholder text in login form fields.
  static Color get textPlaceholder =>
      _dark ? const Color(0x61FFFFFF) : const Color(0x61000000);

  // --- report status ---
  // Chip fills and foregrounds for the Recent Reports table. Mapped from
  // ReportStatus in core/enums/report_status.dart by
  // core/widgets/status_chip.dart.

  static Color get statusPendingBackground =>
      _dark ? const Color(0xFF45191C) : const Color(0xFFFEE2E2);
  static Color get statusPendingForeground =>
      _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

  /// UNDER REVIEW, set apart from PENDING (2026-11-26): the adviser read
  /// a report under review, in PENDING's red, as still pending. Also the
  /// note a rescheduled report carries. Amber on cream, 7.0:1.
  static Color get statusReviewBackground =>
      _dark ? const Color(0xFF3D2E10) : const Color(0xFFFEF3C7);
  static Color get statusReviewForeground =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);

  static Color get statusInProgressBackground =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);
  static Color get statusInProgressForeground =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);

  static Color get statusResolvedBackground =>
      _dark ? const Color(0xFF143524) : const Color(0xFFDCFCE7);
  static Color get statusResolvedForeground =>
      _dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);

  static Color get statusNeutralBackground =>
      _dark ? const Color(0xFF273041) : const Color(0xFFF1F5F9);
  static Color get statusNeutralForeground =>
      _dark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

  // --- one colour per report status (2026-12-01) ---
  // Read through `StatusLook` in core/widgets/status_chip.dart: the
  // console's chips, the faculty app's chips and pills, the utility app's
  // work-order status, the dashboard's breakdown. Each chip carries an
  // icon as well, so no status rests on colour alone. Ink on its fill,
  // and white on the ink, are both at least 4.5:1 (WCAG AA); checked in
  // test/unit/core/status_look_test.dart.

  /// PENDING (submitted): slate.
  static Color get statusSubmittedFill =>
      _dark ? const Color(0xFF273041) : const Color(0xFFF1F5F9);
  static Color get statusSubmittedInk =>
      _dark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

  /// UNDER REVIEW: blue.
  static Color get statusUnderReviewFill =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);
  static Color get statusUnderReviewInk =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);

  /// APPROVED (and the faculty app's Scheduled): teal.
  static Color get statusApprovedFill =>
      _dark ? const Color(0xFF123A37) : const Color(0xFFCCFBF1);
  static Color get statusApprovedInk =>
      _dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);

  /// ASSIGNED: indigo.
  static Color get statusAssignedFill =>
      _dark ? const Color(0xFF262A5A) : const Color(0xFFE0E7FF);
  static Color get statusAssignedInk =>
      _dark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA);

  /// IN PROGRESS: amber.
  static Color get statusWorkingFill =>
      _dark ? const Color(0xFF3D2E10) : const Color(0xFFFEF3C7);
  static Color get statusWorkingInk =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);

  /// FOR REVIEW (work done, awaiting sign-off): purple.
  static Color get statusForReviewFill =>
      _dark ? const Color(0xFF35204F) : const Color(0xFFF3E8FF);
  static Color get statusForReviewInk =>
      _dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE);

  /// COMPLETED: green.
  static Color get statusCompletedFill =>
      _dark ? const Color(0xFF143524) : const Color(0xFFDCFCE7);
  static Color get statusCompletedInk =>
      _dark ? const Color(0xFF86EFAC) : const Color(0xFF166534);

  /// CLOSED (completed, and rated or closed out): a deeper emerald, with
  /// its own icon, so it reads as finished and apart from COMPLETED.
  /// On hold (2026-12-05): orange, apart from in progress's amber and
  /// rejected's red.
  static Color get statusOnHoldFill =>
      _dark ? const Color(0xFF3B1F0E) : const Color(0xFFFFEDD5);
  static Color get statusOnHoldInk =>
      _dark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412);

  static Color get statusClosedFill =>
      _dark ? const Color(0xFF0F2F2A) : const Color(0xFFCCEFE3);
  static Color get statusClosedInk =>
      _dark ? const Color(0xFF6EE7B7) : const Color(0xFF064E3B);

  /// REJECTED: red.
  static Color get statusRejectedFill =>
      _dark ? const Color(0xFF45191C) : const Color(0xFFFEE2E2);
  static Color get statusRejectedInk =>
      _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

  /// MERGED and ARCHIVED: a warm neutral, apart from PENDING's slate.
  static Color get statusEndedFill =>
      _dark ? const Color(0xFF2B2927) : const Color(0xFFF5F5F4);
  static Color get statusEndedInk =>
      _dark ? const Color(0xFFD6D3D1) : const Color(0xFF57534E);

  // --- stat card accents ---
  // The four coloured left-edge rules on the dashboard stat cards, in the
  // order the design places them.

  static Color get statAccentTotal => WebLook.on
      ? (_dark ? const Color(0xFF9DB4FF) : const Color(0xFF00236F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF2D2683));
  static Color get statAccentNeedsReview =>
      _dark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  static Color get statAccentInProgress =>
      _dark ? const Color(0xFFE0B23A) : const Color(0xFFC8960C);
  static Color get statAccentCompleted =>
      _dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);

  // --- charts ---

  /// Category donut series, in legend order.
  static List<Color> get categorySeries => _dark
      // Lighter on the dark surfaces, each still its own hue.
      ? const [
          Color(0xFFA5B4FC),
          Color(0xFFFDCC14),
          Color(0xFFD08A5C),
          Color(0xFF4ADE80),
          Color(0xFF60A5FA),
          Color(0xFFF87171),
          Color(0xFF94A3B8),
        ]
      : const [
          Color(0xFF00236F),
          Color(0xFFFDCC14),
          Color(0xFF722A00),
          Color(0xFF15803D),
          Color(0xFF1D4ED8),
          Color(0xFFB91C1C),
          Color(0xFF64748B),
        ];

  /// Fill for the "Others" slice and any category beyond
  /// [categorySeries].
  static Color get categoryOther =>
      _dark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);

  // --- activity feed dots ---

  static const Color activityPositive = Color(0xFF22C55E);
  static Color get activityInfo => WebLook.on
      ? (_dark ? const Color(0xFF9DB4FF) : const Color(0xFF00236F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF2D2683));
  static Color get activityNeutral =>
      _dark ? const Color(0xFF7B8799) : const Color(0xFF94A3B8);

  // --- Objective 2.B: management screens ---
  // Read from nodes 196:1371 (Damage Reports), 61:4970 (Task Assignment)
  // and 202:5355 (Work Order Management). The three frames spell the same
  // greys and navies with slightly different hex values; where two were
  // visually the same role they map onto the existing token above rather
  // than minting a near-duplicate here.

  /// Stronger control borders: filter pills, inputs, pagination buttons.
  /// A field's outline (2026-12-05): dark enough to mark out the field
  /// at 3:1, as WCAG 1.4.11 asks of a control's edge. Card and divider
  /// lines stay lighter: they only group things.
  static Color get inputOutline =>
      _dark ? const Color(0xFF6E6B96) : const Color(0xFF8A8AA0);

  static Color get borderStrong => WebLook.on
      ? (_dark ? const Color(0xFF3A4459) : const Color(0xFFC4C5D3))
      : (_dark ? const Color(0xFF3D3A60) : const Color(0xFFCBCBD9));

  /// Filter pills and the pagination strip — a barely-blue white.
  static Color get surfaceTint => WebLook.on
      ? (_dark ? const Color(0xFF18203A) : const Color(0xFFF8F9FF))
      : (_dark ? const Color(0xFF1A1936) : const Color(0xFFFAFAFE));

  /// Recessed panels: the work-order filter bar and Kanban columns.
  static Color get surfaceSunken => WebLook.on
      ? (_dark ? const Color(0xFF121826) : const Color(0xFFF1F4FB))
      : (_dark ? const Color(0xFF12112A) : const Color(0xFFF1F1F7));

  /// Segmented-toggle track and the work-order assignee avatar.
  static Color get surfaceControl => WebLook.on
      ? (_dark ? const Color(0xFF232B3D) : const Color(0xFFEBEEF5))
      : (_dark ? const Color(0xFF24224A) : const Color(0xFFEBEBF3));

  /// Neutral count badge on the Pending and For Review columns.
  static Color get badgeNeutral => WebLook.on
      ? (_dark ? const Color(0xFF2C3548) : const Color(0xFFDFE2E9))
      : (_dark ? const Color(0xFF2D2B4D) : const Color(0xFFE2E2EC));

  /// Soft amber: the active view toggle and the In Progress count badge.
  static const Color highlightAmber = Color(0xFFFED65B);

  /// Olive text and borders paired with [highlightAmber], and the outlined
  /// "View" row action.
  static Color get accentOlive =>
      _dark ? const Color(0xFFE3C35A) : const Color(0xFF745B00);

  /// Row-action icons in the reports table.
  static Color get iconMuted => WebLook.on
      ? (_dark ? const Color(0xFF939DB0) : const Color(0xFF757683))
      : (_dark ? const Color(0xFFA3A1BE) : const Color(0xFF6E6E88));

  /// The left edge on the report card currently selected for assignment.
  static Color get cardSelectedAccent =>
      _dark ? const Color(0xFFF87171) : const Color(0xFFEF4444);

  /// Initials tile behind an active person's avatar.
  static Color get avatarBackground => WebLook.on
      ? (_dark ? const Color(0xFF1E2A44) : const Color(0xFFEFF6FF))
      : (_dark ? const Color(0xFF24224A) : const Color(0xFFEDEBFC));

  /// Personnel status: dot and label for an active account…
  static const Color presenceActive = Color(0xFF10B981);
  static Color get presenceActiveText =>
      _dark ? const Color(0xFF4ADE80) : const Color(0xFF047857);

  /// …and for an inactive one.
  static Color get presenceInactive =>
      _dark ? const Color(0xFF4B5563) : const Color(0xFFCBD5E1);

  // Priority chips (node 196:1371). The design shows three levels; CRITICAL
  // reuses HIGH's red as a solid fill, the one treatment not drawn in any
  // frame, so the most severe level reads as the most severe.
  static Color get priorityLowBackground =>
      _dark ? const Color(0xFF1F2F4D) : const Color(0xFFD3E4FE);
  static Color get priorityLowForeground =>
      _dark ? const Color(0xFFBFD3FA) : const Color(0xFF444652);
  static Color get priorityMediumBackground =>
      _dark ? const Color(0xFF3D3210) : const Color(0xFFFFE08B);
  static Color get priorityMediumForeground =>
      _dark ? const Color(0xFFFFE08B) : const Color(0xFF241A00);
  static Color get priorityHighBackground =>
      _dark ? const Color(0xFF4A1C1A) : const Color(0xFFFFDAD6);
  static Color get priorityHighForeground =>
      _dark ? const Color(0xFFFFB4AB) : const Color(0xFF93000A);
  static const Color priorityCriticalBackground = Color(0xFF93000A);
  static const Color priorityCriticalForeground = Color(0xFFFFFFFF);

  // Report pins on the campus map, by priority (2026-12-08). Never the only
  // sign: each pin carries its letter (C, H, M, L) and the map's key names
  // each colour. In the dark a step lighter, so a pin still stands out
  // against the darkened console around the map.
  static Color get priorityPinCritical =>
      _dark ? const Color(0xFFEF4444) : const Color(0xFFDC2626);
  static Color get priorityPinHigh =>
      _dark ? const Color(0xFFF97316) : const Color(0xFFEA580C);
  static Color get priorityPinMedium =>
      _dark ? const Color(0xFFFACC15) : const Color(0xFFEAB308);
  static Color get priorityPinLow =>
      _dark ? const Color(0xFF22C55E) : const Color(0xFF16A34A);

  // --- Objective 2.C: personnel, analytics, user accounts ---

  /// Personnel availability (node 200:4316): the metric card accents and
  /// the dot beside each row's status.
  static const Color presenceAvailable = activityPositive;
  static const Color presenceBusy = ctaAmber;

  /// The personnel search-and-filter strip, and its square filter button.
  static Color get filterBarBackground => WebLook.on
      ? (_dark ? const Color(0xFF1B2547) : const Color(0xFFE5EEFF))
      : (_dark ? const Color(0xFF1B1A3A) : const Color(0xFFF1F0FC));
  static Color get filterButtonBackground => WebLook.on
      ? (_dark ? const Color(0xFF1F2F4D) : const Color(0xFFD3E4FE))
      : (_dark ? const Color(0xFF24224A) : const Color(0xFFE7E5FB));

  /// Table header rows and the alternate-row stripe (nodes 200:4316 and
  /// 89:4626 share the value).
  static Color get tableStripe => WebLook.on
      ? (_dark ? const Color(0xFF1A2236) : const Color(0xFFF8FAFC))
      : (_dark ? const Color(0xFF1A1936) : const Color(0xFFF8F8FC));

  /// Analytics KPI trend chips (node 85:3649). The design draws only the
  /// favourable case; the unfavourable one mirrors it in red.
  static Color get trendGoodBackground =>
      _dark ? const Color(0xFF12301F) : const Color(0xFFF0FDF4);
  static Color get trendGoodForeground => statAccentCompleted;
  static Color get trendBadBackground =>
      _dark ? const Color(0xFF3A1719) : const Color(0xFFFEF2F2);
  static Color get trendBadForeground => statAccentNeedsReview;

  /// Completion-rate progress fill.
  static const Color progressFill = activityPositive;

  /// Resolution-time line and its points (node 85:4146).
  static Color get chartLine => WebLook.on
      ? (_dark ? const Color(0xFF8FA8FF) : const Color(0xFF1A3A8F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF3B33A6));

  /// The "Top Reported Issues" card's title strip.
  static Color get tableTitleBar => WebLook.on
      ? (_dark ? const Color(0xFF182033) : const Color(0xFFFBFCFD))
      : (_dark ? const Color(0xFF1A1936) : const Color(0xFFFAFAFE));

  /// Arrow colours in the issues table's TREND column.
  static Color get trendUp => error;
  static const Color trendDown = activityPositive;
  static Color get trendFlat => textFaint;

  /// User account role chips and legend dots (node 89:4626).
  static Color get roleRequestorBackground =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);
  static Color get roleRequestorForeground =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
  static const Color roleRequestorDot = Color(0xFF3B82F6);
  static Color get roleMaintenanceBackground =>
      _dark ? const Color(0xFF3B2412) : const Color(0xFFFFEDD5);
  static Color get roleMaintenanceForeground =>
      _dark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C);
  static const Color roleMaintenanceDot = Color(0xFFF97316);
  static Color get roleAdminBackground =>
      _dark ? const Color(0xFF35204F) : const Color(0xFFF3E8FF);
  static Color get roleAdminForeground =>
      _dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE);
  static const Color roleAdminDot = Color(0xFFA855F7);

  /// An inactive account's row, chip and status (node 89:4843).
  static Color get inactiveRowBackground => WebLook.on
      ? (_dark ? const Color(0xFF141A26) : const Color(0xFFF7F9FB))
      : (_dark ? const Color(0xFF131229) : const Color(0xFFF7F7FA));
  static Color get inactiveChipBackground => WebLook.on
      ? (_dark ? const Color(0xFF232B3D) : const Color(0xFFEEF1F6))
      : (_dark ? const Color(0xFF24224A) : const Color(0xFFEEEEF4));
  static Color get inactiveForeground =>
      _dark ? const Color(0xFF7D879A) : const Color(0xFFA2ACB9);

  /// Account status: ACTIVE in green, the legend's inactive dot in slate.
  static Color get accountActive => statAccentCompleted;

  /// PENDING: someone who signed themselves up and awaits approval (3.A).
  /// Amber, as the console's other "needs a decision" states are.
  static Color get accountPending =>
      _dark ? const Color(0xFFF5A35C) : const Color(0xFFB45309);

  /// The mark on a report the duplicate rules flag (Objective 4.C): the
  /// same amber, since it too waits on an administrator's decision.
  static Color get duplicateFlag => accountPending;
  static Color get accountInactiveDot => presenceInactive;

  // --- feedback ---

  static Color get error =>
      _dark ? const Color(0xFFFF8A80) : const Color(0xFFBA1A1A);

  /// Notification badge on the top bar bell.
  static const Color notificationBadge = Color(0xFFBA1A1A);

  // --- faculty and staff app: Report Damage (Figma 165:137, Objective 3.C) ---

  /// Behind the whole screen.
  static Color get mobilePageBackground =>
      _dark ? const Color(0xFF0D0C1C) : const Color(0xFFF1F1F7);

  /// The title and description boxes: gold at 27% (`rgba(200,150,12,.27)`).
  static const Color formFieldTint = Color(0x45C8960C);

  /// Placeholder text in those boxes (`rgba(117,118,131,.5)`).
  static Color get formPlaceholder =>
      _dark ? const Color(0x80AEACC8) : const Color(0x80757683);

  /// The screen title, back arrow, DAMAGE DESCRIPTION label and the photo
  /// prompt — black at 72%.
  static Color get textStrong =>
      _dark ? const Color(0xE6FFFFFF) : const Color(0xB8000000);

  /// The photo drop zone's fill (`rgba(255,255,255,.5)`).
  static Color get dropZoneFill =>
      _dark ? const Color(0x26FFFFFF) : const Color(0x80FFFFFF);

  /// The circle behind the camera glyph (`rgba(26,58,143,.1)`).
  static Color get cameraCircle =>
      _dark ? const Color(0x1FA8A2EA) : const Color(0x1A1A3A8F);

  /// The navy wash over the map preview (`rgba(0,35,111,.05)`).
  static Color get mapWash =>
      _dark ? const Color(0x149DB4FF) : const Color(0x0D00236F);

  /// "Tap to adjust location on map" underline (`rgba(0,35,111,.4)`).
  static Color get mapLinkUnderline =>
      _dark ? const Color(0x66A8A2EA) : const Color(0x6600236F);

  /// Glow under Submit Report (`rgba(0,35,111,.2)`).
  static Color get submitGlow =>
      _dark ? const Color(0x334A42C0) : const Color(0x3300236F);

  /// The header's bell.
  static Color get mobileBell =>
      _dark ? const Color(0xFFEDECF8) : const Color(0xFF000613);

  /// AUTO-CAPTURE switched on: a black track.
  static Color get toggleOnTrack =>
      _dark ? const Color(0xFF4A42C0) : const Color(0xFF000000);

  /// Switched off. The design draws only the on state; this is the
  /// border grey, so the track still reads as a control.
  static Color get toggleOffTrack => borderStrong;

  /// Validation messages, one per background they sit on — the design has
  /// no error state, and the admin console's red is unreadable on navy and
  /// on gold. Each clears 4.5:1 against its card.
  static const Color errorOnNavy = Color(0xFFFFB4AB);
  static const Color errorOnGold = Color(0xFF690005);

  // --- faculty and staff app: sign-in, home, My Reports (Objective 3.A) ---
  //
  // Sampled from 1x PNG exports of Figma `193:310`, `194:455`, `170:2050`
  // and `169:1251`: the MCP quota was spent, so these are not yet checked
  // against the file's own values.

  /// Report progress, one colour each — the home screen's chips (Figma
  /// `170:2050`), used on My Reports as well so a report reads the same on
  /// both. White text on all three, as drawn.
  static const Color progressPending = Color(0xFFFDCC14);
  static const Color progressInProgress = Color(0xFF2563EB);
  static const Color progressCompleted = Color(0xFF16A34A);

  /// The sign-in and sign-up cards.
  static const Color authCard = Color(0xFFFBFBFD);

  /// "DAVAO ORIENTAL STATE UNIVERSITY" above both cards.
  static const Color authUniversity = Color(0xFF9C9DC4);

  /// "Welcome back" and the sign-in labels.
  static const Color authHeading = Color(0xFF1E1B4B);

  /// "Please enter your credentials…".
  static const Color authSubtitle = Color(0xFF8180B2);

  /// Every sign-in and sign-up input box.
  static const Color authInputFill = Color(0xFFF4F7FE);

  /// Sign-in placeholders.
  static const Color authPlaceholder = Color(0xFFA5B4FC);

  /// LOGIN TO DASHBOARD.
  static const Color authSignInButton = Color(0xFF251697);

  /// The sign-in footer line.
  static const Color authFooter = Color(0xFF9A9BC3);

  /// "Create Account", and a report card's location on My Reports.
  static Color get warmHeading =>
      _dark ? const Color(0xFFEDECF8) : const Color(0xFF201B12);

  /// Sign-up labels and copy, and My Reports' category text.
  static Color get warmText =>
      _dark ? const Color(0xFFC9C7DD) : const Color(0xFF4F4634);

  /// Sign-up input outline.
  static const Color signUpInputBorder = Color(0xFFD3C5AE);

  /// Sign-up placeholders.
  static const Color signUpPlaceholder = Color(0xFFB2B0AD);

  /// The rule above "Already have an account?".
  static const Color signUpDivider = Color(0xFFEFECE6);

  /// "Login" on the sign-up card.
  static Color get linkIndigo =>
      _dark ? const Color(0xFFA8A2EA) : const Color(0xFF534EC4);

  /// The sign-up footer line.
  static const Color signUpFooter = Color(0xFF89877F);

  /// The greeting and a report row's location on the home screen.
  static Color get homeText =>
      _dark ? const Color(0xFFC9C7DD) : const Color(0xFF474747);

  /// A report row's time on the home screen.
  static Color get homeTextMuted =>
      _dark ? const Color(0xFFAEACC8) : const Color(0xFF5E5E5E);

  /// "Recent Reports".
  static Color get homeSectionTitle =>
      _dark ? const Color(0xFFEDECF8) : const Color(0xFF343638);

  /// A report row's square when the report has no photo.
  static Color get reportThumbPlaceholder =>
      _dark ? const Color(0xFF2A2760) : const Color(0xFF5E74A4);

  /// The banner's purple wash over the campus photo.
  static const Color bannerWash = Color(0xFF766FBA);

  /// The counts line on the banner.
  static const Color bannerCounts = Color(0xFFFDE68A);

  /// The bottom bar's fill.
  static Color get navBar =>
      _dark ? const Color(0xFF24224A) : const Color(0xFFC4C5D3);

  /// The glow under the raised centre button.
  static const Color navFabGlow = Color(0x80534EC4);

  /// "Reports" and its back arrow.
  static Color get myReportsTitle =>
      _dark ? const Color(0xFFEDECF8) : const Color(0xFF3F4143);

  /// The search box and the category pill on My Reports.
  static Color get warmFill =>
      _dark ? const Color(0xFF2E2A22) : const Color(0xFFF1E7D8);

  /// The search placeholder.
  static Color get searchPlaceholder =>
      _dark ? const Color(0xFF9E9BBC) : const Color(0xFF807A72);

  /// "Submitted: Oct 24, 2023".
  static Color get warmMuted =>
      _dark ? const Color(0xFFAEACC8) : const Color(0xFF817662);

  // --- faculty and staff app: report detail and timeline (Figma 169:1355,
  // Objective 3.B), sampled from the exported frame ---

  /// A progress step not reached yet: its ring and the line leading to it;
  /// also the timeline's rail and its oldest dot.
  static Color get trackingRail =>
      _dark ? const Color(0xFF3D3A60) : const Color(0xFFD3C5AE);

  /// The fill of a progress step not reached yet.
  static Color get trackingUpcomingFill =>
      _dark ? const Color(0xFF2E2A22) : const Color(0xFFEBE1D3);

  /// The icon on a progress step not reached yet.
  static Color get trackingUpcomingIcon =>
      _dark ? const Color(0xFFC9C7DD) : const Color(0xFF625947);

  /// The current step's label, and the label on a note from GSU ("ADMIN
  /// FOLLOW-UP").
  static Color get trackingAccentText =>
      _dark ? const Color(0xFFE2B53B) : const Color(0xFF795900);

  /// Behind a note from GSU on the timeline.
  static Color get trackingNoteFill =>
      _dark ? const Color(0xFF3A2E0D) : const Color(0xFFFFF8DC);

  // --- faculty and staff app: Notifications (Figma 169:1459, 3.B) ---

  /// The tick on a "work completed" notice, read or not.
  static Color get alertCompleted =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1C5EAD);

  // --- faculty and staff app: Ratings (Figma 169:1797, Objective 3.C),
  // sampled from the exported frame ---

  /// The work order number, date and room line on the rating card.
  static Color get ratingMeta =>
      _dark ? const Color(0xFFC9C7DD) : const Color(0xFF474747);

  /// "Comments", and each rating's name.
  static Color get ratingLabel =>
      _dark ? const Color(0xFFA8A2EA) : const Color(0xFF3B33AC);

  /// The comment box.
  static Color get ratingCommentFill =>
      _dark ? const Color(0xFF1C1B38) : const Color(0xFFF5F5F5);

  // --- maintenance personnel app (Objective 5; Figures 24 and 25, Chris's
  // exports Group 39, 41, 42, 43 and 47), sampled from the frames ---

  /// The Today's Tasks tile and the open to-do cards' edge.
  static const Color personnelHighlight = Color(0xFFFFC641);

  /// The other stat tiles.
  static Color get personnelTile =>
      _dark ? const Color(0xFF232150) : const Color(0xFFE7EEFF);

  /// A finished to-do on the dashboard.
  static Color get personnelDoneCard =>
      _dark ? const Color(0xFF1C1B38) : const Color(0xFFEDF1FC);

  /// Headings and card titles on the personnel pages.
  static Color get personnelTitle =>
      _dark ? const Color(0xFFEDECF8) : const Color(0xFF23334C);

  /// Body text and secondary lines.
  static Color get personnelBody =>
      _dark ? const Color(0xFFAEACC8) : const Color(0xFF64748B);

  /// Damage-type chips: light, as on the to-do cards.
  static Color get personnelChip =>
      _dark ? const Color(0xFF26245A) : const Color(0xFFDEE8FF);
  static Color get personnelChipText =>
      _dark ? const Color(0xFFC9C7F5) : const Color(0xFF1A2B48);

  /// "Upload Proof" outline.
  static Color get personnelProofBorder =>
      _dark ? const Color(0xFF3D3A60) : const Color(0xFFDAD1B8);

  /// A work order's status pill (Figure 25).
  static Color get personnelStatusPill =>
      _dark ? const Color(0xFFA8A2EA) : const Color(0xFF1D0892);

  /// The completion notes field.
  static Color get personnelNotesFill =>
      _dark ? const Color(0xFF2A2418) : const Color(0xFFFDF2E4);

  /// My Work Orders: the List / Board toggle's track, and a board column.
  static Color get personnelToggleTrack =>
      _dark ? const Color(0xFF232142) : const Color(0xFFE0E3E6);
  static Color get personnelColumn =>
      _dark ? const Color(0xFF161530) : const Color(0xFFEEF0F3);

  /// "HIGH PRIORITY" and low-stock chips.
  static Color get personnelUrgentFill =>
      _dark ? const Color(0xFF3A1A1E) : const Color(0xFFFFDAD6);
  static Color get personnelUrgentText =>
      _dark ? const Color(0xFFFFB4AB) : const Color(0xFFBA1A1A);

  /// "AVAILABLE" stock chip (Group 43).
  static Color get personnelStockFill =>
      _dark ? const Color(0xFF1B2A44) : const Color(0xFFE3ECF8);
  static Color get personnelStockText =>
      _dark ? const Color(0xFF9EC2F5) : const Color(0xFF3E6AA8);

  /// A request's "Pending" pill in Request History (Group 43, sampled).
  static Color get personnelPendingFill =>
      _dark ? const Color(0xFF2E2A22) : const Color(0xFFEBE1D3);

  // --- Inventory Management (Objective 6, Figma 200:4032 / Figure 15) ---

  /// Card captions, column headings, units.
  static Color get inventoryLabel =>
      _dark ? const Color(0xFFB8C0D0) : const Color(0xFF444652);

  /// Section headings and in-stock quantities.
  static Color get inventoryHeading => WebLook.on
      ? (_dark ? const Color(0xFF9DB4FF) : const Color(0xFF00236F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF2D2683));

  /// A low quantity's number.
  static Color get inventoryLowQuantity =>
      _dark ? const Color(0xFFE3C35A) : const Color(0xFF745B00);

  /// "IN STOCK" and "AVAILABLE".
  static Color get inventoryInStockFill =>
      _dark ? const Color(0xFF143524) : const Color(0xFFDCFCE7);
  static Color get inventoryInStockText =>
      _dark ? const Color(0xFF86EFAC) : const Color(0xFF166534);

  /// "LOW STOCK", and the gold avatar.
  static const Color inventoryLowStockFill = Color(0xFFFDCC14);
  static const Color inventoryLowStockText = Color(0xFF6E5700);

  /// "BORROWED".
  static Color get inventoryBorrowedFill =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);
  static Color get inventoryBorrowedText =>
      _dark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);

  /// "IN REPAIR", and "OUT OF STOCK" (DERIVED: the design shows no empty
  /// material; the alert colours stand for it).
  static Color get inventoryRepairFill =>
      _dark ? const Color(0xFF4A1C1A) : const Color(0xFFFFDAD6);
  static Color get inventoryRepairText =>
      _dark ? const Color(0xFFFFB4AB) : const Color(0xFF93000A);

  /// The photo area of a material card.
  static Color get inventoryPhotoFill =>
      _dark ? const Color(0xFF1E2A44) : const Color(0xFFE5EEFF);

  /// "Add New Tool".
  static Color get inventoryAddFill =>
      _dark ? const Color(0xFF1E2A44) : const Color(0xFFDCE9FF);

  /// "Search materials..." placeholder.
  static Color get inventoryPlaceholder =>
      _dark ? const Color(0xFF9AA3B2) : const Color(0xFF6B7280);

  /// The navy avatar in Current User.
  static const Color inventoryAvatarFill = Color(0xFF1A3A8F);
  static const Color inventoryAvatarText = Color(0xFF91A9FF);

  /// The table's header row and footer.
  static Color get inventoryTableBand =>
      _dark ? const Color(0xFF1A2236) : const Color(0xFFEFF4FF);

  // --- console Notifications (Objective 7.A, Figma 202:5608) ---

  /// An unread notice's fill, and the navy of its left edge, its record
  /// number and its bell tile.
  static Color get notificationUnreadFill => WebLook.on
      ? (_dark ? const Color(0xFF1B2547) : const Color(0xFFEEF2FF))
      : (_dark ? const Color(0xFF201E45) : const Color(0xFFF4F3FE));
  static Color get notificationAccent => WebLook.on
      ? (_dark ? const Color(0xFF9DB4FF) : const Color(0xFF1A3A8F))
      : (_dark ? const Color(0xFFA8A2EA) : const Color(0xFF2D2683));

  /// The words of an unread notice.
  static Color get notificationBody =>
      _dark ? const Color(0xFFB8C0D0) : const Color(0xFF444652);

  /// The icon tiles: green for work done or under way, blue for a request,
  /// orange for an account, red for stock.
  static Color get notificationTileGreen =>
      _dark ? const Color(0xFF143524) : const Color(0xFFDCFCE7);
  static Color get notificationTileBlue =>
      _dark ? const Color(0xFF1E2F55) : const Color(0xFFDBEAFE);
  static Color get notificationTileOrange =>
      _dark ? const Color(0xFF3B2412) : const Color(0xFFFFEDD5);
  static Color get notificationTileRed =>
      _dark ? const Color(0xFF45191C) : const Color(0xFFFEE2E2);

  /// "HIGH PRIORITY" on a notice.
  static Color get notificationPriorityFill =>
      _dark ? const Color(0xFF45191C) : const Color(0xFFFEE2E2);
  static Color get notificationPriorityText =>
      _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);

  // The web sign-in page's own colours (2026-12-04).

  /// Login subtitle, field hints, and footer copy on white surfaces (WCAG AA).
  static const Color loginSecondaryText = Color(0xFF475569);

  /// Login field labels on white surfaces.
  static const Color loginLabelText = Color(0xFF273247);

  /// Inline login validation and authentication errors.
  static const Color loginErrorText = Color(0xFFB91C1C);

  /// Muted blue surface and foreground for the login inactivity notice.
  static const Color loginNoticeBackground = Color(0xFFEAF1FF);
  static const Color loginNoticeForeground = Color(0xFF173E82);

  /// High-visibility table and panel outlines (the web console's).
  static Color get borderEmphasis =>
      _dark ? const Color(0xFF566276) : const Color(0xFF94A3B8);
}
