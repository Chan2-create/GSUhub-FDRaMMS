import 'package:flutter/material.dart';

import '../theme/web_look.dart';
import 'app_colors.dart';
import 'app_typography.dart';

/// The older named text styles, each now one of the type scale's ten
/// ([AppType]) in its own colour (redesign, 2026-12-05). New code uses
/// [AppType] directly; these names stay where a screen still uses them.
///
/// Kept as drawn: the admin sign-in page's (Figure 13) and the sidebar's,
/// the groupmates' designs, and the bottom bar's label, as the bars stay as
/// they are.
/// Where the web console's redesign and the phone apps' design system
/// disagree, a style gives each its own ([WebLook]; 2026-12-05).
abstract final class AppTextStyles {
  // The web console's families (2026-12-04): Plus Jakarta Sans for the UI,
  // Roboto Mono for identifiers. The phone apps keep Poppins and the type
  // scale ([AppType]). Where the two designs disagree a style asks
  // [WebLook] which to give.
  static const String _webDisplay = 'PlusJakartaSans';
  static const String _webUi = 'PlusJakartaSans';
  static const String _webMono = 'Roboto Mono';

  static const String _display = 'Poppins';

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
  static TextStyle get loginFieldPlaceholder =>
      WebLook.on ? _webLoginFieldPlaceholder : _phoneLoginFieldPlaceholder;

  static TextStyle get _phoneLoginFieldPlaceholder => TextStyle(
    fontFamily: _display,
    fontSize: 15,
    fontWeight: FontWeight.w300,
    color: AppColors.textPlaceholder,
  );
  static TextStyle get _webLoginFieldPlaceholder => TextStyle(
    fontFamily: _webDisplay,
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
  static TextStyle get captionUpper =>
      WebLook.on ? _webCaptionUpper : _phoneCaptionUpper;

  // --- dashboard (Public Sans) ---

  /// "TOTAL" under the donut centre, and other small uppercase captions.
  static TextStyle get _phoneCaptionUpper =>
      AppType.bodySmall.copyWith(color: AppColors.textFaint);
  static TextStyle get _webCaptionUpper => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textFaint,
    height: 1.5,
  );
  static TextStyle get legendLabel =>
      WebLook.on ? _webLegendLabel : _phoneLegendLabel;

  static TextStyle get _phoneLegendLabel =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webLegendLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 17 / 13,
  );
  static TextStyle get statusChip =>
      WebLook.on ? _webStatusChip : _phoneStatusChip;

  /// Status chip text.
  static TextStyle get _phoneStatusChip => AppType.uncoloured(AppType.caps);
  static TextStyle get _webStatusChip => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );
  static TextStyle get buttonLabel =>
      WebLook.on ? _webButtonLabel : _phoneButtonLabel;

  // --- top bar (Public Sans) ---

  static TextStyle get _phoneButtonLabel => AppType.uncoloured(AppType.label);
  static TextStyle get _webButtonLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
  );
  static TextStyle get activityTitle =>
      WebLook.on ? _webActivityTitle : _phoneActivityTitle;

  // --- activity feed (Public Sans) ---

  static TextStyle get _phoneActivityTitle =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webActivityTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );
  static TextStyle get legendKeyUpper =>
      WebLook.on ? _webLegendKeyUpper : _phoneLegendKeyUpper;

  // --- bar chart (Public Sans) ---

  /// Chart legend keys: "CURRENT MONTH" / "PREVIOUS MONTH".
  static TextStyle get _phoneLegendKeyUpper =>
      AppType.caps.copyWith(color: AppColors.textFaint);
  static TextStyle get _webLegendKeyUpper => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
    height: 1.5,
  );
  static TextStyle get pageTitle =>
      WebLook.on ? _webPageTitle : _phonePageTitle;

  // --- Objective 2.B: management screens (Public Sans) ---
  // The Work Order frame (202:5355) is set in Hanken Grotesk, Inter and
  // JetBrains Mono — an older design generation. Its text is mapped onto
  // the families already bundled (Public Sans, Roboto Mono), as 2.A did
  // with Liberation Mono, rather than shipping three more typefaces for one
  // screen.

  /// Page heading: "Damage Reports", "Task Assignment",
  /// "Work Order Management".
  static TextStyle get _phonePageTitle =>
      AppType.display.copyWith(color: AppColors.primary);
  static TextStyle get _webPageTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: -0.32,
    height: 40 / 32,
  );
  static TextStyle get pageSubtitle =>
      WebLook.on ? _webPageSubtitle : _phonePageSubtitle;

  static TextStyle get _phonePageSubtitle =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webPageSubtitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 24 / 16,
  );
  static TextStyle get bodyText => WebLook.on ? _webBodyText : _phoneBodyText;

  /// Body copy inside the Damage Reports panels.
  static TextStyle get _phoneBodyText =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webBodyText => pageSubtitle;
  static TextStyle get filterLabel =>
      WebLook.on ? _webFilterLabel : _phoneFilterLabel;

  /// "Filters:" and similar small bold labels.
  static TextStyle get _phoneFilterLabel =>
      AppType.caps.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webFilterLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
  );
  static TextStyle get inputText =>
      WebLook.on ? _webInputText : _phoneInputText;

  /// Compact input text on the work-order filter bar.
  static TextStyle get _phoneInputText =>
      AppType.bodySmall.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webInputText => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 19 / 13,
  );
  static TextStyle get linkText => WebLook.on ? _webLinkText : _phoneLinkText;

  /// "Clear all filters", "View All Personnel".
  static TextStyle get _phoneLinkText =>
      AppType.body.copyWith(color: AppColors.primary);
  static TextStyle get _webLinkText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 20 / 14,
  );
  static TextStyle get panelHeading =>
      WebLook.on ? _webPanelHeading : _phonePanelHeading;

  /// Panel heading in the design's blue: "Campus View".
  static TextStyle get _phonePanelHeading =>
      AppType.bodyLarge.copyWith(color: AppColors.primary);
  static TextStyle get _webPanelHeading => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 24 / 16,
  );
  static TextStyle get ctaLabel => WebLook.on ? _webCtaLabel : _phoneCtaLabel;

  /// Large primary button labels: "Create Report", "Report New Damage".
  static TextStyle get _phoneCtaLabel => AppType.uncoloured(AppType.subtitle);
  static TextStyle get _webCtaLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );
  static TextStyle get sectionOverline =>
      WebLook.on ? _webSectionOverline : _phoneSectionOverline;

  /// "UNASSIGNED REPORTS".
  static TextStyle get _phoneSectionOverline =>
      AppType.bodyLarge.copyWith(color: AppColors.textMuted);
  static TextStyle get _webSectionOverline => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 24 / 16,
  );
  static TextStyle get badgeText =>
      WebLook.on ? _webBadgeText : _phoneBadgeText;

  /// Small bold pill text: "4 PENDING", category chips.
  static TextStyle get _phoneBadgeText => AppType.uncoloured(AppType.caps);
  static TextStyle get _webBadgeText => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );
  static TextStyle get queueCardId =>
      WebLook.on ? _webQueueCardId : _phoneQueueCardId;

  /// Report number on an assignment queue card.
  static TextStyle get _phoneQueueCardId =>
      AppType.label.copyWith(color: AppColors.textFaint);
  static TextStyle get _webQueueCardId => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
    height: 17 / 13,
  );
  static TextStyle get metaText => WebLook.on ? _webMetaText : _phoneMetaText;

  /// Location lines and other secondary metadata.
  static TextStyle get _phoneMetaText =>
      AppType.body.copyWith(color: AppColors.textMuted);
  static TextStyle get _webMetaText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 20 / 14,
  );
  static TextStyle get panelHeaderCell =>
      WebLook.on ? _webPanelHeaderCell : _phonePanelHeaderCell;

  /// Personnel table column headers.
  static TextStyle get _phonePanelHeaderCell =>
      AppType.subtitle.copyWith(color: AppColors.textFaint);
  static TextStyle get _webPanelHeaderCell => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textFaint,
  );
  static TextStyle get avatarInitials =>
      WebLook.on ? _webAvatarInitials : _phoneAvatarInitials;

  /// Initials inside an avatar tile.
  static TextStyle get _phoneAvatarInitials =>
      AppType.subtitle.copyWith(color: AppColors.primary);
  static TextStyle get _webAvatarInitials => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
  );
  static TextStyle get presenceLabel =>
      WebLook.on ? _webPresenceLabel : _phonePresenceLabel;

  /// ACTIVE / INACTIVE beside the presence dot.
  static TextStyle get _phonePresenceLabel => AppType.uncoloured(AppType.label);
  static TextStyle get _webPresenceLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );
  static TextStyle get outlineButtonSmall =>
      WebLook.on ? _webOutlineButtonSmall : _phoneOutlineButtonSmall;

  static TextStyle get _phoneOutlineButtonSmall =>
      AppType.uncoloured(AppType.bodySmall);
  static TextStyle get _webOutlineButtonSmall => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 17 / 13,
  );
  static TextStyle get kanbanCount =>
      WebLook.on ? _webKanbanCount : _phoneKanbanCount;

  static TextStyle get _phoneKanbanCount => AppType.uncoloured(AppType.mono);
  static TextStyle get _webKanbanCount => const TextStyle(
    fontFamily: _webMono,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 19 / 13,
  );
  static TextStyle get workOrderId =>
      WebLook.on ? _webWorkOrderId : _phoneWorkOrderId;

  /// Work-order number on a Kanban card.
  static TextStyle get _phoneWorkOrderId =>
      AppType.mono.copyWith(color: AppColors.primary);
  static TextStyle get _webWorkOrderId => TextStyle(
    fontFamily: _webMono,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 17.5 / 12,
  );
  static TextStyle get workOrderMeta =>
      WebLook.on ? _webWorkOrderMeta : _phoneWorkOrderMeta;

  static TextStyle get _phoneWorkOrderMeta =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webWorkOrderMeta => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 19 / 13,
  );
  static TextStyle get fieldValue =>
      WebLook.on ? _webFieldValue : _phoneFieldValue;

  static TextStyle get _phoneFieldValue =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webFieldValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );
  static TextStyle get metricLabel =>
      WebLook.on ? _webMetricLabel : _phoneMetricLabel;

  // --- Objective 2.C: personnel (200:4316) ---

  /// "TOTAL STAFF" and siblings — sentence-size, not the dashboard caps.
  static TextStyle get _phoneMetricLabel =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webMetricLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 24 / 16,
  );
  static TextStyle get staffTableHeader =>
      WebLook.on ? _webStaffTableHeader : _phoneStaffTableHeader;

  /// Personnel table headers — the design sets them at body size.
  static TextStyle get _phoneStaffTableHeader =>
      AppType.subtitle.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webStaffTableHeader => tableHeader;
  static TextStyle get staffId => WebLook.on ? _webStaffId : _phoneStaffId;

  static TextStyle get _phoneStaffId =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webStaffId => tableCellCaption.copyWith(
    color: AppColors.textSecondary,
    fontWeight: FontWeight.w500,
  );
  static TextStyle get categoryChip =>
      WebLook.on ? _webCategoryChip : _phoneCategoryChip;

  /// Category pill text; colour comes from the category palette.
  static TextStyle get _phoneCategoryChip => AppType.uncoloured(AppType.caps);
  static TextStyle get _webCategoryChip => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    height: 13 / 13,
  );
  static TextStyle get staffStatus =>
      WebLook.on ? _webStaffStatus : _phoneStaffStatus;

  static TextStyle get _phoneStaffStatus =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webStaffStatus => tableCell.copyWith(
    color: AppColors.textPrimary,
    fontWeight: FontWeight.w600,
  );
  static TextStyle get staffTaskCount =>
      WebLook.on ? _webStaffTaskCount : _phoneStaffTaskCount;

  static TextStyle get _phoneStaffTaskCount =>
      AppType.subtitle.copyWith(color: AppColors.primary);
  static TextStyle get _webStaffTaskCount =>
      tableCellStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  static TextStyle get assignTaskLabel =>
      AppType.bodySmall.copyWith(color: AppColors.ctaAmberForeground);
  static TextStyle get kpiLabel => WebLook.on ? _webKpiLabel : _phoneKpiLabel;

  // --- Objective 2.C: analytics (61:5086) ---

  static TextStyle get _phoneKpiLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);
  static TextStyle get _webKpiLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    letterSpacing: 0.6,
    height: 13 / 13,
  );
  static TextStyle get chartTitle =>
      WebLook.on ? _webChartTitle : _phoneChartTitle;

  static TextStyle get _phoneChartTitle =>
      AppType.title.copyWith(color: AppColors.primary);
  static TextStyle get _webChartTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 28.8 / 18,
  );
  static TextStyle get chartAxisLabel =>
      WebLook.on ? _webChartAxisLabel : _phoneChartAxisLabel;

  /// Month labels under the charts; the current month is darkened.
  static TextStyle get _phoneChartAxisLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);
  static TextStyle get _webChartAxisLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 17 / 12,
  );
  static TextStyle get barRowLabel =>
      WebLook.on ? _webBarRowLabel : _phoneBarRowLabel;

  /// "MAIN BUILDING" and its count in Reports by Building.
  static TextStyle get _phoneBarRowLabel =>
      AppType.label.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webBarRowLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    height: 17 / 13,
  );
  static TextStyle get chartBadge =>
      WebLook.on ? _webChartBadge : _phoneChartBadge;

  /// "-72% Improvement" badge on the resolution-time chart.
  static TextStyle get _phoneChartBadge => AppType.uncoloured(AppType.caps);
  static TextStyle get _webChartBadge => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );
  static TextStyle get issueCell =>
      WebLook.on ? _webIssueCell : _phoneIssueCell;

  static TextStyle get _phoneIssueCell =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webIssueCell => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );
  static TextStyle get viewReportLink =>
      WebLook.on ? _webViewReportLink : _phoneViewReportLink;

  static TextStyle get _phoneViewReportLink =>
      AppType.caps.copyWith(color: AppColors.primary);
  static TextStyle get _webViewReportLink => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: 1.4,
    height: 20 / 14,
  );
  static TextStyle get rangeSelect =>
      WebLook.on ? _webRangeSelect : _phoneRangeSelect;

  /// The top bar range selector on the Analytics page.
  static TextStyle get _phoneRangeSelect =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webRangeSelect => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );
  static TextStyle get tabActive =>
      WebLook.on ? _webTabActive : _phoneTabActive;

  // --- Objective 2.C: user accounts (89:4626) ---

  static TextStyle get _phoneTabActive =>
      AppType.label.copyWith(color: AppColors.primary);
  static TextStyle get _webTabActive => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 1,
  );
  static TextStyle get accountsControlText =>
      WebLook.on ? _webAccountsControlText : _phoneAccountsControlText;

  static TextStyle get _phoneAccountsControlText =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webAccountsControlText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );
  static TextStyle get accountsButton =>
      WebLook.on ? _webAccountsButton : _phoneAccountsButton;

  static TextStyle get _phoneAccountsButton =>
      AppType.label.copyWith(color: AppColors.textOnDark);
  static TextStyle get _webAccountsButton => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
    height: 1,
  );
  static TextStyle get accountsHeader =>
      WebLook.on ? _webAccountsHeader : _phoneAccountsHeader;

  static TextStyle get _phoneAccountsHeader =>
      AppType.caps.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webAccountsHeader => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
    height: 13 / 13,
  );
  static TextStyle get accountCell =>
      WebLook.on ? _webAccountCell : _phoneAccountCell;

  static TextStyle get _phoneAccountCell =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webAccountCell => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );
  static TextStyle get roleChip => WebLook.on ? _webRoleChip : _phoneRoleChip;

  /// Role pill and ACTIVE/INACTIVE text; colour comes from the role.
  static TextStyle get _phoneRoleChip => AppType.uncoloured(AppType.caps);
  static TextStyle get _webRoleChip => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    height: 14 / 12,
  );
  static TextStyle get legendTitle =>
      WebLook.on ? _webLegendTitle : _phoneLegendTitle;

  static TextStyle get _phoneLegendTitle =>
      AppType.caps.copyWith(color: AppColors.textSecondary);
  static TextStyle get _webLegendTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.6,
    height: 13 / 13,
  );
  static TextStyle get legendItem =>
      WebLook.on ? _webLegendItem : _phoneLegendItem;

  static TextStyle get _phoneLegendItem =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webLegendItem => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );
  static TextStyle get mobileScreenTitle =>
      WebLook.on ? _webMobileScreenTitle : _phoneMobileScreenTitle;

  // --- faculty and staff app: Report Damage (Figma 165:137, 3.C) ---

  /// "Report Damage".
  static TextStyle get _phoneMobileScreenTitle =>
      AppType.title.copyWith(color: AppColors.textStrong);
  static TextStyle get _webMobileScreenTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textStrong,
    letterSpacing: -0.45,
    height: 28 / 18,
  );
  static TextStyle get formLabel =>
      WebLook.on ? _webFormLabel : _phoneFormLabel;

  /// "FACILITY / ISSUE TITLE", "BUILDING" — the colour depends on the card
  /// behind it (white on navy, black on gold).
  static TextStyle get _phoneFormLabel => AppType.uncoloured(AppType.caps);
  static TextStyle get _webFormLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    height: 17 / 13,
  );
  static TextStyle get formTitleInput =>
      WebLook.on ? _webFormTitleInput : _phoneFormTitleInput;

  /// Typed text in the title box. White: the box is gold-tinted over navy.
  static TextStyle get _phoneFormTitleInput =>
      AppType.bodyLarge.copyWith(color: AppColors.textOnDark);
  static TextStyle get _webFormTitleInput => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
  );
  static TextStyle get formTitlePlaceholder =>
      WebLook.on ? _webFormTitlePlaceholder : _phoneFormTitlePlaceholder;

  static TextStyle get _phoneFormTitlePlaceholder =>
      AppType.bodyLarge.copyWith(color: AppColors.formPlaceholder);
  static TextStyle get _webFormTitlePlaceholder => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.formPlaceholder,
  );
  static TextStyle get formTextArea =>
      WebLook.on ? _webFormTextArea : _phoneFormTextArea;

  /// The description box, and its placeholder in [formPlaceholder].
  static TextStyle get _phoneFormTextArea =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webFormTextArea => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );
  static TextStyle get dropZonePrompt =>
      WebLook.on ? _webDropZonePrompt : _phoneDropZonePrompt;

  /// "Tap to take photo or upload from gallery".
  static TextStyle get _phoneDropZonePrompt =>
      AppType.body.copyWith(color: AppColors.textStrong);
  static TextStyle get _webDropZonePrompt => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textStrong,
    height: 20 / 14,
  );
  static TextStyle get gpsLabel => WebLook.on ? _webGpsLabel : _phoneGpsLabel;

  /// "GPS LOCATION".
  static TextStyle get _phoneGpsLabel =>
      AppType.caps.copyWith(color: Colors.black);
  static TextStyle get _webGpsLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Colors.black,
    letterSpacing: 1.2,
    height: 17 / 13,
  );
  static TextStyle get autoCaptureLabel =>
      WebLook.on ? _webAutoCaptureLabel : _phoneAutoCaptureLabel;

  /// "AUTO-CAPTURE".
  static TextStyle get _phoneAutoCaptureLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);
  static TextStyle get _webAutoCaptureLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 17 / 12,
  );
  static TextStyle get coordinates =>
      WebLook.on ? _webCoordinates : _phoneCoordinates;

  /// "Lat: 7.2048, Long: 126.5354", and the geo-tag's status lines.
  static TextStyle get _phoneCoordinates =>
      AppType.body.copyWith(color: AppColors.iconMuted);
  static TextStyle get _webCoordinates => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 20 / 14,
  );
  static TextStyle get mapLink => WebLook.on ? _webMapLink : _phoneMapLink;

  /// "Tap to adjust location on map".
  static TextStyle get _phoneMapLink => AppType.body.copyWith(
    color: Colors.black,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.mapLinkUnderline,
  );
  static TextStyle get _webMapLink => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    height: 20 / 14,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.mapLinkUnderline,
  );
  static TextStyle get submitLabel =>
      WebLook.on ? _webSubmitLabel : _phoneSubmitLabel;

  /// "Submit Report".
  static TextStyle get _phoneSubmitLabel =>
      AppType.subtitle.copyWith(color: AppColors.textOnDark);
  static TextStyle get _webSubmitLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textOnDark,
    height: 24 / 18,
  );
  static TextStyle get formError =>
      WebLook.on ? _webFormError : _phoneFormError;

  /// A validation message under a form field; the colour depends on the
  /// card behind it.
  static TextStyle get _phoneFormError => AppType.uncoloured(AppType.bodySmall);
  static TextStyle get _webFormError => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 17 / 13,
  );
  static TextStyle get authUniversity =>
      WebLook.on ? _webAuthUniversity : _phoneAuthUniversity;

  // --- faculty and staff app: sign-in and sign-up (193:310, 194:455, 3.A) ---
  //
  // Sizes from the frames' text boxes; the families are an assumption until
  // the design context can be read again (the MCP quota was spent). The
  // frames are HTML imports in a grotesque face, and Public Sans is the
  // closest family the app bundles.

  /// "DAVAO ORIENTAL STATE UNIVERSITY".
  static TextStyle get _phoneAuthUniversity =>
      AppType.caps.copyWith(color: AppColors.authUniversity);
  static TextStyle get _webAuthUniversity => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.authUniversity,
    letterSpacing: 2.4,
    height: 17 / 13,
  );
  static TextStyle get authWelcome =>
      WebLook.on ? _webAuthWelcome : _phoneAuthWelcome;

  /// "Welcome back".
  static TextStyle get _phoneAuthWelcome =>
      AppType.display.copyWith(color: AppColors.authHeading);
  static TextStyle get _webAuthWelcome => const TextStyle(
    fontFamily: _webUi,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.authHeading,
    height: 36 / 30,
  );
  static TextStyle get authSubtitle =>
      WebLook.on ? _webAuthSubtitle : _phoneAuthSubtitle;

  /// "Please enter your credentials to access the system."
  static TextStyle get _phoneAuthSubtitle =>
      AppType.bodyLarge.copyWith(color: AppColors.authSubtitle);
  static TextStyle get _webAuthSubtitle => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.authSubtitle,
    height: 24 / 16,
  );
  static TextStyle get authLabel =>
      WebLook.on ? _webAuthLabel : _phoneAuthLabel;

  /// "Email", "Password" on the sign-in card.
  static TextStyle get _phoneAuthLabel =>
      AppType.label.copyWith(color: AppColors.authHeading);
  static TextStyle get _webAuthLabel => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.authHeading,
    height: 20 / 14,
  );
  static TextStyle get authInput =>
      WebLook.on ? _webAuthInput : _phoneAuthInput;

  /// Typed text in any sign-in or sign-up box.
  static TextStyle get _phoneAuthInput =>
      AppType.bodyLarge.copyWith(color: AppColors.authHeading);
  static TextStyle get _webAuthInput => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.authHeading,
    height: 21 / 16,
  );
  static TextStyle get authButton =>
      WebLook.on ? _webAuthButton : _phoneAuthButton;

  /// LOGIN TO DASHBOARD, CREATE ACCOUNT, REGISTER.
  static TextStyle get _phoneAuthButton =>
      AppType.label.copyWith(color: Colors.white);
  static TextStyle get _webAuthButton => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 1.4,
    height: 20 / 14,
  );
  static TextStyle get authFooter =>
      WebLook.on ? _webAuthFooter : _phoneAuthFooter;

  /// The footer line under both cards.
  static TextStyle get _phoneAuthFooter =>
      AppType.bodySmall.copyWith(color: AppColors.authFooter);
  static TextStyle get _webAuthFooter => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.authFooter,
    height: 17 / 13,
  );
  static TextStyle get signUpTitle =>
      WebLook.on ? _webSignUpTitle : _phoneSignUpTitle;

  /// "Create Account".
  static TextStyle get _phoneSignUpTitle =>
      AppType.headline.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webSignUpTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 32 / 24,
  );
  static TextStyle get signUpText =>
      WebLook.on ? _webSignUpText : _phoneSignUpText;

  /// "Create An Account and Report", and "Already have an account?".
  static TextStyle get _phoneSignUpText =>
      AppType.body.copyWith(color: AppColors.warmText);
  static TextStyle get _webSignUpText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 20 / 14,
  );
  static TextStyle get signUpLabel =>
      WebLook.on ? _webSignUpLabel : _phoneSignUpLabel;

  /// "FULL NAME", "EMAIL" — upper case in the design.
  static TextStyle get _phoneSignUpLabel =>
      AppType.caps.copyWith(color: AppColors.warmText);
  static TextStyle get _webSignUpLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.warmText,
    letterSpacing: 1.2,
    height: 19 / 13,
  );
  static TextStyle get signUpLink =>
      WebLook.on ? _webSignUpLink : _phoneSignUpLink;

  /// "Login" after "Already have an account?".
  static TextStyle get _phoneSignUpLink =>
      AppType.label.copyWith(color: AppColors.linkIndigo);
  static TextStyle get _webSignUpLink => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.linkIndigo,
    height: 20 / 14,
  );
  static TextStyle get signUpFooter =>
      WebLook.on ? _webSignUpFooter : _phoneSignUpFooter;

  /// "© 2026 GSUHUB. EXCELLENCE, INNOVATION, AND INCLUSION."
  static TextStyle get _phoneSignUpFooter =>
      AppType.bodySmall.copyWith(color: AppColors.signUpFooter);
  static TextStyle get _webSignUpFooter => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.signUpFooter,
    letterSpacing: 1.6,
    height: 19 / 13,
  );
  static TextStyle get requestorChip =>
      WebLook.on ? _webRequestorChip : _phoneRequestorChip;

  // --- faculty and staff app: home, My Reports, bottom bar (3.A) ---
  //
  // Poppins, as the rendered frames read; sizes from their text boxes.

  /// The home screen's category and progress pills ("Electrical",
  /// "Pending"). Colour comes from the pill.
  static TextStyle get _phoneRequestorChip => AppType.uncoloured(AppType.caps);
  static TextStyle get _webRequestorChip => const TextStyle(
    fontFamily: _webDisplay,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 16 / 11,
  );
  static TextStyle get requestorChipLarge =>
      WebLook.on ? _webRequestorChipLarge : _phoneRequestorChipLarge;

  /// My Reports' progress pill. Colour comes from the pill.
  static TextStyle get _phoneRequestorChipLarge =>
      AppType.uncoloured(AppType.label);
  static TextStyle get _webRequestorChipLarge => const TextStyle(
    fontFamily: _webDisplay,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 24 / 14,
  );
  static TextStyle get myReportsCategory =>
      WebLook.on ? _webMyReportsCategory : _phoneMyReportsCategory;

  /// My Reports' category pill.
  static TextStyle get _phoneMyReportsCategory =>
      AppType.body.copyWith(color: AppColors.warmText);
  static TextStyle get _webMyReportsCategory => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 24 / 14,
  );
  static TextStyle get myReportsTitle =>
      WebLook.on ? _webMyReportsTitle : _phoneMyReportsTitle;

  /// "Reports", the tab title beside the back arrow.
  static TextStyle get _phoneMyReportsTitle =>
      AppType.title.copyWith(color: AppColors.myReportsTitle);
  static TextStyle get _webMyReportsTitle => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    color: AppColors.myReportsTitle,
    height: 28 / 20,
  );
  static TextStyle get myReportsSearch =>
      WebLook.on ? _webMyReportsSearch : _phoneMyReportsSearch;

  /// The search box, typed and placeholder.
  static TextStyle get _phoneMyReportsSearch =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webMyReportsSearch => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 24 / 15,
  );
  static TextStyle get myReportsFilter =>
      WebLook.on ? _webMyReportsFilter : _phoneMyReportsFilter;

  /// "All", "Pending" — colour comes from the filter.
  static TextStyle get _phoneMyReportsFilter =>
      AppType.uncoloured(AppType.bodyLarge);
  static TextStyle get _webMyReportsFilter => const TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 24 / 15,
  );
  static TextStyle get myReportsLocation =>
      WebLook.on ? _webMyReportsLocation : _phoneMyReportsLocation;

  /// "Science Lab, Room 204" on a report card.
  static TextStyle get _phoneMyReportsLocation =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webMyReportsLocation => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.warmHeading,
    height: 24 / 15,
  );
  static TextStyle get myReportsSubmitted =>
      WebLook.on ? _webMyReportsSubmitted : _phoneMyReportsSubmitted;

  /// "Submitted: Oct 24, 2023".
  static TextStyle get _phoneMyReportsSubmitted =>
      AppType.body.copyWith(color: AppColors.warmMuted);
  static TextStyle get _webMyReportsSubmitted => TextStyle(
    fontFamily: _webDisplay,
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
  static TextStyle get placeholderBody =>
      WebLook.on ? _webPlaceholderBody : _phonePlaceholderBody;

  static TextStyle get _phonePlaceholderBody =>
      AppType.body.copyWith(color: AppColors.homeTextMuted);
  static TextStyle get _webPlaceholderBody => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.homeTextMuted,
    height: 20 / 14,
  );
  static TextStyle get trackingNumber =>
      WebLook.on ? _webTrackingNumber : _phoneTrackingNumber;

  // --- faculty and staff app: report detail and timeline (Figma 169:1355,
  // Objective 3.B). Public Sans, like the report form the frame was built
  // from. ---

  /// The report number at the top, in gold.
  static TextStyle get _phoneTrackingNumber =>
      AppType.headline.copyWith(color: AppColors.accentGold);
  static TextStyle get _webTrackingNumber => const TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.accentGold,
    height: 32 / 24,
  );
  static TextStyle get trackingStatus =>
      WebLook.on ? _webTrackingStatus : _phoneTrackingStatus;

  /// "In Progress" in the navy status pill.
  static TextStyle get _phoneTrackingStatus =>
      AppType.subtitle.copyWith(color: Colors.white);
  static TextStyle get _webTrackingStatus => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 24 / 16,
  );
  static TextStyle get trackingStep =>
      WebLook.on ? _webTrackingStep : _phoneTrackingStep;

  /// "Submitted", "Active", "Finished" under the progress steps; the
  /// current one is bold and gold.
  static TextStyle get _phoneTrackingStep =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);
  static TextStyle get _webTrackingStep => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 17 / 12,
  );
  static TextStyle get trackingCardLabel =>
      WebLook.on ? _webTrackingCardLabel : _phoneTrackingCardLabel;

  /// "Linked Report", "Assigned Maintenance Personnel".
  static TextStyle get _phoneTrackingCardLabel =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);
  static TextStyle get _webTrackingCardLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.warmText,
    height: 17 / 13,
  );
  static TextStyle get trackingTitle =>
      WebLook.on ? _webTrackingTitle : _phoneTrackingTitle;

  /// The report's title in its card.
  static TextStyle get _phoneTrackingTitle =>
      AppType.title.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webTrackingTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );
  static TextStyle get trackingBody =>
      WebLook.on ? _webTrackingBody : _phoneTrackingBody;

  /// The building and the room under the title, and timeline entries.
  static TextStyle get _phoneTrackingBody =>
      AppType.body.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webTrackingBody => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );
  static TextStyle get trackingCategory =>
      WebLook.on ? _webTrackingCategory : _phoneTrackingCategory;

  /// The confirmed damage type, navy on sand.
  static TextStyle get _phoneTrackingCategory =>
      AppType.bodyLarge.copyWith(color: AppColors.primary);
  static TextStyle get _webTrackingCategory => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.primary,
    height: 24 / 16,
  );
  static TextStyle get trackingBadge =>
      WebLook.on ? _webTrackingBadge : _phoneTrackingBadge;

  /// "HIGH PRIORITY", and the trade under the personnel's name.
  static TextStyle get _phoneTrackingBadge =>
      AppType.caps.copyWith(color: Colors.white);
  static TextStyle get _webTrackingBadge => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.5,
    height: 17 / 12,
  );
  static TextStyle get trackingPersonName =>
      WebLook.on ? _webTrackingPersonName : _phoneTrackingPersonName;

  /// The assigned personnel's name.
  static TextStyle get _phoneTrackingPersonName =>
      AppType.subtitle.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webTrackingPersonName => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 24 / 16,
  );
  static TextStyle get trackingMeta =>
      WebLook.on ? _webTrackingMeta : _phoneTrackingMeta;

  /// "Assigned May 24".
  static TextStyle get _phoneTrackingMeta =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);
  static TextStyle get _webTrackingMeta => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 17 / 12,
  );
  static TextStyle get trackingSectionTitle =>
      WebLook.on ? _webTrackingSectionTitle : _phoneTrackingSectionTitle;

  /// "Updates Timeline".
  static TextStyle get _phoneTrackingSectionTitle =>
      AppType.title.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webTrackingSectionTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );
  static TextStyle get trackingWhen =>
      WebLook.on ? _webTrackingWhen : _phoneTrackingWhen;

  /// "Today, 09:45 AM" above a timeline entry.
  static TextStyle get _phoneTrackingWhen =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);
  static TextStyle get _webTrackingWhen => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.warmText,
    height: 17 / 12,
  );
  static TextStyle get trackingNoteLabel =>
      WebLook.on ? _webTrackingNoteLabel : _phoneTrackingNoteLabel;

  /// "ADMIN FOLLOW-UP" — the label on a note from GSU.
  static TextStyle get _phoneTrackingNoteLabel =>
      AppType.bodyLarge.copyWith(color: AppColors.trackingAccentText);
  static TextStyle get _webTrackingNoteLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.trackingAccentText,
    letterSpacing: 0.6,
    height: 24 / 15,
  );
  static TextStyle get trackingNote =>
      WebLook.on ? _webTrackingNote : _phoneTrackingNote;

  /// The quoted note itself.
  static TextStyle get _phoneTrackingNote => AppType.body.copyWith(
    color: AppColors.warmHeading,
    fontStyle: FontStyle.italic,
  );
  static TextStyle get _webTrackingNote => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.italic,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );
  static TextStyle get trackingAction =>
      WebLook.on ? _webTrackingAction : _phoneTrackingAction;

  /// "Rate this Service".
  static TextStyle get _phoneTrackingAction =>
      AppType.subtitle.copyWith(color: Colors.white);
  static TextStyle get _webTrackingAction => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 24 / 16,
  );
  static TextStyle get alertsSection =>
      WebLook.on ? _webAlertsSection : _phoneAlertsSection;

  // --- faculty and staff app: Notifications (Figma 169:1459, 3.B) ---

  /// "Today", "Earlier".
  static TextStyle get _phoneAlertsSection =>
      AppType.subtitle.copyWith(color: AppColors.warmMuted);
  static TextStyle get _webAlertsSection => TextStyle(
    fontFamily: _webUi,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.warmMuted,
    height: 20 / 15,
  );
  static TextStyle get alertsUnread =>
      WebLook.on ? _webAlertsUnread : _phoneAlertsUnread;

  /// An unread notice: bold and dark.
  static TextStyle get _phoneAlertsUnread =>
      AppType.subtitle.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webAlertsUnread => TextStyle(
    fontFamily: _webUi,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.warmHeading,
    height: 20 / 15,
  );
  static TextStyle get alertsRead =>
      WebLook.on ? _webAlertsRead : _phoneAlertsRead;

  /// A read notice: regular and softer.
  static TextStyle get _phoneAlertsRead =>
      AppType.bodyLarge.copyWith(color: AppColors.warmText);
  static TextStyle get _webAlertsRead => TextStyle(
    fontFamily: _webUi,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.warmText,
    height: 20 / 15,
  );
  static TextStyle get alertsTime =>
      WebLook.on ? _webAlertsTime : _phoneAlertsTime;

  /// "2 minutes ago", "Oct 24, 10:15 AM".
  static TextStyle get _phoneAlertsTime =>
      AppType.bodySmall.copyWith(color: AppColors.warmMuted);
  static TextStyle get _webAlertsTime => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.warmMuted,
    height: 17 / 12,
  );
  static TextStyle get ratingMeta =>
      WebLook.on ? _webRatingMeta : _phoneRatingMeta;

  // --- faculty and staff app: Ratings (Figma 169:1797, Objective 3.C) ---

  /// "WO-88421-2024", "May 24, 2026".
  static TextStyle get _phoneRatingMeta =>
      AppType.bodySmall.copyWith(color: AppColors.ratingMeta);
  static TextStyle get _webRatingMeta => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.ratingMeta,
    height: 17 / 12,
  );
  static TextStyle get ratingRoom =>
      WebLook.on ? _webRatingRoom : _phoneRatingRoom;

  /// "Room 302 • HVAC Maintenance".
  static TextStyle get _phoneRatingRoom =>
      AppType.body.copyWith(color: AppColors.ratingMeta);
  static TextStyle get _webRatingRoom => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.ratingMeta,
    height: 20 / 14,
  );
  static TextStyle get ratingPerson =>
      WebLook.on ? _webRatingPerson : _phoneRatingPerson;

  /// The personnel's name on the card.
  static TextStyle get _phoneRatingPerson =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webRatingPerson => TextStyle(
    fontFamily: _webUi,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.warmHeading,
    height: 20 / 15,
  );
  static TextStyle get ratingTrade =>
      WebLook.on ? _webRatingTrade : _phoneRatingTrade;

  /// The trade, white on indigo.
  static TextStyle get _phoneRatingTrade =>
      AppType.bodySmall.copyWith(color: Colors.white);
  static TextStyle get _webRatingTrade => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Colors.white,
    height: 16 / 12,
  );
  static TextStyle get ratingQuestion =>
      WebLook.on ? _webRatingQuestion : _phoneRatingQuestion;

  /// "How would you rate the service?".
  static TextStyle get _phoneRatingQuestion =>
      AppType.title.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webRatingQuestion => TextStyle(
    fontFamily: _webUi,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.warmHeading,
    height: 28 / 20,
  );
  static TextStyle get ratingDimension =>
      WebLook.on ? _webRatingDimension : _phoneRatingDimension;

  /// Each rating's name — "Response time".
  static TextStyle get _phoneRatingDimension =>
      AppType.label.copyWith(color: AppColors.ratingLabel);
  static TextStyle get _webRatingDimension => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.ratingLabel,
    height: 19 / 14,
  );
  static TextStyle get ratingWord =>
      WebLook.on ? _webRatingWord : _phoneRatingWord;

  /// "Very Good" under the stars, in gold.
  static TextStyle get _phoneRatingWord =>
      AppType.title.copyWith(color: AppColors.accentGold);
  static TextStyle get _webRatingWord => const TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.accentGold,
    height: 24 / 18,
  );
  static TextStyle get ratingCommentsLabel =>
      WebLook.on ? _webRatingCommentsLabel : _phoneRatingCommentsLabel;

  /// "Comments".
  static TextStyle get _phoneRatingCommentsLabel =>
      AppType.bodySmall.copyWith(color: AppColors.ratingLabel);
  static TextStyle get _webRatingCommentsLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.ratingLabel,
    height: 17 / 12,
  );
  static TextStyle get ratingComment =>
      WebLook.on ? _webRatingComment : _phoneRatingComment;

  /// Typed comments, and the placeholder in [AppColors.warmMuted].
  static TextStyle get _phoneRatingComment =>
      AppType.body.copyWith(color: AppColors.warmHeading);
  static TextStyle get _webRatingComment => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.warmHeading,
    height: 20 / 14,
  );
  static TextStyle get ratingSubmit =>
      WebLook.on ? _webRatingSubmit : _phoneRatingSubmit;

  /// "Submit Rating".
  static TextStyle get _phoneRatingSubmit =>
      AppType.subtitle.copyWith(color: Colors.white);
  static TextStyle get _webRatingSubmit => const TextStyle(
    fontFamily: _webUi,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 28 / 20,
  );
  static TextStyle get ratingSkip =>
      WebLook.on ? _webRatingSkip : _phoneRatingSkip;

  /// "Skip", underlined.
  static TextStyle get _phoneRatingSkip => AppType.body.copyWith(
    color: AppColors.myReportsTitle,
    decoration: TextDecoration.underline,
  );
  static TextStyle get _webRatingSkip => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.myReportsTitle,
    decoration: TextDecoration.underline,
    height: 20 / 14,
  );
  static TextStyle get personnelGreeting =>
      WebLook.on ? _webPersonnelGreeting : _phonePersonnelGreeting;

  // --- maintenance personnel app (Objective 5) ---

  /// "Good morning, Marcus Wright"; page titles ("Tasks", "My Work
  /// Orders").
  static TextStyle get _phonePersonnelGreeting =>
      AppType.title.copyWith(color: AppColors.personnelTitle);
  static TextStyle get _webPersonnelGreeting => TextStyle(
    fontFamily: _webUi,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 28 / 20,
  );
  static TextStyle get personnelSubtitle =>
      WebLook.on ? _webPersonnelSubtitle : _phonePersonnelSubtitle;

  /// "Ready to tackle today's maintenance?", and other lines under a
  /// title.
  static TextStyle get _phonePersonnelSubtitle =>
      AppType.body.copyWith(color: AppColors.personnelBody);
  static TextStyle get _webPersonnelSubtitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.personnelBody,
    height: 20 / 14,
  );
  static TextStyle get personnelSection =>
      WebLook.on ? _webPersonnelSection : _phonePersonnelSection;

  /// "Today's To-Do", "My Work Orders".
  static TextStyle get _phonePersonnelSection =>
      AppType.title.copyWith(color: AppColors.personnelTitle);
  static TextStyle get _webPersonnelSection => TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 24 / 18,
  );
  static TextStyle get personnelTileLabel =>
      WebLook.on ? _webPersonnelTileLabel : _phonePersonnelTileLabel;

  /// A stat tile's name.
  static TextStyle get _phonePersonnelTileLabel =>
      AppType.bodySmall.copyWith(color: AppColors.personnelTitle);
  static TextStyle get _webPersonnelTileLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.personnelTitle,
    height: 17 / 13,
  );
  static TextStyle get personnelTileValue =>
      WebLook.on ? _webPersonnelTileValue : _phonePersonnelTileValue;

  /// A stat tile's number.
  static TextStyle get _phonePersonnelTileValue =>
      AppType.display.copyWith(color: AppColors.personnelTitle);
  static TextStyle get _webPersonnelTileValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelTitle,
    height: 36 / 30,
  );
  static TextStyle get personnelCardTitle =>
      WebLook.on ? _webPersonnelCardTitle : _phonePersonnelCardTitle;

  /// A card's title: a task, a work order.
  static TextStyle get _phonePersonnelCardTitle =>
      AppType.subtitle.copyWith(color: AppColors.personnelTitle);
  static TextStyle get _webPersonnelCardTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.personnelTitle,
    height: 22 / 16,
  );
  static TextStyle get personnelCardBody =>
      WebLook.on ? _webPersonnelCardBody : _phonePersonnelCardBody;

  /// A card's body text.
  static TextStyle get _phonePersonnelCardBody =>
      AppType.body.copyWith(color: AppColors.personnelBody);
  static TextStyle get _webPersonnelCardBody => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.personnelBody,
    height: 19 / 14,
  );
  static TextStyle get personnelChip =>
      WebLook.on ? _webPersonnelChip : _phonePersonnelChip;

  /// Small capitals: chips, labels ("DAMAGE DESCRIPTION").
  static TextStyle get _phonePersonnelChip =>
      AppType.caps.copyWith(color: AppColors.personnelChipText);
  static TextStyle get _webPersonnelChip => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.personnelChipText,
    letterSpacing: 0.4,
    height: 15 / 12,
  );
  static TextStyle get personnelWorkOrderId =>
      WebLook.on ? _webPersonnelWorkOrderId : _phonePersonnelWorkOrderId;

  /// A work order's number ("WO-…"), on cards.
  static TextStyle get _phonePersonnelWorkOrderId =>
      AppType.mono.copyWith(color: AppColors.personnelBody);
  static TextStyle get _webPersonnelWorkOrderId => TextStyle(
    fontFamily: _webMono,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.personnelBody,
    letterSpacing: 0.4,
    height: 17 / 13,
  );
  static TextStyle get inventoryCaption =>
      WebLook.on ? _webInventoryCaption : _phoneInventoryCaption;

  // --- Inventory Management (Objective 6, Figma 200:4032 / Figure 15) ---

  /// "Total Stock Value", "Tool ID": the captions and column headings.
  static TextStyle get _phoneInventoryCaption =>
      AppType.caps.copyWith(color: AppColors.inventoryLabel);
  static TextStyle get _webInventoryCaption => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.inventoryLabel,
    letterSpacing: 0.6,
    height: 1,
  );
  static TextStyle get inventoryStatNote =>
      WebLook.on ? _webInventoryStatNote : _phoneInventoryStatNote;

  /// The line under a stat card's number.
  static TextStyle get _phoneInventoryStatNote =>
      AppType.label.copyWith(color: AppColors.inventoryLabel);
  static TextStyle get _webInventoryStatNote => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.inventoryLabel,
    height: 17 / 13,
  );
  static TextStyle get inventorySection =>
      WebLook.on ? _webInventorySection : _phoneInventorySection;

  /// "Consumable Materials", "Tool Assets & Tracking".
  static TextStyle get _phoneInventorySection =>
      AppType.headline.copyWith(color: AppColors.inventoryHeading);
  static TextStyle get _webInventorySection => TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.inventoryHeading,
    height: 31.2 / 24,
  );
  static TextStyle get inventoryQuantity =>
      WebLook.on ? _webInventoryQuantity : _phoneInventoryQuantity;

  /// A material card's quantity.
  static TextStyle get _phoneInventoryQuantity =>
      AppType.headline.copyWith(color: AppColors.inventoryHeading);
  static TextStyle get _webInventoryQuantity => TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.inventoryHeading,
    height: 31.2 / 24,
  );
  static TextStyle get inventoryUnit =>
      WebLook.on ? _webInventoryUnit : _phoneInventoryUnit;

  /// "units", after the quantity.
  static TextStyle get _phoneInventoryUnit =>
      AppType.bodySmall.copyWith(color: AppColors.inventoryLabel);
  static TextStyle get _webInventoryUnit => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.inventoryLabel,
    height: 17 / 13,
  );
  static TextStyle get inventoryBadge =>
      WebLook.on ? _webInventoryBadge : _phoneInventoryBadge;

  /// "IN STOCK", "BORROWED", "ORDER".
  static TextStyle get _phoneInventoryBadge => AppType.uncoloured(AppType.caps);
  static TextStyle get _webInventoryBadge => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
    letterSpacing: 0.5,
  );
  static TextStyle get inventoryCell =>
      WebLook.on ? _webInventoryCell : _phoneInventoryCell;

  /// A table cell.
  static TextStyle get _phoneInventoryCell =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webInventoryCell => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );
  static TextStyle get inventoryButton =>
      WebLook.on ? _webInventoryButton : _phoneInventoryButton;

  /// "Scan QR", "Add New Tool", "Check Out".
  static TextStyle get _phoneInventoryButton =>
      AppType.uncoloured(AppType.label);
  static TextStyle get _webInventoryButton => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1,
  );
  static TextStyle get inventoryControl =>
      WebLook.on ? _webInventoryControl : _phoneInventoryControl;

  /// "Search materials...", "Category: All".
  static TextStyle get _phoneInventoryControl =>
      AppType.body.copyWith(color: AppColors.textPrimary);
  static TextStyle get _webInventoryControl => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );
  static TextStyle get notificationFilter =>
      WebLook.on ? _webNotificationFilter : _phoneNotificationFilter;

  // --- console Notifications (Objective 7.A, Figma 202:5608) ---

  /// The filter pills: "All", "Unread", "Reports", "System".
  static TextStyle get _phoneNotificationFilter =>
      AppType.uncoloured(AppType.body);
  static TextStyle get _webNotificationFilter => const TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 20 / 14,
  );
  static TextStyle get notificationFilterLabel =>
      WebLook.on ? _webNotificationFilterLabel : _phoneNotificationFilterLabel;

  /// "FILTER BY DATE".
  static TextStyle get _phoneNotificationFilterLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);
  static TextStyle get _webNotificationFilterLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.iconMuted,
    height: 1,
    letterSpacing: 0.6,
  );
  static TextStyle get notificationDateRange =>
      WebLook.on ? _webNotificationDateRange : _phoneNotificationDateRange;

  /// The date range in the filter bar.
  static TextStyle get _phoneNotificationDateRange =>
      AppType.body.copyWith(color: AppColors.notificationBody);
  static TextStyle get _webNotificationDateRange => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.notificationBody,
    height: 20 / 14,
  );
  static TextStyle get notificationTitle =>
      WebLook.on ? _webNotificationTitle : _phoneNotificationTitle;

  /// A notice's title; navy while unread.
  static TextStyle get _phoneNotificationTitle =>
      AppType.uncoloured(AppType.bodyLarge);
  static TextStyle get _webNotificationTitle => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );
  static TextStyle get notificationTime =>
      WebLook.on ? _webNotificationTime : _phoneNotificationTime;

  /// "2 hours ago".
  static TextStyle get _phoneNotificationTime =>
      AppType.uncoloured(AppType.bodySmall);
  static TextStyle get _webNotificationTime => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 17 / 13,
  );
  static TextStyle get notificationBody =>
      WebLook.on ? _webNotificationBody : _phoneNotificationBody;

  /// A notice's words. The record number in it is bold.
  static TextStyle get _phoneNotificationBody =>
      AppType.uncoloured(AppType.bodyLarge);
  static TextStyle get _webNotificationBody => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
  );
  static TextStyle get notificationTag =>
      WebLook.on ? _webNotificationTag : _phoneNotificationTag;

  /// "HIGH PRIORITY", "UNREAD".
  static TextStyle get _phoneNotificationTag =>
      AppType.uncoloured(AppType.caps);
  static TextStyle get _webNotificationTag => const TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 17 / 12,
  );
  static TextStyle get notificationOlder =>
      WebLook.on ? _webNotificationOlder : _phoneNotificationOlder;

  /// "View Older Notifications".
  static TextStyle get _phoneNotificationOlder =>
      AppType.label.copyWith(color: AppColors.primary);
  static TextStyle get _webNotificationOlder => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 20 / 14,
  );

  // --- the web console's own styles, which the phone apps do not use ---

  // --- dashboard (Plus Jakarta Sans) ---

  /// Card and panel headings: "Recent Reports", "Reports by Category".
  static TextStyle get sectionTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// The large number on a stat card.
  static TextStyle get statValue => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 30,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// The caption under a stat card's number.
  static TextStyle get statLabel => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Donut centre total.
  static TextStyle get chartCenterValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 32 / 24,
  );

  /// Table column headers — uppercase with wide tracking.
  static TextStyle get tableHeader => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textMuted,
    letterSpacing: 0.6,
  );

  static TextStyle get tableCell => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Primary cell text, e.g. the facility/issue title.
  static TextStyle get tableCellStrong => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Secondary line under a cell's primary text, e.g. the category.
  static TextStyle get tableCellCaption => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  /// Report identifiers.
  static TextStyle get monoIdentifier => TextStyle(
    fontFamily: _webMono,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  // --- top bar (Plus Jakarta Sans) ---

  static TextStyle get topBarTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  static TextStyle get topBarMeta => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 20 / 14,
  );

  static TextStyle get activityBody => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.6,
  );

  // --- bar chart (Plus Jakarta Sans) ---

  static TextStyle get barLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 17 / 13,
  );

  static TextStyle get bodySmall => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  /// Text inside filter pills and dropdown triggers.
  static TextStyle get controlText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// The outlined "View" row action.
  static TextStyle get rowActionText => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.accentOlive,
    height: 17 / 13,
  );

  /// "Showing 1 to 10 of 42 results".
  static TextStyle get paginationSummary => pageSubtitle;

  static TextStyle get paginationPage => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// Panel heading in the design's near-black: "Personnel Availability".
  static TextStyle get panelTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  /// Priority chip text.
  static TextStyle get priorityChip => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );

  static TextStyle get queueCardTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 28 / 18,
  );

  static TextStyle get personName => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get personRole => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 17 / 13,
  );

  static TextStyle get taskCount => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  static TextStyle get kanbanColumnTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  static TextStyle get workOrderTitle => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 19.25 / 14,
  );

  /// Labels in the report detail view's field grid.
  static TextStyle get fieldLabel => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textMuted,
    letterSpacing: 0.6,
    height: 17 / 13,
  );

  static TextStyle get metricValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: -0.8,
    height: 48 / 40,
  );
  static TextStyle get staffName =>
      tableCellStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700);
  static TextStyle get staffContact => tableCell.copyWith(
    color: AppColors.textPrimary,
    fontWeight: FontWeight.w500,
  );

  /// Search, select and label text in the personnel filter strip.
  static TextStyle get filterStripText => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  static TextStyle get tableFooterText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 21 / 14,
  );

  /// "Add Personnel" — the design sets this primary button at 16px.
  static TextStyle get primaryButtonLarge => const TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textOnDark,
    height: 24 / 16,
  );

  static TextStyle get kpiValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.8,
    height: 48 / 40,
  );

  /// The unit after a KPI value — "days".
  static TextStyle get kpiUnit => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 24 / 16,
  );

  static TextStyle get kpiFootnote => TextStyle(
    fontFamily: _webUi,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.iconMuted,
    height: 17.5 / 12,
  );

  /// Trend chip text; colour comes from the chip.
  static TextStyle get trendChip => const TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 17 / 13,
  );

  static TextStyle get donutCenterValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 31.2 / 24,
  );

  static TextStyle get legendName => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 20 / 14,
  );

  static TextStyle get legendShare => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  static TextStyle get barRowValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 17 / 13,
  );

  static TextStyle get issueRank => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get issueName => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get issueCount => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get tabInactive => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1,
  );

  static TextStyle get accountName => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  /// The value in a form select — "Engineering Bldg", "Select Type".
  static TextStyle get formSelectText => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 20 / 14,
  );

  /// "Engineering Building, DOrSU".
  static TextStyle get placeName => TextStyle(
    fontFamily: _webUi,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 24 / 18,
  );

  // --- faculty and staff app: home, My Reports, bottom bar (3.A) ---
  //
  // Plus Jakarta Sans, chosen as the app-wide family; sizes from their text
  // boxes.

  /// "Hello, James Landoy".
  static TextStyle get homeGreeting => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.homeText,
    height: 17 / 15,
  );

  /// "Faculty" under the greeting.
  static TextStyle get homeRole => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w300,
    color: AppColors.homeText,
    height: 17 / 15,
  );

  /// "Reports Overview".
  static TextStyle get bannerTitle => const TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: Colors.white,
    height: 24 / 15,
  );

  /// "8 Active • 2 In-Progress • 10 Completed".
  static TextStyle get bannerCounts => const TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.bannerCounts,
    height: 24 / 15,
  );

  /// "Recent Reports".
  static TextStyle get homeSectionTitle => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.homeSectionTitle,
    height: 17 / 15,
  );

  /// "AB Bldg, Room 101" on a recent report.
  static TextStyle get homeRowLocation => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.homeText,
    height: 18 / 14,
  );

  /// "3H AGO".
  static TextStyle get homeRowTime => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: AppColors.homeTextMuted,
    height: 14 / 10,
  );

  /// A placeholder tab's heading and copy.
  static TextStyle get placeholderTitle => TextStyle(
    fontFamily: _webDisplay,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: AppColors.homeSectionTitle,
    height: 24 / 17,
  );

  /// A stat card's number.
  static TextStyle get inventoryStatValue => TextStyle(
    fontFamily: _webUi,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.32,
    height: 40 / 32,
  );

  /// A material card's name.
  static TextStyle get inventoryCardName => TextStyle(
    fontFamily: _webUi,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 24 / 16,
  );

  /// The Tool ID cell, and "Check In".
  static TextStyle get inventoryCellStrong => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 21 / 14,
  );

  // --- console Notifications (Objective 7.A, Figma 202:5608) ---

  /// "Mark All as Read".
  static TextStyle get notificationAction => TextStyle(
    fontFamily: _webUi,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1,
  );
}
