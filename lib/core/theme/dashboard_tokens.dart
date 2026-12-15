import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../enums/priority_level.dart';
import 'app_type_scale.dart';
import 'shell_tokens.dart';

/// The administrator dashboard's tokens (2026-12-04, the command-center
/// redesign). Additive: nothing here changes a token another screen
/// reads, and the phone apps read none of it.
///
/// Sizes are written in on-screen pixels, as [ShellMetrics] is: the
/// console is drawn at nine tenths, so each is divided by the scale once,
/// here. The layout widths ([sideBySideFrom], [columnsFrom],
/// [kpiInlineFrom]) are the exception: they compare with the page's own
/// (layout) width. Every size sits on the 8px grid, or its 4px half-step.
abstract final class DashMetrics {
  static const double _px = 1 / ShellMetrics.consoleScale;

  // --- the page ---

  /// The content never runs wider than this (1440 on screen): at 1920 it
  /// stays at the start of the panel, lines short enough to read.
  static const double pageMaxWidth = 1440 * _px;

  /// From this content width (layout px), the queue and the team rail sit
  /// side by side, 8 and 4 of 12 columns: 1920 windows, and 1280 with
  /// the sidebar folded.
  static const double sideBySideFrom = 1200;

  /// Narrower than this (layout px), one column: a narrow desktop window.
  /// From it, the rail's two parts share a row.
  static const double columnsFrom = 720;

  /// The 12-column grid's gutter, and the space between the page's rows.
  static const double gutter = 24 * _px;

  /// The gutter in one column.
  static const double gutterNarrow = 16 * _px;

  // --- surfaces ---

  /// A bordered surface's corners, and the inset panel's (the shell's).
  static const double cardRadius = 12 * _px;
  static const double panelRadius = 20 * _px;

  static const double cardPadding = 24 * _px;

  /// Between a section's title and its note; between its header and body.
  static const double headerGap = 4 * _px;
  static const double bodyGap = 16 * _px;

  /// The most a list inside a surface grows before it scrolls inside.
  static const double listMaxHeight = 480 * _px;

  // --- the header ---

  /// Between "Dashboard" and the period's dates under it.
  static const double titleGap = 4 * _px;

  /// Under the header, before the key numbers.
  static const double headerBottom = 24 * _px;

  /// The header's buttons and the period control are this tall.
  static const double control = 36 * _px;
  static const double controlRadius = 8 * _px;
  static const double controlPadding = 12 * _px;
  static const double controlIcon = 16 * _px;
  static const double controlGap = 8 * _px;

  /// Between the header's groups: the period, freshness, Edit.
  static const double controlGroupGap = 16 * _px;

  /// The freshness dot.
  static const double liveDot = 8 * _px;

  // --- the period control ---

  static const double segmentInset = 4 * _px;
  static const double segmentPadding = 12 * _px;
  static const double segmentRadius = 6 * _px;
  static const double trackRadius = 10 * _px;

  // --- the key numbers: a strip, no surface ---

  /// From this width (layout px) the key numbers sit in one row.
  static const double kpiInlineFrom = 600;

  /// Each number's room: across, and above and below.
  static const double kpiPaddingX = 24 * _px;
  static const double kpiPaddingY = 8 * _px;

  /// Between the name, the number and the line under it.
  static const double kpiValueGap = 4 * _px;
  static const double kpiMetaGap = 4 * _px;

  /// The rule between two numbers stops this short of each end.
  static const double kpiRuleInset = 8 * _px;
  static const double alertDot = 8 * _px;

  /// How far a key number's focus ring stands out from its text.
  static const double focusOutset = 6 * _px;

  // --- rows, chips and marks ---

  static const double chipHeight = 24 * _px;
  static const double chipPadding = 8 * _px;
  static const double tableRow = 56 * _px;
  static const double listRow = 48 * _px;
  static const double statusDot = 8 * _px;

  /// A list's filter chip: a 32 pill.
  static const double filterHeight = 32 * _px;
  static const double filterPadding = 12 * _px;

  /// A table's header row, and the room between two of its columns.
  static const double tableHeader = 40 * _px;
  static const double columnGap = 16 * _px;

  /// The chevron at a row's end, shown on hover and focus, and its room.
  static const double chevron = 16 * _px;
  static const double chevronRoom = 32 * _px;

  /// The surface gap between stacked segments and adjacent bars.
  static const double markGap = 2 * _px;

  // --- states and motion ---

  static const double focusRing = 2 * _px;
  static const Duration stateDuration = Duration(milliseconds: 160);
  static const Curve stateCurve = Curves.easeOutCubic;

  /// A section comes in: fades up [enterOffset] over [enterDuration], each
  /// [enterStagger] after the one before; five sections finish in 360ms.
  static const Duration enterDuration = Duration(milliseconds: 200);
  static const Duration enterStagger = Duration(milliseconds: 40);
  static const double enterOffset = 8 * _px;
  static const Curve enterCurve = Curves.easeOutCubic;

  /// A chart draws itself once, on first show.
  static const Duration chartDuration = Duration(milliseconds: 400);
  static const Curve chartCurve = Curves.easeOut;
}

/// The dashboard's three shadow levels. On dark, none: surfaces are told
/// apart by their fill and hairline.
abstract final class DashShadows {
  static bool get _dark => AppColors.brightness == Brightness.dark;

  /// A surface at rest: one hairline shadow.
  static List<BoxShadow> get rest => _dark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A0B1C30),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
        ];

  /// A chosen segment, a raised control.
  static List<BoxShadow> get raised => _dark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x140B1C30),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ];

  /// A menu or tooltip over the page.
  static List<BoxShadow> get overlay => const [
    BoxShadow(color: Color(0x1F0B1C30), offset: Offset(0, 8), blurRadius: 24),
  ];
}

/// What a state says, in five tones; red, amber and green are kept for
/// these and nothing else.
enum DashTone {
  /// Waits on an administrator: amber.
  waiting,

  /// Work under way: navy.
  active,

  /// Done: green.
  done,

  /// Over, no work to come: a neutral.
  ended,

  /// Refused or late: red.
  danger,
}

/// The dashboard's colours. Getters: each follows the console's theme.
///
/// Navy carries the structure (ink, the primary), gold is for one
/// highlight at most, and red, amber and green say a state, never decorate.
abstract final class DashColors {
  static bool get _dark => AppColors.brightness == Brightness.dark;

  static Color get surface => AppColors.surface;
  static Color get outline => AppColors.cardOutline;

  /// A hairline inside a surface: between rows, under a header.
  static Color get divider => AppColors.borderSubtle;

  /// A rule on the page itself, between the key numbers.
  static Color get rule => AppColors.border;

  /// A row under the pointer, inside a surface.
  static Color get hoverFill =>
      _dark ? const Color(0xFF1B2232) : const Color(0xFFF8FAFC);

  /// The keyboard focus ring: the console's primary, as the top bar's.
  static Color get focusRing => AppColors.primary;

  /// Something waits on someone: the amber of a state, with words beside.
  static Color get alert => AppColors.statusWorkingInk;

  /// The freshness dot: live, or reconnecting.
  static Color get live =>
      _dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
  static Color get reconnecting => AppColors.statusWorkingInk;

  /// A trend's words: good news, bad news, neither.
  static Color get good => AppColors.statusCompletedInk;
  static Color get bad => AppColors.statusRejectedInk;

  /// The period control's track and its chosen segment.
  static Color get track => AppColors.surfaceControl;
  static Color get segmentSelected =>
      _dark ? const Color(0xFF34405A) : const Color(0xFFFFFFFF);

  /// A segment under the pointer: a shade darker than the track, so it
  /// never reads as a second chosen one (2026-12-10).
  static Color get segmentHover =>
      _dark ? const Color(0x1FFFFFFF) : const Color(0x0F0F172A);

  // --- state tones: a status chip, a queue item's signal ---

  /// A tone's chip fill, the ink of its words, and its dot. The ink is at
  /// least 4.5:1 on the fill in both modes.
  static Color toneFill(DashTone tone) => switch (tone) {
    DashTone.waiting =>
      _dark ? const Color(0xFF3A2A10) : const Color(0xFFFEF3E2),
    DashTone.active =>
      _dark ? const Color(0xFF1C2A47) : const Color(0xFFEEF2FA),
    DashTone.done => _dark ? const Color(0xFF12301F) : const Color(0xFFECFDF3),
    DashTone.ended => _dark ? const Color(0xFF232B3D) : const Color(0xFFF1F5F9),
    DashTone.danger =>
      _dark ? const Color(0xFF3A1A1A) : const Color(0xFFFEF3F2),
  };

  static Color toneInk(DashTone tone) => switch (tone) {
    DashTone.waiting =>
      _dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
    DashTone.active =>
      _dark ? const Color(0xFFAFC3F0) : const Color(0xFF1C4380),
    DashTone.done => _dark ? const Color(0xFF86EFAC) : const Color(0xFF067647),
    DashTone.ended => _dark ? const Color(0xFFC1C8D6) : const Color(0xFF475569),
    DashTone.danger =>
      _dark ? const Color(0xFFFCA5A5) : const Color(0xFFB42318),
  };

  static Color toneDot(DashTone tone) => switch (tone) {
    DashTone.waiting =>
      _dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
    DashTone.active =>
      _dark ? const Color(0xFF6E8FD0) : const Color(0xFF3057A3),
    DashTone.done => _dark ? const Color(0xFF22C55E) : const Color(0xFF12B76A),
    DashTone.ended => _dark ? const Color(0xFF7B8799) : const Color(0xFF94A3B8),
    DashTone.danger =>
      _dark ? const Color(0xFFF87171) : const Color(0xFFD92D20),
  };

  /// A tooltip's box and its words: dark under white by day, light under
  /// near-black by night. Opaque, so what is behind never shows through.
  static Color get tooltipBox =>
      _dark ? const Color(0xFFE5E9F0) : const Color(0xFF4B5563);
  static Color get tooltipInk =>
      _dark ? const Color(0xFF111827) : const Color(0xFFFFFFFF);

  /// A chosen filter chip: navy's lightest step, its words in the primary.
  static Color get filterSelected =>
      _dark ? const Color(0xFF1C2A47) : const Color(0xFFE3EAF5);

  // --- charts ---
  // Validated with the dataviz validator (six checks, OKLCH/OKLab) against
  // the surfaces they sit on, light #FFFFFF and dark #161C2A, 2026-12-04.

  /// The chart series, in fixed order, never cycled: navy, teal, light
  /// navy, gold, rose. Past five, the rest fold into [seriesOther].
  /// Passes every check in both modes (worst adjacent CVD ΔE 15.0 light,
  /// 14.5 dark). Light navy and gold sit under 3:1 on white, and light
  /// navy on dark: every mark is named beside it, so none relies on its
  /// colour alone.
  static List<Color> get series => _dark
      ? const [
          Color(0xFF4B77CC),
          Color(0xFF20A89B),
          Color(0xFF43629C),
          Color(0xFFCB9317),
          Color(0xFFC5617C),
        ]
      : const [
          Color(0xFF3057A3),
          Color(0xFF008E82),
          Color(0xFF7AA3E0),
          Color(0xFFDFA11A),
          Color(0xFFC5617C),
        ];

  /// "Other": a neutral, so it never reads as one more category.
  static Color get seriesOther =>
      _dark ? const Color(0xFF5B6678) : const Color(0xFFA3AEBF);

  /// A priority level: one hue each, Low to Critical, the same in the
  /// table and the chart. Low and Medium in navy's blues, High amber,
  /// Critical red: the urgency is a state. Passes every check in both
  /// modes (worst adjacent CVD ΔE 18.1 light, 12.3 dark). Never alone:
  /// the level's name is always beside it.
  static Color priority(PriorityLevel level) => switch (level) {
    PriorityLevel.low =>
      _dark ? const Color(0xFF1870A1) : const Color(0xFF73A9E1),
    PriorityLevel.medium =>
      _dark ? const Color(0xFF7895E3) : const Color(0xFF335AA6),
    PriorityLevel.high =>
      _dark ? const Color(0xFFD08B1D) : const Color(0xFFE39420),
    PriorityLevel.critical =>
      _dark ? const Color(0xFFD03739) : const Color(0xFFC9302D),
  };

  /// The same hue, lighter: a priority's reports still awaiting
  /// confirmation. Solid is confirmed; outlined, finished.
  static Color priorityTint(PriorityLevel level) =>
      Color.alphaBlend(priority(level).withValues(alpha: 0.38), surface);

  /// The empty part of a bar's track.
  static Color get trackEmpty => AppColors.trackBackground;
}

/// The dashboard's type, from the brand scale, at on-screen sizes:
/// nothing under 13, sentence case, figures tabular where they count.
/// Getters: colours follow the theme.
abstract final class DashText {
  static const double _px = 1 / ShellMetrics.consoleScale;
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// "Dashboard": 28/36, the ink.
  static TextStyle get pageTitle => AppTypeScale.headlineSmall.copyWith(
    fontSize: 28 * _px,
    height: 36 / 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
  );

  /// A section's title: 16/24, 600.
  static TextStyle get sectionTitle => AppTypeScale.titleSmall.copyWith(
    fontSize: 16 * _px,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Running text, a row's main line: 14/20.
  static TextStyle get body => AppTypeScale.bodySmall.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    color: AppColors.textPrimary,
  );

  /// Quiet notes, a row's second line, the period's dates: 13/18, muted.
  static TextStyle get caption => AppTypeScale.bodySmall.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    color: AppColors.textMuted,
  );

  /// A key number's name: 14/20, 500, secondary.
  static TextStyle get kpiLabel => AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textSecondary,
  );

  /// A key number: 40/48, 600, tabular figures so it holds still as it
  /// changes.
  static TextStyle get kpiValue => AppTypeScale.headlineLarge.copyWith(
    fontSize: 40 * _px,
    height: 48 / 40,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.8,
    color: AppColors.textPrimary,
    fontFeatures: _tabular,
  );

  /// The line under a key number: 13/18, 500.
  static TextStyle get meta => AppTypeScale.labelMedium.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFeatures: _tabular,
  );

  /// A period segment: 13/18, 500; chosen, 600 in the ink.
  static TextStyle get segment => AppTypeScale.labelMedium.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textSecondary,
  );
  static TextStyle get segmentSelected => segment.copyWith(
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// A button's label, a section's action: 14/20, 600.
  static TextStyle get button => AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
}
