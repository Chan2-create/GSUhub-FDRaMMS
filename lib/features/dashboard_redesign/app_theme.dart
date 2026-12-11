import 'package:flutter/material.dart';

import 'models.dart';

/// The dashboard redesign's theme (2026-12-12): neutral grays, one dark
/// blue accent, Inter, flat 1px-bordered sections with no shadows. Light
/// and dark share the same token names ([DashboardColors]).
abstract final class DashboardTheme {
  static const String fontFamily = 'Inter';

  static ThemeData get light => _build(
    brightness: Brightness.light,
    tokens: DashboardColors.light,
    scheme: const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF1E3A8A),
      onPrimary: Color(0xFFFFFFFF),
      secondary: Color(0xFF374151),
      onSecondary: Color(0xFFFFFFFF),
      error: Color(0xFFB42318),
      onError: Color(0xFFFFFFFF),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF111827),
      onSurfaceVariant: Color(0xFF6B7280),
      surfaceContainerLowest: Color(0xFFF7F8FA),
      surfaceContainerHighest: Color(0xFFF3F4F6),
      outline: Color(0xFFE5E7EB),
      outlineVariant: Color(0xFFEEF0F3),
    ),
  );

  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    tokens: DashboardColors.dark,
    scheme: const ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF8EA4F0),
      onPrimary: Color(0xFF0B1437),
      secondary: Color(0xFFD1D5DB),
      onSecondary: Color(0xFF111827),
      error: Color(0xFFF97066),
      onError: Color(0xFF1F0A08),
      surface: Color(0xFF13161C),
      onSurface: Color(0xFFE5E7EB),
      onSurfaceVariant: Color(0xFF9CA3AF),
      surfaceContainerLowest: Color(0xFF0C0E12),
      surfaceContainerHighest: Color(0xFF1B1F27),
      outline: Color(0xFF272C36),
      outlineVariant: Color(0xFF20242D),
    ),
  );

  static ThemeData _build({
    required Brightness brightness,
    required DashboardColors tokens,
    required ColorScheme scheme,
  }) {
    final text = _textTheme(scheme.onSurface, tokens.muted);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      hoverColor: tokens.hover,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodySmall?.copyWith(color: scheme.surface),
        decoration: BoxDecoration(
          color: scheme.onSurface,
          borderRadius: BorderRadius.circular(4),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        waitDuration: const Duration(milliseconds: 200),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          elevation: const WidgetStatePropertyAll(0),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          textStyle: WidgetStatePropertyAll(text.labelLarge?.tabular),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: tokens.border)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.surfaceContainerHighest
                : scheme.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onSurface
                : tokens.muted,
          ),
          overlayColor: WidgetStatePropertyAll(tokens.hover),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: tokens.muted,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        labelPadding: const EdgeInsets.symmetric(horizontal: 10),
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        dividerColor: Colors.transparent,
        overlayColor: WidgetStatePropertyAll(tokens.hover),
        tabAlignment: TabAlignment.start,
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStatePropertyAll(tokens.border),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : tokens.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
      ),
      extensions: [tokens],
    );
  }

  /// Every text style the dashboard uses; widgets take colour and figures
  /// from here and never set a size of their own.
  static TextTheme _textTheme(Color ink, Color muted) => TextTheme(
    // The page title.
    headlineSmall: TextStyle(
      fontSize: 20,
      height: 28 / 20,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: ink,
    ),
    // A large figure in Insights.
    titleLarge: TextStyle(
      fontSize: 22,
      height: 28 / 22,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: ink,
    ),
    // A section's title.
    titleSmall: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
      color: ink,
    ),
    // Table cells and list text.
    bodyMedium: TextStyle(
      fontSize: 13,
      height: 18 / 13,
      fontWeight: FontWeight.w400,
      color: ink,
    ),
    // Meta lines, empty states, notes.
    bodySmall: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w400,
      color: muted,
    ),
    // Segments, tabs, emphasised cell text.
    labelLarge: TextStyle(
      fontSize: 13,
      height: 18 / 13,
      fontWeight: FontWeight.w500,
      color: ink,
    ),
    // Table headers: 12px medium.
    labelMedium: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      color: muted,
    ),
    // Initials in an avatar.
    labelSmall: TextStyle(
      fontSize: 10,
      height: 12 / 10,
      fontWeight: FontWeight.w600,
      color: muted,
    ),
  );
}

/// Width breakpoints of the dashboard's layout.
abstract final class DashboardBreakpoints {
  /// At or above: two columns.
  static const double wide = 1100;

  /// Below: tables become two-line lists.
  static const double compact = 700;

  /// The content never runs wider.
  static const double maxContent = 1280;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compact;
}

/// Spacing and shape shared by every section.
abstract final class DashboardMetrics {
  static const double radius = 6;
  static const double sectionGap = 16;
  static const double columnGap = 16;
  static const double cellGap = 12;
  static const double rowPadding = 12;
  static const double rowMinHeight = 48;
  static const double dot = 6;
  static const double avatar = 24;
  static const double barHeight = 8;
  static const double barGap = 1;
}

/// The semantic colours the [ColorScheme] has no slot for.
@immutable
class DashboardColors extends ThemeExtension<DashboardColors> {
  const DashboardColors({
    required this.overdue,
    required this.stuck,
    required this.available,
    required this.muted,
    required this.border,
    required this.hover,
    required this.neutral,
    required this.avatarFill,
    required this.avatarInk,
    required this.chart,
  });

  static const light = DashboardColors(
    overdue: Color(0xFFB42318),
    stuck: Color(0xFFB54708),
    available: Color(0xFF067647),
    muted: Color(0xFF6B7280),
    border: Color(0xFFE5E7EB),
    hover: Color(0xFFF5F6F8),
    neutral: Color(0xFF9CA3AF),
    avatarFill: Color(0xFFEEF0F3),
    avatarInk: Color(0xFF4B5563),
    chart: [
      Color(0xFF1E3A8A),
      Color(0xFF3B5BB5),
      Color(0xFF6F8BD6),
      Color(0xFFA9BAE8),
      Color(0xFFD3DCF4),
    ],
  );

  static const dark = DashboardColors(
    overdue: Color(0xFFF97066),
    stuck: Color(0xFFFDB022),
    available: Color(0xFF47CD89),
    muted: Color(0xFF9CA3AF),
    border: Color(0xFF272C36),
    hover: Color(0xFF1A1E26),
    neutral: Color(0xFF6B7280),
    avatarFill: Color(0xFF242934),
    avatarInk: Color(0xFFC3C8D1),
    chart: [
      Color(0xFFB4C3F5),
      Color(0xFF8EA4F0),
      Color(0xFF6580DA),
      Color(0xFF4561BB),
      Color(0xFF2E4590),
    ],
  );

  final Color overdue;
  final Color stuck;
  final Color available;
  final Color muted;
  final Color border;
  final Color hover;

  /// A status that asks nothing of anyone: pending, off duty.
  final Color neutral;
  final Color avatarFill;
  final Color avatarInk;

  /// Shades of the accent, for categories in a chart.
  final List<Color> chart;

  static DashboardColors of(BuildContext context) =>
      Theme.of(context).extension<DashboardColors>()!;

  /// The colour a [Tone] stands for.
  Color tone(Tone tone, ColorScheme scheme) => switch (tone) {
    Tone.accent => scheme.primary,
    Tone.overdue => overdue,
    Tone.stuck => stuck,
    Tone.available => available,
    Tone.neutral => neutral,
    Tone.chart1 => chart[0],
    Tone.chart2 => chart[1],
    Tone.chart3 => chart[2],
    Tone.chart4 => chart[3],
    Tone.chart5 => chart[4],
  };

  @override
  DashboardColors copyWith({
    Color? overdue,
    Color? stuck,
    Color? available,
    Color? muted,
    Color? border,
    Color? hover,
    Color? neutral,
    Color? avatarFill,
    Color? avatarInk,
    List<Color>? chart,
  }) => DashboardColors(
    overdue: overdue ?? this.overdue,
    stuck: stuck ?? this.stuck,
    available: available ?? this.available,
    muted: muted ?? this.muted,
    border: border ?? this.border,
    hover: hover ?? this.hover,
    neutral: neutral ?? this.neutral,
    avatarFill: avatarFill ?? this.avatarFill,
    avatarInk: avatarInk ?? this.avatarInk,
    chart: chart ?? this.chart,
  );

  @override
  DashboardColors lerp(DashboardColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return DashboardColors(
      overdue: mix(overdue, other.overdue),
      stuck: mix(stuck, other.stuck),
      available: mix(available, other.available),
      muted: mix(muted, other.muted),
      border: mix(border, other.border),
      hover: mix(hover, other.hover),
      neutral: mix(neutral, other.neutral),
      avatarFill: mix(avatarFill, other.avatarFill),
      avatarInk: mix(avatarInk, other.avatarInk),
      chart: [
        for (var i = 0; i < chart.length; i++) mix(chart[i], other.chart[i]),
      ],
    );
  }
}

/// Numbers, IDs and dates line up in columns.
extension TabularFigures on TextStyle {
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
