import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Typography tokens from the Figma design.
///
/// Two families, used for distinct purposes rather than interchangeably:
/// **Poppins** carries the university-facing surfaces (login screen, admin
/// sidebar), **Public Sans** carries the dense data UI (cards, tables,
/// charts). Both are bundled — see `pubspec.yaml` for why.
abstract final class AppTextStyles {
  static const String _display = 'Poppins';
  static const String _ui = 'Public Sans';
  static const String _mono = 'Roboto Mono';

  // --- login screen (Poppins) ---

  /// "DAVAO ORIENTAL STATE UNIVERSITY"
  static TextStyle get loginHeadline => const TextStyle(
    fontFamily: _display,
    fontSize: 50,
    fontWeight: FontWeight.w700,
    color: AppColors.textOnDark,
    height: 1.2,
    shadows: [
      Shadow(offset: Offset(0, 4), blurRadius: 4, color: Color(0x40000000)),
    ],
  );

  /// "GSUhub Facility Damage Reporting and Maintenance Management System"
  static TextStyle get loginSubtitle => const TextStyle(
    fontFamily: _display,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
    height: 1.4,
    shadows: [
      Shadow(offset: Offset(0, 4), blurRadius: 4, color: Color(0x40000000)),
    ],
  );

  /// "Excellence, Innovation, and Inclusion in Higher Education."
  static TextStyle get loginTagline => const TextStyle(
    fontFamily: _display,
    fontSize: 20,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
    shadows: [
      Shadow(offset: Offset(0, 4), blurRadius: 4, color: Color(0x40000000)),
    ],
  );

  /// "Welcome back!"
  static TextStyle get loginCardTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 22,
    fontWeight: FontWeight.w400,
    color: Colors.black,
  );

  static TextStyle get loginFieldPlaceholder => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w300,
    color: AppColors.textPlaceholder,
  );

  static TextStyle get loginFieldValue => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: Colors.black,
  );

  static TextStyle get loginButton => const TextStyle(
    fontFamily: _display,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
  );

  static TextStyle get loginLink => const TextStyle(
    fontFamily: _display,
    fontSize: 18,
    fontWeight: FontWeight.w300,
    color: Colors.black,
  );

  // --- sidebar (Poppins) ---

  /// "GSU Administration"
  static TextStyle get sidebarTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textOnDark,
    shadows: [
      Shadow(offset: Offset(0, 4), blurRadius: 4, color: Color(0x40000000)),
    ],
  );

  /// "Overview", "Management", "System" group headers.
  static TextStyle get sidebarGroupLabel => const TextStyle(
    fontFamily: _display,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
  );

  static TextStyle get sidebarItem => const TextStyle(
    fontFamily: _display,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
  );

  /// Active item — dark text on the gold pill.
  static TextStyle get sidebarItemActive => const TextStyle(
    fontFamily: _display,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.onAccentGold,
  );

  static TextStyle get sidebarFooterName => TextStyle(
    fontFamily: _display,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static TextStyle get sidebarFooterRole => TextStyle(
    fontFamily: _display,
    fontSize: 12,
    fontWeight: FontWeight.w300,
    color: AppColors.textSecondary,
  );

  // --- dashboard (Public Sans) ---

  /// Card and panel headings: "Recent Reports", "Reports by Category".
  static TextStyle get sectionTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// The large number on a stat card.
  static TextStyle get statValue => TextStyle(
    fontFamily: _display,
    fontSize: 30,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// The caption under a stat card's number.
  static TextStyle get statLabel => TextStyle(
    fontFamily: _display,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Donut centre total.
  static TextStyle get chartCenterValue => TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 32 / 24,
  );

  /// "TOTAL" under the donut centre, and other small uppercase captions.
  static TextStyle get captionUpper => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textFaint,
    height: 1.5,
  );

  static TextStyle get legendLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 17 / 13,
  );

  /// Table column headers — uppercase with wide tracking.
  static TextStyle get tableHeader => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textMuted,
    letterSpacing: 0.6,
  );

  static TextStyle get tableCell => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  /// Primary cell text, e.g. the facility/issue title.
  static TextStyle get tableCellStrong => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Secondary line under a cell's primary text, e.g. the category.
  static TextStyle get tableCellCaption => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  /// Report identifiers.
  static TextStyle get monoIdentifier => TextStyle(
    fontFamily: _mono,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  /// Status chip text.
  static TextStyle get statusChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );

  // --- top bar (Public Sans) ---

  static TextStyle get topBarTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  static TextStyle get topBarMeta => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 20 / 14,
  );

  static TextStyle get buttonLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
  );

  // --- activity feed (Public Sans) ---

  static TextStyle get activityTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  static TextStyle get activityBody => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.6,
  );

  // --- bar chart (Public Sans) ---

  static TextStyle get barLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 17 / 13,
  );

  static TextStyle get bodySmall => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  /// Chart legend keys: "CURRENT MONTH" / "PREVIOUS MONTH".
  static TextStyle get legendKeyUpper => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
    height: 1.5,
  );

  // --- Objective 2.B: management screens (Public Sans) ---
  // The Work Order frame (202:5355) is set in Hanken Grotesk, Inter and
  // JetBrains Mono — an older design generation. Its text is mapped onto
  // the families already bundled (Public Sans, Roboto Mono), as 2.A did
  // with Liberation Mono, rather than shipping three more typefaces for one
  // screen.

  /// Page heading: "Damage Reports", "Task Assignment",
  /// "Work Order Management".
  static TextStyle get pageTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: -0.32,
    height: 40 / 32,
  );

  static TextStyle get pageSubtitle => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 24 / 16,
  );

  /// Body copy inside the Damage Reports panels.
  static TextStyle get bodyText => pageSubtitle;

  /// "Filters:" and similar small bold labels.
  static TextStyle get filterLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
  );

  /// Text inside filter pills and dropdown triggers.
  static TextStyle get controlText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Compact input text on the work-order filter bar.
  static TextStyle get inputText => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 19 / 13,
  );

  /// "Clear all filters", "View All Personnel".
  static TextStyle get linkText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 20 / 14,
  );

  /// The outlined "View" row action.
  static TextStyle get rowActionText => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.accentOlive,
    height: 17 / 13,
  );

  /// "Showing 1 to 10 of 42 results".
  static TextStyle get paginationSummary => pageSubtitle;

  static TextStyle get paginationPage => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Panel heading in the design's blue: "Campus View".
  static TextStyle get panelHeading => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 24 / 16,
  );

  /// Panel heading in the design's near-black: "Personnel Availability".
  static TextStyle get panelTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  /// Large primary button labels: "Create Report", "Report New Damage".
  static TextStyle get ctaLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );

  /// "UNASSIGNED REPORTS".
  static TextStyle get sectionOverline => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 24 / 16,
  );

  /// Small bold pill text: "4 PENDING", category chips.
  static TextStyle get badgeText => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );

  /// Priority chip text.
  static TextStyle get priorityChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );

  /// Report number on an assignment queue card.
  static TextStyle get queueCardId => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
    height: 17 / 13,
  );

  static TextStyle get queueCardTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 28 / 18,
  );

  /// Location lines and other secondary metadata.
  static TextStyle get metaText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 20 / 14,
  );

  /// Personnel table column headers.
  static TextStyle get panelHeaderCell => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
  );

  static TextStyle get personName => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get personRole => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  /// Initials inside an avatar tile.
  static TextStyle get avatarInitials => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
  );

  static TextStyle get taskCount => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  /// ACTIVE / INACTIVE beside the presence dot.
  static TextStyle get presenceLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );

  static TextStyle get outlineButtonSmall => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 17 / 13,
  );

  static TextStyle get kanbanColumnTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  static TextStyle get kanbanCount => const TextStyle(
    fontFamily: _mono,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 19 / 13,
  );

  /// Work-order number on a Kanban card.
  static TextStyle get workOrderId => TextStyle(
    fontFamily: _mono,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 17.5 / 12,
  );

  static TextStyle get workOrderTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 19.25 / 14,
  );

  static TextStyle get workOrderMeta => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 19 / 13,
  );

  /// Labels in the report detail view's field grid.
  static TextStyle get fieldLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textMuted,
    letterSpacing: 0.6,
    height: 17 / 13,
  );

  static TextStyle get fieldValue => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  // --- Objective 2.C: personnel (200:4316) ---

  /// "TOTAL STAFF" and siblings — sentence-size, not the dashboard caps.
  static TextStyle get metricLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 24 / 16,
  );

  static TextStyle get metricValue => TextStyle(
    fontFamily: _ui,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: -0.8,
    height: 48 / 40,
  );

  /// Personnel table headers — the design sets them at body size.
  static TextStyle get staffTableHeader => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
  );

  static TextStyle get staffName => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get staffId => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  /// Category pill text; colour comes from the category palette.
  static TextStyle get categoryChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    height: 13 / 13,
  );

  static TextStyle get staffStatus => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  static TextStyle get staffTaskCount => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
  );

  static TextStyle get staffContact => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 21 / 14,
  );

  static TextStyle get assignTaskLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.ctaAmberForeground,
  );

  /// Search, select and label text in the personnel filter strip.
  static TextStyle get filterStripText => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  static TextStyle get tableFooterText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 21 / 14,
  );

  /// "Add Personnel" — the design sets this primary button at 16px.
  static TextStyle get primaryButtonLarge => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
    height: 24 / 16,
  );

  // --- Objective 2.C: analytics (61:5086) ---

  static TextStyle get kpiLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    letterSpacing: 0.6,
    height: 13 / 13,
  );

  static TextStyle get kpiValue => TextStyle(
    fontFamily: _ui,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.8,
    height: 48 / 40,
  );

  /// The unit after a KPI value — "days".
  static TextStyle get kpiUnit => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 24 / 16,
  );

  static TextStyle get kpiFootnote => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 17.5 / 12,
  );

  /// Trend chip text; colour comes from the chip.
  static TextStyle get trendChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );

  static TextStyle get chartTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 28.8 / 18,
  );

  /// Month labels under the charts; the current month is darkened.
  static TextStyle get chartAxisLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 17 / 12,
  );

  static TextStyle get donutCenterValue => TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 31.2 / 24,
  );

  static TextStyle get legendName => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  static TextStyle get legendShare => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// "MAIN BUILDING" and its count in Reports by Building.
  static TextStyle get barRowLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    height: 17 / 13,
  );

  static TextStyle get barRowValue => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 17 / 13,
  );

  /// "-72% Improvement" badge on the resolution-time chart.
  static TextStyle get chartBadge => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );

  static TextStyle get issueRank => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get issueName => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get issueCell => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static TextStyle get issueCount => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get viewReportLink => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: 1.4,
    height: 20 / 14,
  );

  /// The top bar range selector on the Analytics page.
  static TextStyle get rangeSelect => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  // --- Objective 2.C: user accounts (89:4626) ---

  static TextStyle get tabActive => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 1,
  );

  static TextStyle get tabInactive => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1,
  );

  static TextStyle get accountsControlText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  static TextStyle get accountsButton => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
    height: 1,
  );

  static TextStyle get accountsHeader => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
    height: 13 / 13,
  );

  static TextStyle get accountName => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  static TextStyle get accountCell => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  /// Role pill and ACTIVE/INACTIVE text; colour comes from the role.
  static TextStyle get roleChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    height: 14 / 12,
  );

  static TextStyle get legendTitle => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
    height: 13 / 13,
  );

  static TextStyle get legendItem => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  // --- faculty and staff app: Report Damage (Figma 165:137, 3.C) ---

  /// "Report Damage".
  static TextStyle get mobileScreenTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textStrong,
    letterSpacing: -0.45,
    height: 28 / 18,
  );

  /// "FACILITY / ISSUE TITLE", "BUILDING" — the colour depends on the card
  /// behind it (white on navy, black on gold).
  static TextStyle get formLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    height: 17 / 13,
  );

  /// Typed text in the title box. White: the box is gold-tinted over navy.
  static TextStyle get formTitleInput => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
  );

  static TextStyle get formTitlePlaceholder => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.formPlaceholder,
  );

  /// The description box, and its placeholder in [formPlaceholder].
  static TextStyle get formTextArea => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// The value in a form select — "Engineering Bldg", "Select Type".
  static TextStyle get formSelectText => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// "Tap to take photo or upload from gallery".
  static TextStyle get dropZonePrompt => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textStrong,
    height: 20 / 14,
  );

  /// "GPS LOCATION".
  static TextStyle get gpsLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Colors.black,
    letterSpacing: 1.2,
    height: 17 / 13,
  );

  /// "AUTO-CAPTURE".
  static TextStyle get autoCaptureLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 17 / 12,
  );

  /// "Engineering Building, DOrSU".
  static TextStyle get placeName => TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 24 / 18,
  );

  /// "Lat: 7.2048, Long: 126.5354", and the geo-tag's status lines.
  static TextStyle get coordinates => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 20 / 14,
  );

  /// "Tap to adjust location on map".
  static TextStyle get mapLink => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    height: 20 / 14,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.mapLinkUnderline,
  );

  /// "Submit Report".
  static TextStyle get submitLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
    height: 24 / 18,
  );

  /// A validation message under a form field; the colour depends on the
  /// card behind it.
  static TextStyle get formError => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 17 / 13,
  );

  // --- faculty and staff app: sign-in and sign-up (193:310, 194:455, 3.A) ---
  //
  // Sizes from the frames' text boxes; the families are an assumption until
  // the design context can be read again (the MCP quota was spent). The
  // frames are HTML imports in a grotesque face, and Public Sans is the
  // closest family the app bundles.

  /// "DAVAO ORIENTAL STATE UNIVERSITY".
  static TextStyle get authUniversity => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.authUniversity,
    letterSpacing: 2.4,
    height: 17 / 13,
  );

  /// "Welcome back".
  static TextStyle get authWelcome => const TextStyle(
    fontFamily: _ui,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.authHeading,
    height: 36 / 30,
  );

  /// "Please enter your credentials to access the system."
  static TextStyle get authSubtitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.authSubtitle,
    height: 24 / 16,
  );

  /// "Email", "Password" on the sign-in card.
  static TextStyle get authLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.authHeading,
    height: 20 / 14,
  );

  /// Typed text in any sign-in or sign-up box.
  static TextStyle get authInput => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.authHeading,
    height: 21 / 16,
  );

  /// LOGIN TO DASHBOARD, CREATE ACCOUNT, REGISTER.
  static TextStyle get authButton => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 1.4,
    height: 20 / 14,
  );

  /// The footer line under both cards.
  static TextStyle get authFooter => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.authFooter,
    height: 17 / 13,
  );

  /// "Create Account".
  static TextStyle get signUpTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 32 / 24,
  );

  /// "Create An Account and Report", and "Already have an account?".
  static TextStyle get signUpText => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 20 / 14,
  );

  /// "FULL NAME", "EMAIL" — upper case in the design.
  static TextStyle get signUpLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.warmText,
    letterSpacing: 1.2,
    height: 19 / 13,
  );

  /// "Login" after "Already have an account?".
  static TextStyle get signUpLink => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.linkIndigo,
    height: 20 / 14,
  );

  /// "© 2026 GSUHUB. EXCELLENCE, INNOVATION, AND INCLUSION."
  static TextStyle get signUpFooter => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.signUpFooter,
    letterSpacing: 1.6,
    height: 19 / 13,
  );

  // --- faculty and staff app: home, My Reports, bottom bar (3.A) ---
  //
  // Poppins, as the rendered frames read; sizes from their text boxes.

  /// "Hello, James Landoy".
  static TextStyle get homeGreeting => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.homeText,
    height: 17 / 15,
  );

  /// "Faculty" under the greeting.
  static TextStyle get homeRole => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w300,
    color: AppColors.homeText,
    height: 17 / 15,
  );

  /// "Reports Overview".
  static TextStyle get bannerTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: Colors.white,
    height: 24 / 15,
  );

  /// "8 Active • 2 In-Progress • 10 Completed".
  static TextStyle get bannerCounts => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.bannerCounts,
    height: 24 / 15,
  );

  /// "Recent Reports".
  static TextStyle get homeSectionTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.homeSectionTitle,
    height: 17 / 15,
  );

  /// "AB Bldg, Room 101" on a recent report.
  static TextStyle get homeRowLocation => const TextStyle(
    fontFamily: _display,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.homeText,
    height: 18 / 14,
  );

  /// "3H AGO".
  static TextStyle get homeRowTime => const TextStyle(
    fontFamily: _display,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: AppColors.homeTextMuted,
    height: 14 / 10,
  );

  /// The home screen's category and progress pills ("Electrical",
  /// "Pending"). Colour comes from the pill.
  static TextStyle get requestorChip => const TextStyle(
    fontFamily: _display,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 16 / 11,
  );

  /// My Reports' progress pill. Colour comes from the pill.
  static TextStyle get requestorChipLarge => const TextStyle(
    fontFamily: _display,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 24 / 14,
  );

  /// My Reports' category pill.
  static TextStyle get myReportsCategory => const TextStyle(
    fontFamily: _display,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 24 / 14,
  );

  /// "Reports", the tab title beside the back arrow.
  static TextStyle get myReportsTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    color: AppColors.myReportsTitle,
    height: 28 / 20,
  );

  /// The search box, typed and placeholder.
  static TextStyle get myReportsSearch => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 24 / 15,
  );

  /// "All", "Pending" — colour comes from the filter.
  static TextStyle get myReportsFilter => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 24 / 15,
  );

  /// "Science Lab, Room 204" on a report card.
  static TextStyle get myReportsLocation => const TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.warmHeading,
    height: 24 / 15,
  );

  /// "Submitted: Oct 24, 2023".
  static TextStyle get myReportsSubmitted => const TextStyle(
    fontFamily: _display,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmMuted,
    height: 24 / 14,
  );

  /// "Home", "Reports", "Alerts", "Profile" in the bottom bar. The current
  /// tab is bolder.
  static TextStyle get navLabel => TextStyle(
    fontFamily: _display,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.primary,
    height: 18 / 12,
  );

  /// A placeholder tab's heading and copy.
  static TextStyle get placeholderTitle => const TextStyle(
    fontFamily: _display,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: AppColors.homeSectionTitle,
    height: 24 / 17,
  );

  static TextStyle get placeholderBody => const TextStyle(
    fontFamily: _display,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.homeTextMuted,
    height: 20 / 14,
  );

  // --- faculty and staff app: report detail and timeline (Figma 169:1355,
  // Objective 3.B). Public Sans, like the report form the frame was built
  // from. ---

  /// The report number at the top, in gold.
  static TextStyle get trackingNumber => const TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.accentGold,
    height: 32 / 24,
  );

  /// "In Progress" in the navy status pill.
  static TextStyle get trackingStatus => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 24 / 16,
  );

  /// "Submitted", "Active", "Finished" under the progress steps; the
  /// current one is bold and gold.
  static TextStyle get trackingStep => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 17 / 12,
  );

  /// "Linked Report", "Assigned Maintenance Personnel".
  static TextStyle get trackingCardLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.warmText,
    height: 17 / 13,
  );

  /// The report's title in its card.
  static TextStyle get trackingTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );

  /// The building and the room under the title, and timeline entries.
  static TextStyle get trackingBody => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );

  /// The confirmed damage type, navy on sand.
  static TextStyle get trackingCategory => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.primary,
    height: 24 / 16,
  );

  /// "HIGH PRIORITY", and the trade under the personnel's name.
  static TextStyle get trackingBadge => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.5,
    height: 17 / 12,
  );

  /// The assigned personnel's name.
  static TextStyle get trackingPersonName => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 24 / 16,
  );

  /// "Assigned May 24".
  static TextStyle get trackingMeta => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 17 / 12,
  );

  /// "Updates Timeline".
  static TextStyle get trackingSectionTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );

  /// "Today, 09:45 AM" above a timeline entry.
  static TextStyle get trackingWhen => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.warmText,
    height: 17 / 12,
  );

  /// "ADMIN FOLLOW-UP" — the label on a note from GSU.
  static TextStyle get trackingNoteLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.trackingAccentText,
    letterSpacing: 0.6,
    height: 24 / 15,
  );

  /// The quoted note itself.
  static TextStyle get trackingNote => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.italic,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );

  /// "Rate this Service".
  static TextStyle get trackingAction => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 24 / 16,
  );

  // --- faculty and staff app: Notifications (Figma 169:1459, 3.B) ---

  /// "Today", "Earlier".
  static TextStyle get alertsSection => const TextStyle(
    fontFamily: _ui,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.warmMuted,
    height: 20 / 15,
  );

  /// An unread notice: bold and dark.
  static TextStyle get alertsUnread => const TextStyle(
    fontFamily: _ui,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 20 / 15,
  );

  /// A read notice: regular and softer.
  static TextStyle get alertsRead => const TextStyle(
    fontFamily: _ui,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 20 / 15,
  );

  /// "2 minutes ago", "Oct 24, 10:15 AM".
  static TextStyle get alertsTime => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmMuted,
    height: 17 / 12,
  );

  // --- faculty and staff app: Ratings (Figma 169:1797, Objective 3.C) ---

  /// "WO-88421-2024", "May 24, 2026".
  static TextStyle get ratingMeta => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.ratingMeta,
    height: 17 / 12,
  );

  /// "Room 302 • HVAC Maintenance".
  static TextStyle get ratingRoom => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.ratingMeta,
    height: 20 / 14,
  );

  /// The personnel's name on the card.
  static TextStyle get ratingPerson => const TextStyle(
    fontFamily: _ui,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.warmHeading,
    height: 20 / 15,
  );

  /// The trade, white on indigo.
  static TextStyle get ratingTrade => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Colors.white,
    height: 16 / 12,
  );

  /// "How would you rate the service?".
  static TextStyle get ratingQuestion => const TextStyle(
    fontFamily: _ui,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );

  /// Each rating's name — "Response time".
  static TextStyle get ratingDimension => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.ratingLabel,
    height: 19 / 14,
  );

  /// "Very Good" under the stars, in gold.
  static TextStyle get ratingWord => const TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.accentGold,
    height: 24 / 18,
  );

  /// "Comments".
  static TextStyle get ratingCommentsLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.ratingLabel,
    height: 17 / 12,
  );

  /// Typed comments, and the placeholder in [AppColors.warmMuted].
  static TextStyle get ratingComment => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );

  /// "Submit Rating".
  static TextStyle get ratingSubmit => const TextStyle(
    fontFamily: _ui,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 28 / 20,
  );

  /// "Skip", underlined.
  static TextStyle get ratingSkip => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.myReportsTitle,
    decoration: TextDecoration.underline,
    height: 20 / 14,
  );

  // --- maintenance personnel app (Objective 5) ---

  /// "Good morning, Marcus Wright"; page titles ("Tasks", "My Work
  /// Orders").
  static TextStyle get personnelGreeting => const TextStyle(
    fontFamily: _ui,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 28 / 20,
  );

  /// "Ready to tackle today's maintenance?", and other lines under a
  /// title.
  static TextStyle get personnelSubtitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.personnelBody,
    height: 20 / 14,
  );

  /// "Today's To-Do", "My Work Orders".
  static TextStyle get personnelSection => const TextStyle(
    fontFamily: _ui,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 24 / 18,
  );

  /// A stat tile's name.
  static TextStyle get personnelTileLabel => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.personnelTitle,
    height: 17 / 13,
  );

  /// A stat tile's number.
  static TextStyle get personnelTileValue => const TextStyle(
    fontFamily: _ui,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 36 / 30,
  );

  /// A card's title: a task, a work order.
  static TextStyle get personnelCardTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.personnelTitle,
    height: 22 / 16,
  );

  /// A card's body text.
  static TextStyle get personnelCardBody => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.personnelBody,
    height: 19 / 14,
  );

  /// Small capitals: chips, labels ("DAMAGE DESCRIPTION").
  static TextStyle get personnelChip => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelChipText,
    letterSpacing: 0.4,
    height: 15 / 12,
  );

  /// A work order's number ("WO-…"), on cards.
  static TextStyle get personnelWorkOrderId => const TextStyle(
    fontFamily: _mono,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.personnelBody,
    letterSpacing: 0.4,
    height: 17 / 13,
  );

  // --- Inventory Management (Objective 6, Figma 200:4032 / Figure 15) ---

  /// "Total Stock Value", "Tool ID": the captions and column headings.
  static TextStyle get inventoryCaption => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.inventoryLabel,
    letterSpacing: 0.6,
    height: 1,
  );

  /// A stat card's number.
  static TextStyle get inventoryStatValue => TextStyle(
    fontFamily: _ui,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.32,
    height: 40 / 32,
  );

  /// The line under a stat card's number.
  static TextStyle get inventoryStatNote => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.inventoryLabel,
    height: 17 / 13,
  );

  /// "Consumable Materials", "Tool Assets & Tracking".
  static TextStyle get inventorySection => TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.inventoryHeading,
    height: 31.2 / 24,
  );

  /// A material card's name.
  static TextStyle get inventoryCardName => TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  /// A material card's quantity.
  static TextStyle get inventoryQuantity => TextStyle(
    fontFamily: _ui,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.inventoryHeading,
    height: 31.2 / 24,
  );

  /// "units", after the quantity.
  static TextStyle get inventoryUnit => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.inventoryLabel,
    height: 17 / 13,
  );

  /// "IN STOCK", "BORROWED", "ORDER".
  static TextStyle get inventoryBadge => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
    letterSpacing: 0.5,
  );

  /// A table cell.
  static TextStyle get inventoryCell => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  /// The Tool ID cell, and "Check In".
  static TextStyle get inventoryCellStrong => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  /// "Scan QR", "Add New Tool", "Check Out".
  static TextStyle get inventoryButton => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1,
  );

  /// "Search materials...", "Category: All".
  static TextStyle get inventoryControl => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  // --- console Notifications (Objective 7.A, Figma 202:5608) ---

  /// "Mark All as Read".
  static TextStyle get notificationAction => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1,
  );

  /// The filter pills: "All", "Unread", "Reports", "System".
  static TextStyle get notificationFilter => const TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 20 / 14,
  );

  /// "FILTER BY DATE".
  static TextStyle get notificationFilterLabel => TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 1,
    letterSpacing: 0.6,
  );

  /// The date range in the filter bar.
  static TextStyle get notificationDateRange => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.notificationBody,
    height: 20 / 14,
  );

  /// A notice's title; navy while unread.
  static TextStyle get notificationTitle => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );

  /// "2 hours ago".
  static TextStyle get notificationTime => const TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 17 / 13,
  );

  /// A notice's words. The record number in it is bold.
  static TextStyle get notificationBody => const TextStyle(
    fontFamily: _ui,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );

  /// "HIGH PRIORITY", "UNREAD".
  static TextStyle get notificationTag => const TextStyle(
    fontFamily: _ui,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );

  /// "View Older Notifications".
  static TextStyle get notificationOlder => TextStyle(
    fontFamily: _ui,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 20 / 14,
  );
}
