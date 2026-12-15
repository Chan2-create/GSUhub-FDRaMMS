import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'app_type_scale.dart';
import 'brand_colors.dart';

/// The administrator console's frame: the sidebar on the navy canvas and
/// the inset panel beside it (2026-12-04). Additive: nothing here changes
/// a token another screen reads, and the phone apps read none of it.
///
/// **Every size here is written in on-screen pixels.** The console is
/// drawn at nine tenths (`AppViewport.consoleScale`), so each value is
/// divided by [consoleScale] once, here: 248 shows as 248, a 14px label
/// as 14px. The 8px grid is the grid on screen.
abstract final class ShellMetrics {
  /// Mirrors `AppViewport.consoleScale`; a unit test keeps them equal.
  static const double consoleScale = 0.9;

  static const double _px = 1 / consoleScale;

  // --- the frame ---

  /// The open sidebar.
  static const double sidebarWidth = 248 * _px;

  /// The sidebar folded to its icons.
  static const double railWidth = 72 * _px;

  /// The main panel's inset from the window's top, right and bottom.
  static const double panelInset = 8 * _px;

  /// The main panel's corners.
  static const double panelRadius = 20 * _px;

  // --- the header ---

  /// The brand header; its row is centred level with the top bar's.
  static const double headerHeight = 80 * _px;
  static const double brandMark = 24 * _px;

  /// Where the mark sits: centred in the rail, so it never moves sideways.
  static const double brandStart = (72 - 24) / 2 * _px;

  /// The mark's top, open (level with the top bar) and folded (raised to
  /// make room for the handle beneath it).
  static const double brandTopOpen = (40 - 12) * _px;
  static const double brandTopFolded = 12 * _px;

  /// Between the mark and the name.
  static const double brandGap = 12 * _px;

  /// The open header's quiet fold button, and its inset from the edge.
  static const double toggleSize = 32 * _px;
  static const double toggleEnd = 8 * _px;

  /// The folded rail's round handle, under the mark.
  static const double handleSize = 28 * _px;
  static const double handleTop = 44 * _px;

  // --- sections and items ---

  /// Above a section's label.
  static const double sectionGap = 16 * _px;

  /// A section label's line, and the space under it.
  static const double sectionLine = 16 * _px;
  static const double sectionBelow = 8 * _px;

  /// An item's inset from the sidebar's edges.
  static const double itemInset = 8 * _px;

  static const double itemHeight = 40 * _px;
  static const double itemGap = 2 * _px;
  static const double itemRadius = 10 * _px;

  /// One icon size for the frame.
  static const double iconSize = 20 * _px;

  /// Icons in a smaller control: the handle, the user block's chevrons.
  static const double iconSizeSmall = 16 * _px;

  /// Before an item's icon: centres it in the rail, so the icons hold
  /// still while the width changes.
  static const double itemPadding = (72 - 2 * 8 - 20) / 2 * _px;

  /// Between an icon and its label, and after the label.
  static const double labelGap = 12 * _px;
  static const double labelEnd = 8 * _px;

  /// The unread count's chip, and the rail's dot.
  static const double badgeHeight = 20 * _px;
  static const double badgePadding = 6 * _px;
  static const double badgeGap = 8 * _px;
  static const double badgeDot = 8 * _px;

  /// Where the rail's dot sits over the icon's corner.
  static const double badgeDotOffset = 2 * _px;

  /// The canvas-coloured ring that sets the dot apart from its icon.
  static const double badgeDotRing = 2 * _px;

  // --- the user block ---

  /// The block's margin from the sidebar's edges.
  static const double userInset = 8 * _px;
  static const double userTileHeight = 56 * _px;
  static const double userRadius = 12 * _px;

  /// Inside the tile: with [userInset], centres the avatar in the rail.
  static const double userPadding = (72 - 2 * 8 - 32) / 2 * _px;
  static const double avatarSize = 32 * _px;
  static const double userGap = 12 * _px;

  /// The account menu: its least width, its corners, its padding.
  static const double menuWidth = 264 * _px;
  static const double menuRadius = 12 * _px;
  static const double menuPadding = 8 * _px;
  static const double menuItemPadding = 16 * _px;

  // --- states ---

  static const double focusRingWidth = 2 * _px;

  /// An item that is not available yet.
  static const double disabledOpacity = 0.55;

  /// The fold: labels fade out first, then the width follows.
  static const Duration collapseDuration = Duration(milliseconds: 220);
  static const Curve collapseCurve = Curves.easeOutCubic;

  /// Hover and press fades.
  static const Duration stateDuration = Duration(milliseconds: 120);
}

/// The frame's colours. The canvas is one navy in both themes; the
/// sidebar has no surface of its own on it. Contrast on [canvas] is
/// checked in `test/unit/core/shell_tokens_test.dart`: text at 4.5:1 or
/// more, the active icon at 3:1 or more on the active fill.
abstract final class ShellColors {
  static const Color canvas = BrandColors.navy900;

  /// White at 6%: an item under the pointer; the user block at rest.
  static const Color hover = Color(0x0FFFFFFF);

  /// White at 10%: the user block under the pointer.
  static const Color raised = Color(0x1AFFFFFF);

  /// White at 12%: the active item.
  static const Color active = Color(0x1FFFFFFF);

  /// White at 16%: the active item under the pointer.
  static const Color activeHover = Color(0x29FFFFFF);

  /// The ink a press spreads.
  static const Color splash = Color(0x1FFFFFFF);

  /// The round handle's outline: white at 16%.
  static const Color handleBorder = Color(0x29FFFFFF);

  /// The active label, the brand name, the user's name.
  static const Color ink = BrandColors.white;

  /// Item labels and icons at rest: white at 75%.
  static const Color label = Color(0xBFFFFFFF);

  /// Section labels: white at 58%.
  static const Color section = Color(0x94FFFFFF);

  /// "Administration", the role, the chevrons: white at 60%.
  static const Color subtle = Color(0x99FFFFFF);

  /// The active item's icon.
  static const Color activeIcon = BrandColors.gold500;

  /// The keyboard focus ring: the light gold.
  static const Color focusRing = BrandColors.gold300;

  /// The avatar: navy initials on the logo's gold.
  static const Color avatarFill = BrandColors.gold500;
  static const Color avatarInk = BrandColors.navy950;

  /// An unread count: white on the brand red.
  static const Color badgeFill = BrandColors.error;
  static const Color badgeInk = BrandColors.white;
}

/// The frame's type, from the brand scale, at on-screen sizes.
abstract final class ShellText {
  static const double _px = ShellMetrics._px;

  /// "GSU Hub": 15/600.
  static final TextStyle brandName = AppTypeScale.titleSmall.copyWith(
    fontSize: 15 * _px,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    color: ShellColors.ink,
  );

  /// "Administration": 13, muted.
  static final TextStyle brandRole = AppTypeScale.bodySmall.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    color: ShellColors.subtle,
  );

  /// "Overview": 13/600, sentence case.
  static final TextStyle section = AppTypeScale.labelSmall.copyWith(
    fontSize: 13 * _px,
    height: 16 / 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    color: ShellColors.section,
  );

  /// A nav item: 14/500.
  static final TextStyle item = AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: ShellColors.label,
  );

  /// The active item: white at 600.
  static final TextStyle itemActive = item.copyWith(
    fontWeight: FontWeight.w600,
    color: ShellColors.ink,
  );

  /// The unread count: 13.
  static final TextStyle badge = AppTypeScale.labelSmall.copyWith(
    fontSize: 13 * _px,
    height: 1,
    letterSpacing: 0,
    color: ShellColors.badgeInk,
  );

  /// The user's name: 14/600.
  static final TextStyle userName = AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: ShellColors.ink,
  );

  /// Their role: 13, muted.
  static final TextStyle userRole = brandRole;

  /// The avatar's initials: 13/700.
  static final TextStyle avatar = AppTypeScale.labelSmall.copyWith(
    fontSize: 13 * _px,
    height: 1,
    letterSpacing: 0.2,
    color: ShellColors.avatarInk,
  );
}

/// The sidebar's second pass (2026-12-04): a pinned head, search and foot
/// around a list that scrolls, and one round handle on the sidebar's edge.
/// Additive: [ShellMetrics] keeps every value it had. On-screen pixels.
abstract final class SidebarMetrics {
  static const double _px = ShellMetrics._px;

  /// The head: the panel's inset above it, then a 64 row, so the brand's
  /// row is level with the top bar's.
  static const double headerTop = 8 * _px;
  static const double headerRow = 64 * _px;
  static const double headerHeight = headerTop + headerRow;

  /// The round handle on the sidebar's edge, centred on it, level with
  /// the head's row.
  static const double handleSize = 24 * _px;
  static const double handleIcon = 16 * _px;
  static const double handleCentre = headerTop + headerRow / 2;

  /// The search field: 40 tall, inset like the items, 8 under the head
  /// and 8 above the first group.
  static const double searchHeight = 40 * _px;
  static const double searchBelow = 8 * _px;
  static const double searchIcon = ShellMetrics.iconSize;
  static const double searchGap = 8 * _px;

  /// Above the first group, under the search's own 8: together the 24
  /// that sets the list apart from the head.
  static const double firstSectionGap = 16 * _px;

  /// The foot's row of icon buttons: notifications and help.
  static const double footIcon = 40 * _px;
  static const double footGap = 4 * _px;
  static const double footTop = 8 * _px;

  /// A "New" tag on an item.
  static const double tagHeight = 20 * _px;
  static const double tagPadding = 8 * _px;
}

/// The sidebar's colours (2026-12-04, second pass): they follow the
/// console's theme. Light, a pale navy canvas with an indigo pill for the
/// page shown; dark, the navy canvas of [ShellColors] with a gold pill.
/// Getters, read each time, as [BarColors] are. Additive: [ShellColors]
/// keeps its values. Contrast is checked in
/// `test/unit/core/shell_tokens_test.dart`, in both themes.
abstract final class SidebarColors {
  static bool get _dark => AppColors.brightness == Brightness.dark;

  /// The canvas the sidebar sits on and the main panel is inset into.
  static Color get canvas => _dark ? ShellColors.canvas : BrandColors.navy50;

  /// An item under the pointer; the user block at rest: navy at 6%.
  static Color get hover => _dark ? ShellColors.hover : const Color(0x0F0D2347);

  /// The user block under the pointer: navy at 10%.
  static Color get raised =>
      _dark ? ShellColors.raised : const Color(0x1A0D2347);

  /// The page shown: a soft pill of the accent, indigo at 10% or gold at
  /// 12%; under the pointer, a little more.
  static Color get active =>
      _dark ? const Color(0x1FF0C64D) : const Color(0x1A1B0F7A);
  static Color get activeHover =>
      _dark ? const Color(0x29F0C64D) : const Color(0x241B0F7A);

  /// The page shown's icon and label.
  static Color get activeInk =>
      _dark ? BrandColors.gold300 : BrandColors.indigo900;

  /// The ink a press spreads.
  static Color get splash =>
      _dark ? ShellColors.splash : const Color(0x1F0D2347);

  /// The brand's name, a label under the pointer, the user's name.
  static Color get ink => _dark ? ShellColors.ink : BrandColors.ink900;

  /// Item labels at rest.
  static Color get label => _dark ? ShellColors.label : BrandColors.ink700;

  /// Item icons at rest.
  static Color get icon => _dark ? ShellColors.label : BrandColors.ink500;

  /// Group names: muted.
  static Color get section => _dark ? ShellColors.section : BrandColors.ink600;

  /// The role, the chevron, the search's hint, quiet icons.
  static Color get subtle => _dark ? ShellColors.subtle : BrandColors.ink600;

  /// The keyboard focus ring.
  static Color get focusRing =>
      _dark ? ShellColors.focusRing : BrandColors.navy700;

  /// The round handle: a raised disc with a hairline edge.
  static Color get handleFill =>
      _dark ? BrandColors.navy800 : BrandColors.white;
  static Color get handleBorder =>
      _dark ? ShellColors.handleBorder : BrandColors.line;

  /// The search field, its edge, and its edge under the pointer.
  static Color get field => _dark ? ShellColors.hover : BrandColors.white;
  static Color get fieldBorder => _dark ? ShellColors.raised : BrandColors.line;
  static Color get fieldBorderHover =>
      _dark ? ShellColors.handleBorder : BrandColors.ink400;

  /// A "New" tag: the logo's gold, quiet.
  static Color get tagFill =>
      _dark ? const Color(0x29F0C64D) : BrandColors.gold100;
  static Color get tagInk => _dark ? BrandColors.gold300 : BrandColors.gold900;

  /// An unread count: white on the brand red, in both themes.
  static const Color badgeFill = ShellColors.badgeFill;
  static const Color badgeInk = ShellColors.badgeInk;
}

/// The sidebar's type in the second pass: [ShellText]'s sizes, with the
/// colours of [SidebarColors]. Getters, so they follow the theme.
abstract final class SidebarText {
  static TextStyle get brandName =>
      ShellText.brandName.copyWith(color: SidebarColors.ink);
  static TextStyle get section =>
      ShellText.section.copyWith(color: SidebarColors.section);
  static TextStyle get item =>
      ShellText.item.copyWith(color: SidebarColors.label);
  static TextStyle get itemHover => item.copyWith(color: SidebarColors.ink);
  static TextStyle get itemActive =>
      ShellText.itemActive.copyWith(color: SidebarColors.activeInk);
  static TextStyle get userName =>
      ShellText.userName.copyWith(color: SidebarColors.ink);
  static TextStyle get userRole =>
      ShellText.userRole.copyWith(color: SidebarColors.subtle);

  /// The search's hint: 14, muted.
  static TextStyle get hint => ShellText.item.copyWith(
    fontWeight: FontWeight.w400,
    color: SidebarColors.subtle,
  );

  /// The "New" tag: 13/600.
  static TextStyle get tag => ShellText.badge.copyWith(
    fontWeight: FontWeight.w600,
    color: SidebarColors.tagInk,
  );
}

/// The frame's Lucide icons (ISC licence, `assets/icons/lucide/LICENSE.txt`):
/// a 24 grid, stroked at 2.1 so they draw 1.75px wide at 20px on screen.
abstract final class ShellIcons {
  static const String _dir = 'assets/icons/lucide';

  static const String dashboard = '$_dir/layout-dashboard.svg';
  static const String reports = '$_dir/triangle-alert.svg';
  static const String inventory = '$_dir/package.svg';
  static const String personnel = '$_dir/hard-hat.svg';
  static const String tasks = '$_dir/clipboard-list.svg';
  static const String workOrders = '$_dir/wrench.svg';
  static const String analytics = '$_dir/chart-column.svg';
  static const String users = '$_dir/users.svg';
  static const String facilities = '$_dir/building-2.svg';
  static const String audit = '$_dir/history.svg';
  static const String settings = '$_dir/settings.svg';
  static const String collapse = '$_dir/panel-left-close.svg';
  static const String expand = '$_dir/chevron-right.svg';
  static const String account = '$_dir/chevrons-up-down.svg';
  static const String more = '$_dir/ellipsis-vertical.svg';
  static const String search = '$_dir/search.svg';
  static const String bell = '$_dir/bell.svg';
  static const String help = '$_dir/circle-help.svg';
  static const String download = '$_dir/download.svg';
  static const String calendar = '$_dir/calendar.svg';
  static const String chevronDown = '$_dir/chevron-down.svg';
  static const String chevronLeft = '$_dir/chevron-left.svg';
  static const String user = '$_dir/user.svg';

  // The top bar and its popovers (2026-12-04).
  static const String clear = '$_dir/x.svg';
  static const String noResults = '$_dir/search-x.svg';
  static const String enterKey = '$_dir/corner-down-left.svg';
  static const String arrowUp = '$_dir/arrow-up.svg';
  static const String arrowDown = '$_dir/arrow-down.svg';
  static const String arrowRight = '$_dir/arrow-right.svg';
  static const String fileCsv = '$_dir/file-text.svg';
  static const String fileExcel = '$_dir/file-spreadsheet.svg';
  static const String fileWord = '$_dir/file-type.svg';
  static const String filePdf = '$_dir/sheet.svg';
  static const String markAllRead = '$_dir/check-check.svg';
  static const String noNotices = '$_dir/bell-off.svg';
  static const String inbox = '$_dir/inbox.svg';
  static const String reportFiled = '$_dir/file-plus.svg';
  static const String review = '$_dir/clipboard-check.svg';
  static const String workStarted = '$_dir/play.svg';
  static const String workHeld = '$_dir/pause.svg';
  static const String newAccount = '$_dir/user-plus.svg';
  static const String statusChange = '$_dir/refresh-cw.svg';
  static const String done = '$_dir/circle-check.svg';
  static const String tool = '$_dir/hammer.svg';
  static const String overdue = '$_dir/clock.svg';
  static const String cancelled = '$_dir/circle-x.svg';
  static const String guides = '$_dir/book-open.svg';
  static const String shortcuts = '$_dir/keyboard.svg';
  static const String tour = '$_dir/compass.svg';
  static const String password = '$_dir/lock.svg';
  static const String themeLight = '$_dir/sun.svg';
  static const String themeDark = '$_dir/moon.svg';
  static const String themeSystem = '$_dir/monitor.svg';
  static const String signOut = '$_dir/log-out.svg';
  static const String menu = '$_dir/menu.svg';
}

/// The top bar inside the inset panel, and the popovers that open from
/// it (2026-12-04). Written in on-screen pixels, as [ShellMetrics] is.
abstract final class BarMetrics {
  static const double _px = ShellMetrics._px;

  /// The bar: 64 tall, its centre level with the sidebar's mark.
  static const double height = 64 * _px;
  static const double padding = 24 * _px;
  static const double paddingCompact = 16 * _px;

  /// Between two controls, and between two groups of them.
  static const double gap = 8 * _px;
  static const double groupGap = 16 * _px;

  /// Every control in the bar is this tall; an icon button, this square.
  static const double control = 40 * _px;
  static const double controlRadius = 10 * _px;
  static const double controlPadding = 12 * _px;

  /// Icons in the bar's controls, and in a smaller place: a chevron.
  static const double icon = 18 * _px;
  static const double iconSmall = 16 * _px;

  /// Between an icon and its text; tighter, before a chevron.
  static const double iconGap = 8 * _px;
  static const double iconGapTight = 4 * _px;

  /// The thin rule between the actions and the account.
  static const double rule = 1;
  static const double ruleHeight = 24 * _px;

  /// The breadcrumb's separator, and the space either side of it.
  static const double crumbGap = 6 * _px;

  /// Narrower than this, the breadcrumb keeps the page's name alone.
  static const double crumbRoom = 200 * _px;

  /// The search field: wide, and where the bar is short of room.
  static const double searchWidth = 320 * _px;
  static const double searchWidthCompact = 240 * _px;

  /// A key cap ("/", "Ctrl K", "Esc").
  static const double kbdHeight = 22 * _px;
  static const double kbdPadding = 6 * _px;
  static const double kbdRadius = 6 * _px;
  static const double kbdIcon = 14 * _px;

  /// The unread count on the bell: a chip over its corner, in a ring of
  /// the bar's colour.
  static const double badgeHeight = 20 * _px;
  static const double badgePadding = 6 * _px;
  static const double badgeOffset = 2 * _px;
  static const double badgeRing = 2 * _px;

  /// The account button's avatar, and the space around it.
  static const double avatar = 32 * _px;
  static const double avatarLarge = 40 * _px;
  static const double accountPadding = 4 * _px;

  /// The most the name and role beside it take; longer, they are cut.
  static const double accountNameWidth = 160 * _px;

  // --- popovers ---

  /// Between the bar's control and the popover under it.
  static const double popoverGap = 8 * _px;
  static const double popoverRadius = 12 * _px;
  static const double popoverElevation = 12;

  /// A popover's list inset, and its heading's padding.
  static const double popoverInset = 6 * _px;
  static const double popoverPadding = 16 * _px;
  static const double popoverHeader = 52 * _px;

  /// Each popover's width.
  static const double searchPanelWidth = 520 * _px;
  static const double searchPanelHeight = 480 * _px;
  static const double exportPanelWidth = 344 * _px;
  static const double bellPanelWidth = 400 * _px;
  static const double bellListHeight = 440 * _px;
  static const double helpPanelWidth = 320 * _px;
  static const double accountPanelWidth = 288 * _px;
  static const double calendarPanelWidth = 296 * _px;

  /// A popover row: one line, and with a caption.
  static const double row = 40 * _px;
  static const double richRow = 56 * _px;
  static const double rowRadius = 8 * _px;
  static const double rowPadding = 10 * _px;

  /// The icon tile at a rich row's start.
  static const double tile = 32 * _px;
  static const double tileRadius = 8 * _px;

  /// An unread notice's dot.
  static const double unreadDot = 8 * _px;

  /// The theme switch in the account menu: its track and segments.
  static const double segmented = 36 * _px;
  static const double segmentInset = 3 * _px;

  /// A day in the calendar.
  static const double day = 36 * _px;

  /// The empty state's large icon.
  static const double emptyIcon = 40 * _px;

  /// Around an empty state or a spinner in a popover.
  static const double emptyPadding = 24 * _px;

  /// The bar's widths, on screen, where its controls give way: under
  /// [wide] the account shows its avatar alone; under [medium] the date
  /// keeps its icon and the search narrows; under [narrow] the search
  /// and Export keep only their icons.
  static const double wide = 1120 * _px;
  static const double medium = 960 * _px;
  static const double narrow = 760 * _px;

  /// The room a page's own controls are counted as taking when the bar
  /// picks its tier: Analytics' period and year.
  static const double pageControlsRoom = 320 * _px;
}

/// The top bar's colours (2026-12-04). The bar sits in the inset panel,
/// which follows the theme, so these read the console's theme-aware
/// colours each time rather than fixing one.
abstract final class BarColors {
  static bool get _dark => AppColors.brightness == Brightness.dark;

  static Color get surface => AppColors.surface;
  static Color get border => AppColors.border;

  /// A control's resting fill: the search field, the date.
  static Color get field => AppColors.surfaceMuted;

  /// A ghost control under the pointer, and a popover row.
  static Color get hover =>
      _dark ? AppColors.surfaceControl : AppColors.surfaceSunken;

  /// A control whose popover is open; a row picked by the keyboard.
  static Color get pressed => AppColors.surfaceControl;

  /// A field's edge under the pointer.
  static Color get fieldHover => AppColors.borderStrong;

  /// The keyboard focus ring: the console's primary, 13:1 on white.
  static Color get focusRing => AppColors.primary;

  /// The soft halo round a field being typed in: the ring's colour, faint.
  static Color get focusHalo => focusRing.withValues(alpha: _haloAlpha);
  static const double _haloAlpha = 0.16;

  static Color get icon => AppColors.textMuted;
  static Color get iconActive => AppColors.textPrimary;

  /// The icon tile at a popover row's start.
  static Color get tile => AppColors.surfaceControl;
  static Color get tileIcon => AppColors.primary;

  /// The bell's unread count.
  static Color get badgeFill => AppColors.notificationBadge;
  static const Color badgeInk = BrandColors.white;
  static Color get unreadDot => AppColors.notificationAccent;

  /// Today in the calendar, and a chosen theme.
  static Color get accentFill => AppColors.primaryFill;
  static const Color accentInk = BrandColors.white;

  static Color get danger => AppColors.error;
  static Color get popoverShadow => AppColors.topBarShadow;
}

/// The top bar's type, at on-screen sizes. Getters: their colours follow
/// the theme.
abstract final class BarText {
  static const double _px = ShellMetrics._px;

  /// A breadcrumb's earlier steps: 14/500, muted.
  static TextStyle get crumb => AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textMuted,
  );

  /// The page's own name: 15/600.
  static TextStyle get title => AppTypeScale.titleSmall.copyWith(
    fontSize: 15 * _px,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    color: AppColors.textPrimary,
  );

  /// A control's text and a menu entry: 14/500.
  static TextStyle get control => AppTypeScale.labelMedium.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textPrimary,
  );

  /// The search field's hint and the date: 14, muted.
  static TextStyle get hint =>
      control.copyWith(fontWeight: FontWeight.w400, color: AppColors.textMuted);

  /// A button's label: 14/600.
  static TextStyle get button => control.copyWith(fontWeight: FontWeight.w600);

  /// A key cap: 13/500, muted.
  static TextStyle get kbd => AppTypeScale.labelSmall.copyWith(
    fontSize: 13 * _px,
    height: 1,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textMuted,
  );

  /// A popover's heading: 15/600.
  static TextStyle get panelTitle => title;

  /// A group's name inside a popover: 13/600, muted, sentence case.
  static TextStyle get group =>
      kbd.copyWith(height: 16 / 13, fontWeight: FontWeight.w600);

  /// A row's title: 14/500; strong, 14/600.
  static TextStyle get rowTitle => control;
  static TextStyle get rowTitleStrong =>
      control.copyWith(fontWeight: FontWeight.w600);

  /// A row's second line, and quiet notes: 13, muted.
  static TextStyle get caption => AppTypeScale.bodySmall.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    letterSpacing: 0,
    color: AppColors.textMuted,
  );

  /// A notice's time: 13, fainter.
  static TextStyle get footnote => caption.copyWith(color: AppColors.textFaint);

  /// The bell's count: 13/600, white.
  static TextStyle get badge =>
      kbd.copyWith(fontWeight: FontWeight.w600, color: BarColors.badgeInk);

  /// The avatar's initials, at the size of [BarMetrics.avatar].
  static TextStyle get avatar => ShellText.avatar;
}
