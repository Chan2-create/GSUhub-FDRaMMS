# UI audit (2026-12-05)

A review of the three apps' components and layouts before the redesign:
the admin web console, the faculty and staff app, and the Utility personnel
app. Each finding names the file, what is wrong, and the planned fix. The
numbers come from a scan of `lib/` (363 Dart files). The "before" screenshots
of three representative screens are in
[`screenshots/redesign/before/`](screenshots/redesign/before/).

Nothing here changes code. Phase 2 builds the design system from it, and
Phases 3 and 4 apply it.

---

## 1. The numbers

| What | Count | Comment |
|---|---|---|
| Text styles in `app_text_styles.dart` | **211** (1,908 lines) | 143 are used in one file only; 8 are not used at all; 21 groups of styles are identical to each other (56 styles). Sizes in use: 10, 11, 12, 13, 14, 15, 16, 17, 18, 20, 22, 24, 30, 32, 40, 50. |
| Colour tokens in `app_colors.dart` | **211** (741 lines) | Many are one screen's colour under its own name (`warmHeading`, `homeTextMuted`, `personnelTitle`, `inventoryLabel`…), several are the same value twice. |
| Hard-coded colours outside the tokens | **127 distinct** | 78 of them in `admin_login_screen.dart`, 16 in `admin_sidebar.dart`, 14 in `category_chip.dart`; `Colors.white` 72 times in 25 files. |
| Font sizes set inline (outside the styles) | 25 distinct, 100+ places | 61 inline `TextStyle(...)` in the admin login alone. |
| Border radii | **42 distinct** | Mostly 12, 8, 4 and 10; also 2, 3, 5, 6, 9, 11, 13, 15, 16, 18, 20, 999. |
| Shadows | **30 distinct** | Only one (`0x0D000000, 0 1 1`) is used in more than one place. |
| Paddings | **267 distinct** `EdgeInsets` | 24, 16 and 12 dominate, but 5, 6, 7, 9, 10, 11, 13, 25, 31.5 all appear. `AppSpacing` exists but almost nothing uses it yet. |
| Button style overrides | **68** `styleFrom` calls | Buttons are styled one by one; the theme sets only a focus ring. |
| Icon styles | 192 outlined, 111 rounded, 105 filled | Three icon families side by side on the same pages. |

What the numbers mean: the apps have no type scale, no colour system beyond
per-screen colours, and no component theme, so every screen styles itself.
That is where the "plain and inconsistent" feel comes from: no one screen is
badly drawn, but no two agree.

---

## 2. Duplicated elements

| # | File(s) | What is wrong | Planned fix |
|---|---|---|---|
| D1 | `accomplishment/presentation/personnel_materials_screen.dart` (≈ lines 121, 138, 221) | A full-width **Scan to confirm / Scan to return** button on every pending tool request, and another **Scan to return** on every borrowed tool. With three tools out, the page shows up to six scan buttons. The bar's gold **+** already opens the scanner. | Phase 4: one row per tool with its facts and a single **⋮** menu (Return by scan, Report a problem, Details); one **Return tools** flow that scans them one after another; sections with counts, most urgent first. |
| D2 | `work_orders/presentation/personnel/personnel_work_order_screen.dart` (≈ 705, 743) | **Scan to Borrow a Tool** plus a **Scan to return** per borrowed tool, repeating D1 inside each work order. | Phase 4: the same row + **⋮** pattern; one tool action for the card. |
| D3 | `tools/presentation/tool_sheets.dart` (`ToolRequestCard`, `scanToReturn`) | The card takes any action widget, so each caller builds its own big button. | Phase 4: the card gets the row/menu pattern built in. |
| D4 | `stat_card.dart` (`StatCard`, `.metric`, `.kpi`), `inventory_screen.dart` (`_StatCard`), `personnel_home_screen.dart` (`_StatTile`), `dashboard_screen.dart` (`_StatusTile`) | Four ways to draw "a number with a label", each with its own padding, border, shadow and text sizes. | One `StatCard` with variants (`StatCard.metric` for a coloured accent, `StatCard.kpi` for the analytics row, a compact tile for phones); the private copies go. |
| D5 | `async_value_view.dart` (`_Empty`), `analytics_screen.dart` (`_Empty`), `personnel_home_screen.dart` (`_Empty`), `facilities_screen.dart` (`_Empty`), plus text-only empty messages in several lists | Five empty states that look different. | One `EmptyState` (icon, message, optional action) used by `AsyncValueView` and everywhere else; one `ErrorState` beside it. |
| D6 | `report_filter_bar.dart` (`_SearchField`), `my_reports_screen.dart` (`_SearchBox`), `work_order_filter_bar.dart`, `user_accounts_screen.dart`, `personnel_screen.dart`, `admin_global_search.dart` | Six search fields, three heights, two border styles. | One `SearchField` component, and the input theme for the rest. |
| D7 | `my_report_detail_screen.dart` (`_StatusPill`, `_PriorityBadge`), `request_review.dart` (`_StatusBadge`), `user_accounts_screen.dart` (`_StatusLabel`), `admin_notifications_screen.dart` and `profile_cards.dart` (`_Pill`), `admin_profile_menu.dart` (`_RolePill`) | Status and priority shown by private pills beside the shared `StatusChip` / `PriorityChip`, with their own colours. | The shared chips everywhere; one `AppBadge` (neutral, info, success, warning, danger) for the other labels. |
| D8 | `dashboard_screen.dart` (`_CountBadge`), `kanban_board.dart` (`_CountBadge`), `mobile_header.dart` (`_CountBubble`), `nav_badges.dart` | Four count badges. | One `CountBadge`. |
| D9 | `SectionCard` (console), `PersonnelCard` (Utility), `HelpSection` (Help), the faculty report page's cards, `ToolRequestCard` | Five card styles: different radius, border, shadow and a gold edge on some. | One surface family: `AppCard` (plain, outlined, tinted) used by `SectionCard`, `PersonnelCard` and the rest, with the gold edge only for "needs you" cards. |
| D10 | `report_detail_screen.dart` (`_StartReviewNote`, `_AwaitingReviewNote`), `report_assessment_panel.dart` (`_TypeChangeNote`, `_FrequencyNote`), `profile_cards.dart` (`_Note`), `admin_global_search.dart` (`_Note`), the weekly summary notice | Seven inline notices drawn seven ways. | One `InlineNotice` (info, warning, success, danger). |
| D11 | `admin_login_screen.dart` (`_HeroDashboardMockup` + `_HeroDashboardScreen` + `_HeroDashboardMetric` + `_HeroChartBar`, and `_DashboardPreview` + `_DashboardPreviewSidebar` + `_DashboardPreviewNavItem` + `_DashboardPreviewStat` + `_DashboardPreviewChart`) | **Two separate fake dashboards** on one sign-in page, each with its own sidebar, stats and bars; plus a phone mockup, feature pills, workflow steps and ten capability cards. 3,013 lines, 61 inline text styles, 78 hard-coded colours. | Phase 2: merge the two mockups into one parameterised preview, move the colours and styles to tokens, keep the look. The page also fails six tests on main (it overflows at common window heights): fix in the same pass. |
| D12 | `page_header.dart` (`PageHeader`, `PageActionButton`), `mobile_title_row.dart`, the Utility screens' own greeting headers (`personnelGreeting`) | Three page-title patterns. | `PageHeader` for the console, `MobileTitleRow` for both phone apps, sharing the type scale. |

## 3. Inconsistent styling

| # | File(s) | What is wrong | Planned fix |
|---|---|---|---|
| S1 | `lib/core/constants/app_text_styles.dart` | 211 styles, 21 groups of identical ones (e.g. `sectionTitle` = `topBarTitle` = `legendShare`; `controlText` = `paginationPage` = `fieldValue` = `formTextArea` = `formSelectText`), 8 unused. | A type scale of 10 named styles (`AppType`) and the theme's `TextTheme` built from it. The old names become aliases of the scale in Phase 2 and are replaced at their call sites in Phase 3; one-offs are removed. |
| S2 | `lib/core/constants/app_colors.dart` | Colours named after the screen they first appeared on (`warmHeading`, `homeTextMuted`, `personnelTitle`, `trackingRail`…), several the same value; no neutral scale; the console's navy `primary` (`#00236F`) and the sidebar's indigo (`#211C5E`, `#241597`) disagree. | A brand scale (indigo + gold), a neutral scale, semantic colours (success, warning, danger, info) and the per-status and per-priority pairs, light and dark. Screen-named tokens become aliases, then go. |
| S3 | `lib/shells/admin/widgets/admin_sidebar.dart` | Nine local colours (`_sidebarSurface = 0xFF211C5E`, `_sidebarSelected = 0xFF342C78`, `_sidebarHover`, `_sidebarInk`…). | Sidebar tokens in `AppColors` (`sidebarSurface`, `sidebarSelected`…), light and dark. |
| S4 | `lib/shells/admin/widgets/admin_top_bar.dart` | Local colours and a `copyWith(fontSize: 12)` over a named style. | Tokens and the type scale. |
| S5 | `lib/core/widgets/category_chip.dart` | 14 hard-coded colours, one per damage category, outside the palette and without dark values. | Category colours in `AppColors`, light and dark, AA-checked. |
| S6 | Radii (42 values) | `BorderRadius.circular(…)` with whatever number the screen wanted. | `AppRadius`: 4 (badges), 8 (inputs, buttons), 12 (cards), 16 (dialogs, sheets), full (pills). |
| S7 | Shadows (30 values) | Every card its own shadow, from none to a 40-pixel blur. | `AppShadows`: four elevations (resting card, raised/hover, menu, dialog), lighter in the dark theme where surfaces are told apart by tone. |
| S8 | Paddings (267 values) | Spacing chosen by eye. | `AppSpacing` (4, 8, 12, 16, 20, 24, 32, 40, 48), used by the shared components and the rolled-out screens. |
| S9 | Buttons (68 overrides) | Gold, navy, black, outlined-gold and tinted buttons chosen per screen; the same action looks different on two pages. | Button themes in `ThemeData`: filled (the page's one main action), tonal (secondary), outlined, text, icon; gold kept for the single most important action on a page. |
| S10 | Icons | Outlined, rounded and filled Material icons mixed on one page. | Material Icons **Rounded** throughout (the built-in font, no new package, tree-shaken in the web build). |
| S11 | Phone apps' colours | The faculty and Utility apps use their own warm and grey palettes (`mobilePageBackground` `#E2E8F0`, `warm*`, `personnel*`), unrelated to the console's. They have no dark mode. | The same tokens as the console; both apps follow the phone's light or dark setting once every screen uses the tokens (Phase 3). |

## 4. Unnecessary or confusing UI

| # | File | What is wrong | Planned fix |
|---|---|---|---|
| U1 | `damage_reports/presentation/reports_screen.dart` | A **Create report** button that is always disabled (reports come from the faculty app). It looks like a broken action. | Remove the disabled button; the page's subtitle says where reports come from. No action is lost: none existed. |
| U2 | `shells/admin/widgets/admin_top_bar.dart` | **Export data** sits in the header on every page, but exports Analytics' period only. On the Dashboard or Settings it is unclear what it exports. | Keep it in the header on Analytics, where its period selector is; elsewhere it stays in the command palette (Ctrl+K, "Export analytics as …"). Listed as a moved action. |
| U3 | `dashboard/presentation/dashboard_screen.dart` | Three stat cards, a status breakdown and a closed-out list all count reports, in four visual styles; the sync line ("Connecting…") competes with the period buttons. | One row of stat cards in the new style, the breakdown as a single card, the sync status as a quiet caption. Same numbers, same links. |
| U4 | `shells/admin/widgets/admin_footer.dart` | "Support contact not set yet: add it in Settings" on every page, in link colour. | Kept, as a muted caption; it disappears once the contact is set. |
| U5 | `dashboard/presentation/requestor_home_screen.dart` | A greeting card, an overview banner and the recent list each with a different edge, radius and shadow; the banner's counts sit on a photo wash at low contrast. | A greeting header, the counts as three readable stat tiles, the recent reports as one list card. |
| U6 | `work_orders/presentation/personnel/personnel_work_order_screen.dart` | The status card is a large brown pill; the place card, tasks, materials, tools and completion form each have their own header style; "Upload Proof" repeats on every task. | A compact status header with the next step, one section style, the per-task upload kept but as an icon button in the task row. |
| U7 | `features/auth/presentation/admin_login_screen.dart` | The sign-in card competes with a marketing page below it (two dashboard mockups, ten capability cards). | Phase 3: the sign-in first and clear; the overview below it kept, lighter. |

## 5. Components to create or merge

New (in `lib/core/widgets/` unless noted):

- `AppType` (type scale) in `lib/core/constants/app_typography.dart`, and the extended `AppColors`, `AppSpacing`, `AppRadius`, `AppShadows`, `AppMotion` tokens.
- `AppCard` (plain, outlined, tinted; optional accent edge), under `SectionCard` and `PersonnelCard`.
- `EmptyState` and `ErrorState` (merging D5), used by `AsyncValueView`.
- `InlineNotice` (merging D10).
- `AppBadge` and `CountBadge` (merging D7, D8).
- `SearchField` (merging D6).
- `IconTile` (the tinted rounded square behind a card's icon).

Refreshed, with their APIs kept: `StatCard` (absorbing D4), `SectionCard`,
`PageHeader`, `StatusChip`, `PriorityChip`, `CategoryChip`, `AppDataTable`,
`FilterSelect`, `RowMenu`, `Skeleton`, `TablePagination`, `Breadcrumbs`,
`ConsoleTabs`, `AsyncValueView`.

Theme (`lib/app.dart`): colour scheme, text theme, buttons, inputs, chips,
cards, dialogs, menus, tooltips, data tables, navigation bars, segmented
buttons, switches, checkboxes, snack bars, dividers; light and dark.

## 6. Already broken on main

Six tests fail on `main` (5b4b08a) before any of this work: the admin login
restyle (19dab1f) overflows its layout by 26–94 pixels at the window sizes
the tests use (`app_router_test`, `admin_login_screen_test`, `app_test`,
`dark_theme_test`). The Phase 2 review of that file fixes it.
