import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// The older named text styles, each now one of the type scale's ten
/// ([AppType]) in its own colour (redesign, 2026-12-05). New code uses
/// [AppType] directly; these names stay where a screen still uses them.
///
/// Kept as drawn: the admin sign-in page's (Figure 13) and the sidebar's,
/// the groupmates' designs, and the bottom bar's label, as the bars stay as
/// they are.
abstract final class AppTextStyles {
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

  static TextStyle get loginFieldPlaceholder => TextStyle(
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

  /// "TOTAL" under the donut centre, and other small uppercase captions.
  static TextStyle get captionUpper =>
      AppType.bodySmall.copyWith(color: AppColors.textFaint);

  static TextStyle get legendLabel =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);

  /// Status chip text.
  static TextStyle get statusChip => AppType.uncoloured(AppType.caps);

  // --- top bar (Public Sans) ---

  static TextStyle get buttonLabel => AppType.uncoloured(AppType.label);

  // --- activity feed (Public Sans) ---

  static TextStyle get activityTitle =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  // --- bar chart (Public Sans) ---

  /// Chart legend keys: "CURRENT MONTH" / "PREVIOUS MONTH".
  static TextStyle get legendKeyUpper =>
      AppType.caps.copyWith(color: AppColors.textFaint);

  // --- Objective 2.B: management screens (Public Sans) ---
  // The Work Order frame (202:5355) is set in Hanken Grotesk, Inter and
  // JetBrains Mono — an older design generation. Its text is mapped onto
  // the families already bundled (Public Sans, Roboto Mono), as 2.A did
  // with Liberation Mono, rather than shipping three more typefaces for one
  // screen.

  /// Page heading: "Damage Reports", "Task Assignment",
  /// "Work Order Management".
  static TextStyle get pageTitle =>
      AppType.display.copyWith(color: AppColors.primary);

  static TextStyle get pageSubtitle =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);

  /// Body copy inside the Damage Reports panels.
  static TextStyle get bodyText =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);

  /// "Filters:" and similar small bold labels.
  static TextStyle get filterLabel =>
      AppType.caps.copyWith(color: AppColors.textSecondary);

  /// Compact input text on the work-order filter bar.
  static TextStyle get inputText =>
      AppType.bodySmall.copyWith(color: AppColors.textPrimary);

  /// "Clear all filters", "View All Personnel".
  static TextStyle get linkText =>
      AppType.body.copyWith(color: AppColors.primary);

  /// Panel heading in the design's blue: "Campus View".
  static TextStyle get panelHeading =>
      AppType.bodyLarge.copyWith(color: AppColors.primary);

  /// Large primary button labels: "Create Report", "Report New Damage".
  static TextStyle get ctaLabel => AppType.uncoloured(AppType.subtitle);

  /// "UNASSIGNED REPORTS".
  static TextStyle get sectionOverline =>
      AppType.bodyLarge.copyWith(color: AppColors.textMuted);

  /// Small bold pill text: "4 PENDING", category chips.
  static TextStyle get badgeText => AppType.uncoloured(AppType.caps);

  /// Report number on an assignment queue card.
  static TextStyle get queueCardId =>
      AppType.label.copyWith(color: AppColors.textFaint);

  /// Location lines and other secondary metadata.
  static TextStyle get metaText =>
      AppType.body.copyWith(color: AppColors.textMuted);

  /// Personnel table column headers.
  static TextStyle get panelHeaderCell =>
      AppType.subtitle.copyWith(color: AppColors.textFaint);

  /// Initials inside an avatar tile.
  static TextStyle get avatarInitials =>
      AppType.subtitle.copyWith(color: AppColors.primary);

  /// ACTIVE / INACTIVE beside the presence dot.
  static TextStyle get presenceLabel => AppType.uncoloured(AppType.label);

  static TextStyle get outlineButtonSmall =>
      AppType.uncoloured(AppType.bodySmall);

  static TextStyle get kanbanCount => AppType.uncoloured(AppType.mono);

  /// Work-order number on a Kanban card.
  static TextStyle get workOrderId =>
      AppType.mono.copyWith(color: AppColors.primary);

  static TextStyle get workOrderMeta =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);

  static TextStyle get fieldValue =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  // --- Objective 2.C: personnel (200:4316) ---

  /// "TOTAL STAFF" and siblings — sentence-size, not the dashboard caps.
  static TextStyle get metricLabel =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);

  /// Personnel table headers — the design sets them at body size.
  static TextStyle get staffTableHeader =>
      AppType.subtitle.copyWith(color: AppColors.textSecondary);

  static TextStyle get staffId =>
      AppType.bodySmall.copyWith(color: AppColors.textSecondary);

  /// Category pill text; colour comes from the category palette.
  static TextStyle get categoryChip => AppType.uncoloured(AppType.caps);

  static TextStyle get staffStatus =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  static TextStyle get staffTaskCount =>
      AppType.subtitle.copyWith(color: AppColors.primary);

  static TextStyle get assignTaskLabel =>
      AppType.bodySmall.copyWith(color: AppColors.ctaAmberForeground);

  // --- Objective 2.C: analytics (61:5086) ---

  static TextStyle get kpiLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);

  static TextStyle get chartTitle =>
      AppType.title.copyWith(color: AppColors.primary);

  /// Month labels under the charts; the current month is darkened.
  static TextStyle get chartAxisLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);

  /// "MAIN BUILDING" and its count in Reports by Building.
  static TextStyle get barRowLabel =>
      AppType.label.copyWith(color: AppColors.textSecondary);

  /// "-72% Improvement" badge on the resolution-time chart.
  static TextStyle get chartBadge => AppType.uncoloured(AppType.caps);

  static TextStyle get issueCell =>
      AppType.bodyLarge.copyWith(color: AppColors.textSecondary);

  static TextStyle get viewReportLink =>
      AppType.caps.copyWith(color: AppColors.primary);

  /// The top bar range selector on the Analytics page.
  static TextStyle get rangeSelect =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  // --- Objective 2.C: user accounts (89:4626) ---

  static TextStyle get tabActive =>
      AppType.label.copyWith(color: AppColors.primary);

  static TextStyle get accountsControlText =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  static TextStyle get accountsButton =>
      AppType.label.copyWith(color: AppColors.textOnDark);

  static TextStyle get accountsHeader =>
      AppType.caps.copyWith(color: AppColors.textSecondary);

  static TextStyle get accountCell =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  /// Role pill and ACTIVE/INACTIVE text; colour comes from the role.
  static TextStyle get roleChip => AppType.uncoloured(AppType.caps);

  static TextStyle get legendTitle =>
      AppType.caps.copyWith(color: AppColors.textSecondary);

  static TextStyle get legendItem =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  // --- faculty and staff app: Report Damage (Figma 165:137, 3.C) ---

  /// "Report Damage".
  static TextStyle get mobileScreenTitle =>
      AppType.title.copyWith(color: AppColors.textStrong);

  /// "FACILITY / ISSUE TITLE", "BUILDING" — the colour depends on the card
  /// behind it (white on navy, black on gold).
  static TextStyle get formLabel => AppType.uncoloured(AppType.caps);

  /// Typed text in the title box. White: the box is gold-tinted over navy.
  static TextStyle get formTitleInput =>
      AppType.bodyLarge.copyWith(color: AppColors.textOnDark);

  static TextStyle get formTitlePlaceholder =>
      AppType.bodyLarge.copyWith(color: AppColors.formPlaceholder);

  /// The description box, and its placeholder in [formPlaceholder].
  static TextStyle get formTextArea =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  /// "Tap to take photo or upload from gallery".
  static TextStyle get dropZonePrompt =>
      AppType.body.copyWith(color: AppColors.textStrong);

  /// "GPS LOCATION".
  static TextStyle get gpsLabel => AppType.caps.copyWith(color: Colors.black);

  /// "AUTO-CAPTURE".
  static TextStyle get autoCaptureLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);

  /// "Lat: 7.2048, Long: 126.5354", and the geo-tag's status lines.
  static TextStyle get coordinates =>
      AppType.body.copyWith(color: AppColors.iconMuted);

  /// "Tap to adjust location on map".
  static TextStyle get mapLink => AppType.body.copyWith(
    color: Colors.black,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.mapLinkUnderline,
  );

  /// "Submit Report".
  static TextStyle get submitLabel =>
      AppType.subtitle.copyWith(color: AppColors.textOnDark);

  /// A validation message under a form field; the colour depends on the
  /// card behind it.
  static TextStyle get formError => AppType.uncoloured(AppType.bodySmall);

  // --- faculty and staff app: sign-in and sign-up (193:310, 194:455, 3.A) ---
  //
  // Sizes from the frames' text boxes; the families are an assumption until
  // the design context can be read again (the MCP quota was spent). The
  // frames are HTML imports in a grotesque face, and Public Sans is the
  // closest family the app bundles.

  /// "DAVAO ORIENTAL STATE UNIVERSITY".
  static TextStyle get authUniversity =>
      AppType.caps.copyWith(color: AppColors.authUniversity);

  /// "Welcome back".
  static TextStyle get authWelcome =>
      AppType.display.copyWith(color: AppColors.authHeading);

  /// "Please enter your credentials to access the system."
  static TextStyle get authSubtitle =>
      AppType.bodyLarge.copyWith(color: AppColors.authSubtitle);

  /// "Email", "Password" on the sign-in card.
  static TextStyle get authLabel =>
      AppType.label.copyWith(color: AppColors.authHeading);

  /// Typed text in any sign-in or sign-up box.
  static TextStyle get authInput =>
      AppType.bodyLarge.copyWith(color: AppColors.authHeading);

  /// LOGIN TO DASHBOARD, CREATE ACCOUNT, REGISTER.
  static TextStyle get authButton =>
      AppType.label.copyWith(color: Colors.white);

  /// The footer line under both cards.
  static TextStyle get authFooter =>
      AppType.bodySmall.copyWith(color: AppColors.authFooter);

  /// "Create Account".
  static TextStyle get signUpTitle =>
      AppType.headline.copyWith(color: AppColors.warmHeading);

  /// "Create An Account and Report", and "Already have an account?".
  static TextStyle get signUpText =>
      AppType.body.copyWith(color: AppColors.warmText);

  /// "FULL NAME", "EMAIL" — upper case in the design.
  static TextStyle get signUpLabel =>
      AppType.caps.copyWith(color: AppColors.warmText);

  /// "Login" after "Already have an account?".
  static TextStyle get signUpLink =>
      AppType.label.copyWith(color: AppColors.linkIndigo);

  /// "© 2026 GSUHUB. EXCELLENCE, INNOVATION, AND INCLUSION."
  static TextStyle get signUpFooter =>
      AppType.bodySmall.copyWith(color: AppColors.signUpFooter);

  // --- faculty and staff app: home, My Reports, bottom bar (3.A) ---
  //
  // Poppins, as the rendered frames read; sizes from their text boxes.

  /// The home screen's category and progress pills ("Electrical",
  /// "Pending"). Colour comes from the pill.
  static TextStyle get requestorChip => AppType.uncoloured(AppType.caps);

  /// My Reports' progress pill. Colour comes from the pill.
  static TextStyle get requestorChipLarge => AppType.uncoloured(AppType.label);

  /// My Reports' category pill.
  static TextStyle get myReportsCategory =>
      AppType.body.copyWith(color: AppColors.warmText);

  /// "Reports", the tab title beside the back arrow.
  static TextStyle get myReportsTitle =>
      AppType.title.copyWith(color: AppColors.myReportsTitle);

  /// The search box, typed and placeholder.
  static TextStyle get myReportsSearch =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);

  /// "All", "Pending" — colour comes from the filter.
  static TextStyle get myReportsFilter => AppType.uncoloured(AppType.bodyLarge);

  /// "Science Lab, Room 204" on a report card.
  static TextStyle get myReportsLocation =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);

  /// "Submitted: Oct 24, 2023".
  static TextStyle get myReportsSubmitted =>
      AppType.body.copyWith(color: AppColors.warmMuted);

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
      AppType.body.copyWith(color: AppColors.homeTextMuted);

  // --- faculty and staff app: report detail and timeline (Figma 169:1355,
  // Objective 3.B). Public Sans, like the report form the frame was built
  // from. ---

  /// The report number at the top, in gold.
  static TextStyle get trackingNumber =>
      AppType.headline.copyWith(color: AppColors.accentGold);

  /// "In Progress" in the navy status pill.
  static TextStyle get trackingStatus =>
      AppType.subtitle.copyWith(color: Colors.white);

  /// "Submitted", "Active", "Finished" under the progress steps; the
  /// current one is bold and gold.
  static TextStyle get trackingStep =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);

  /// "Linked Report", "Assigned Maintenance Personnel".
  static TextStyle get trackingCardLabel =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);

  /// The report's title in its card.
  static TextStyle get trackingTitle =>
      AppType.title.copyWith(color: AppColors.warmHeading);

  /// The building and the room under the title, and timeline entries.
  static TextStyle get trackingBody =>
      AppType.body.copyWith(color: AppColors.warmHeading);

  /// The confirmed damage type, navy on sand.
  static TextStyle get trackingCategory =>
      AppType.bodyLarge.copyWith(color: AppColors.primary);

  /// "HIGH PRIORITY", and the trade under the personnel's name.
  static TextStyle get trackingBadge =>
      AppType.caps.copyWith(color: Colors.white);

  /// The assigned personnel's name.
  static TextStyle get trackingPersonName =>
      AppType.subtitle.copyWith(color: AppColors.warmHeading);

  /// "Assigned May 24".
  static TextStyle get trackingMeta =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);

  /// "Updates Timeline".
  static TextStyle get trackingSectionTitle =>
      AppType.title.copyWith(color: AppColors.warmHeading);

  /// "Today, 09:45 AM" above a timeline entry.
  static TextStyle get trackingWhen =>
      AppType.bodySmall.copyWith(color: AppColors.warmText);

  /// "ADMIN FOLLOW-UP" — the label on a note from GSU.
  static TextStyle get trackingNoteLabel =>
      AppType.bodyLarge.copyWith(color: AppColors.trackingAccentText);

  /// The quoted note itself.
  static TextStyle get trackingNote => AppType.body.copyWith(
    color: AppColors.warmHeading,
    fontStyle: FontStyle.italic,
  );

  /// "Rate this Service".
  static TextStyle get trackingAction =>
      AppType.subtitle.copyWith(color: Colors.white);

  // --- faculty and staff app: Notifications (Figma 169:1459, 3.B) ---

  /// "Today", "Earlier".
  static TextStyle get alertsSection =>
      AppType.subtitle.copyWith(color: AppColors.warmMuted);

  /// An unread notice: bold and dark.
  static TextStyle get alertsUnread =>
      AppType.subtitle.copyWith(color: AppColors.warmHeading);

  /// A read notice: regular and softer.
  static TextStyle get alertsRead =>
      AppType.bodyLarge.copyWith(color: AppColors.warmText);

  /// "2 minutes ago", "Oct 24, 10:15 AM".
  static TextStyle get alertsTime =>
      AppType.bodySmall.copyWith(color: AppColors.warmMuted);

  // --- faculty and staff app: Ratings (Figma 169:1797, Objective 3.C) ---

  /// "WO-88421-2024", "May 24, 2026".
  static TextStyle get ratingMeta =>
      AppType.bodySmall.copyWith(color: AppColors.ratingMeta);

  /// "Room 302 • HVAC Maintenance".
  static TextStyle get ratingRoom =>
      AppType.body.copyWith(color: AppColors.ratingMeta);

  /// The personnel's name on the card.
  static TextStyle get ratingPerson =>
      AppType.bodyLarge.copyWith(color: AppColors.warmHeading);

  /// The trade, white on indigo.
  static TextStyle get ratingTrade =>
      AppType.bodySmall.copyWith(color: Colors.white);

  /// "How would you rate the service?".
  static TextStyle get ratingQuestion =>
      AppType.title.copyWith(color: AppColors.warmHeading);

  /// Each rating's name — "Response time".
  static TextStyle get ratingDimension =>
      AppType.label.copyWith(color: AppColors.ratingLabel);

  /// "Very Good" under the stars, in gold.
  static TextStyle get ratingWord =>
      AppType.title.copyWith(color: AppColors.accentGold);

  /// "Comments".
  static TextStyle get ratingCommentsLabel =>
      AppType.bodySmall.copyWith(color: AppColors.ratingLabel);

  /// Typed comments, and the placeholder in [AppColors.warmMuted].
  static TextStyle get ratingComment =>
      AppType.body.copyWith(color: AppColors.warmHeading);

  /// "Submit Rating".
  static TextStyle get ratingSubmit =>
      AppType.subtitle.copyWith(color: Colors.white);

  /// "Skip", underlined.
  static TextStyle get ratingSkip => AppType.body.copyWith(
    color: AppColors.myReportsTitle,
    decoration: TextDecoration.underline,
  );

  // --- maintenance personnel app (Objective 5) ---

  /// "Good morning, Marcus Wright"; page titles ("Tasks", "My Work
  /// Orders").
  static TextStyle get personnelGreeting =>
      AppType.title.copyWith(color: AppColors.personnelTitle);

  /// "Ready to tackle today's maintenance?", and other lines under a
  /// title.
  static TextStyle get personnelSubtitle =>
      AppType.body.copyWith(color: AppColors.personnelBody);

  /// "Today's To-Do", "My Work Orders".
  static TextStyle get personnelSection =>
      AppType.title.copyWith(color: AppColors.personnelTitle);

  /// A stat tile's name.
  static TextStyle get personnelTileLabel =>
      AppType.bodySmall.copyWith(color: AppColors.personnelTitle);

  /// A stat tile's number.
  static TextStyle get personnelTileValue =>
      AppType.display.copyWith(color: AppColors.personnelTitle);

  /// A card's title: a task, a work order.
  static TextStyle get personnelCardTitle =>
      AppType.subtitle.copyWith(color: AppColors.personnelTitle);

  /// A card's body text.
  static TextStyle get personnelCardBody =>
      AppType.body.copyWith(color: AppColors.personnelBody);

  /// Small capitals: chips, labels ("DAMAGE DESCRIPTION").
  static TextStyle get personnelChip =>
      AppType.caps.copyWith(color: AppColors.personnelChipText);

  /// A work order's number ("WO-…"), on cards.
  static TextStyle get personnelWorkOrderId =>
      AppType.mono.copyWith(color: AppColors.personnelBody);

  // --- Inventory Management (Objective 6, Figma 200:4032 / Figure 15) ---

  /// "Total Stock Value", "Tool ID": the captions and column headings.
  static TextStyle get inventoryCaption =>
      AppType.caps.copyWith(color: AppColors.inventoryLabel);

  /// The line under a stat card's number.
  static TextStyle get inventoryStatNote =>
      AppType.label.copyWith(color: AppColors.inventoryLabel);

  /// "Consumable Materials", "Tool Assets & Tracking".
  static TextStyle get inventorySection =>
      AppType.headline.copyWith(color: AppColors.inventoryHeading);

  /// A material card's quantity.
  static TextStyle get inventoryQuantity =>
      AppType.headline.copyWith(color: AppColors.inventoryHeading);

  /// "units", after the quantity.
  static TextStyle get inventoryUnit =>
      AppType.bodySmall.copyWith(color: AppColors.inventoryLabel);

  /// "IN STOCK", "BORROWED", "ORDER".
  static TextStyle get inventoryBadge => AppType.uncoloured(AppType.caps);

  /// A table cell.
  static TextStyle get inventoryCell =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  /// "Scan QR", "Add New Tool", "Check Out".
  static TextStyle get inventoryButton => AppType.uncoloured(AppType.label);

  /// "Search materials...", "Category: All".
  static TextStyle get inventoryControl =>
      AppType.body.copyWith(color: AppColors.textPrimary);

  // --- console Notifications (Objective 7.A, Figma 202:5608) ---

  /// The filter pills: "All", "Unread", "Reports", "System".
  static TextStyle get notificationFilter => AppType.uncoloured(AppType.body);

  /// "FILTER BY DATE".
  static TextStyle get notificationFilterLabel =>
      AppType.caps.copyWith(color: AppColors.iconMuted);

  /// The date range in the filter bar.
  static TextStyle get notificationDateRange =>
      AppType.body.copyWith(color: AppColors.notificationBody);

  /// A notice's title; navy while unread.
  static TextStyle get notificationTitle =>
      AppType.uncoloured(AppType.bodyLarge);

  /// "2 hours ago".
  static TextStyle get notificationTime =>
      AppType.uncoloured(AppType.bodySmall);

  /// A notice's words. The record number in it is bold.
  static TextStyle get notificationBody =>
      AppType.uncoloured(AppType.bodyLarge);

  /// "HIGH PRIORITY", "UNREAD".
  static TextStyle get notificationTag => AppType.uncoloured(AppType.caps);

  /// "View Older Notifications".
  static TextStyle get notificationOlder =>
      AppType.label.copyWith(color: AppColors.primary);
}
