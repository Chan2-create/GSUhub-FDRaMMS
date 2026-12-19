# GSUhub design system

How the admin console, the faculty app and the Utility app are meant to look,
and where each piece lives in the code. Start here before you build a screen
or change how one looks.

It builds on the groupmates' redesign of the sidebar and header (commit
`3a67920`) and the sign-in page with the campus photo (`19dab1f`): the same
navy and gold and the same Poppins headings, made into tokens every screen
draws from. The audit that led to it is in [ui_audit.md](ui_audit.md).
Screenshots are in [screenshots/redesign/](screenshots/redesign/).

## Rules that come first

1. **Use a token, never a raw value.** Colours from `AppColors`, text from
   `AppType`, space from `AppSpacing`, corners from `AppRadius`, shadows from
   `AppShadows`, timing from `AppMotion`. A `Color(0x…)`, a `TextStyle(…)` or
   a bare number in a screen is a bug to fix, not a style.
2. **Use a shared widget, never a private copy.** If two screens need the same
   card, chip, notice or empty state, it belongs in `lib/core/widgets/`.
3. **Never say something with colour alone.** A status, a priority or a damage
   type always shows its word, and an icon where there is room. Colour helps
   people scan. It is never the only signal.
4. **Light and dark both work.** Every themed colour is a getter that picks its
   dark value when `AppColors.brightness` is dark. Check a new screen in both.
5. **Respect reduced motion.** Every animation's length goes through
   `motionDuration(context, …)`, which returns zero when the phone or browser
   asks for less motion (`MediaQuery.disableAnimationsOf`).
6. **Readable and reachable.** Text at WCAG AA (4.5:1), field outlines at
   3:1, a visible focus ring on everything you can tab to, and tap targets of
   at least 48 × 48 on the phone apps. `test/unit/core/design_tokens_test.dart`
   checks the colours.

## Colour

`lib/core/constants/app_colors.dart`

### Brand

| Token | Light | Dark | Use |
|---|---|---|---|
| `primary` | `#2D2683` | `#A8A2EA` | Links, selected tabs, focus rings, icons that act |
| `primaryFill` | `#2D2683` | `#4A42C0` | Filled buttons; text on it is `onPrimary` (white) |
| `primaryTint` | indigo 50 | `#201E45` | A selected row, a hovered item |
| `primaryTintStrong` | indigo 100 | `#2A2760` | Icon tiles, a pressed item |
| `accentGold` | `#C8960C` | same | The gold rule under the header, the sidebar's open page, the faculty app's [+] |
| `accentGoldInk` | gold 700 | gold 400 | Gold **text**: the plain gold is too light to read on white |
| `accentGoldSoft` | gold 100 | `#3A2E0D` | A finished task, a gold highlight behind text |
| `brandPanel` | `#2D2683` | `#211C5E` | A navy panel under white text (the report form's sections). Never `primary` as a fill: it turns light in dark mode |
| `onAccentGold` | black 72% | same | Text on a gold fill |

Gold is an accent: a rule, a marker, one button. It is never a page or card
background, and never a second brand colour.

The full scales are `indigo50`…`indigo950`, `gold50`…`gold700` and
`neutral0`…`neutral900`. Screens use the named tokens above and below. The
scales are what those tokens are made from.

### Surfaces, lines and text

| Token | Light | Dark | Use |
|---|---|---|---|
| `pageBackground` | `#F6F6FB` | `#0D0C1C` | Behind everything |
| `surface` | white | `#161530` | Cards, tables, fields |
| `surfaceRaised` | white | `#1E1D3D` | Dialogs, menus, sheets |
| `surfaceMuted` | `#F7F7FB` | `#1C1B38` | Table headers, sunken panels |
| `borderSubtle` | `#EEEEF5` | `#232142` | Lines inside a card |
| `border` | `#E2E2EC` | `#2D2B4D` | A card's edge |
| `borderStrong` | `#CBCBD9` | `#3D3A60` | Dividers that must show, toggles |
| `inputOutline` | `#8A8AA0` | `#6E6B96` | A field's edge (3:1, WCAG 1.4.11) |
| `textPrimary` | `#17172B` | `#EDECF8` | Headings, values, row titles |
| `textSecondary` | `#45455C` | `#C9C7DD` | Body text |
| `textMuted` | `#5A5A73` | `#AEACC8` | Captions, labels, timestamps |
| `textFaint` | `#686882` | `#9E9BBC` | Placeholders, the least important text |

All four text greys pass 4.5:1 on `surface` and on `surfaceMuted`.

### Meaning

| Token pair | Use |
|---|---|
| `success` / `successFill` | Done, available, confirmed |
| `warning` / `warningFill` | Needs attention, due soon, low stock |
| `danger` / `dangerFill` | Overdue, rejected, critical, errors, destructive buttons |
| `info` / `infoFill` | Neutral notices, help |

The ink reads at 4.5:1 on its own fill and on a card, in both themes.

### Status, priority and damage type

Each report status, priority and damage type has its own colour pair and icon,
kept in one place so it reads the same in all three apps:

- Status: `StatusChip` (`status_chip.dart`). The colours are listed in
  `status_look_test.dart`.
- Priority: `PriorityChip` (`priority_chip.dart`).
- Damage type: `CategoryChip.colorsOf` and `CategoryChip.iconOf`
  (`category_chip.dart`), using `category{Electrical,…}{Fill,Ink}`.

Always use these widgets or their `colorsOf` functions. Never pick a colour
for a status by hand.

### The sidebar

The console's sidebar stays navy in both themes. Its colours are the
`sidebar*` tokens (`sidebarSurface`, `sidebarSelected`, `sidebarInk`,
`sidebarMuted`, `sidebarDivider`…), which `admin_sidebar.dart` used to keep
to itself.

### The sign-in page

The sign-in page is always light, whatever theme is chosen. Its colours are
a private palette, `_Ink`, at the top of `admin_login_screen.dart`.

## Type

`lib/core/constants/app_typography.dart` (`AppType`)

Poppins for headings, Public Sans for everything you read, Roboto Mono for IDs.

| Style | Font | Size / line | Weight | Use |
|---|---|---|---|---|
| `display` | Poppins | 30 / 38 | 600 | A dashboard's big numbers |
| `headline` | Poppins | 24 / 32 | 600 | A page's title |
| `title` | Poppins | 17 / 24 | 600 | A card's or section's title |
| `subtitle` | Public Sans | 15 / 22 | 600 | A row's main line, a header's title |
| `bodyLarge` | Public Sans | 15 / 22 | 400 | Reading text on the phone apps |
| `body` | Public Sans | 14 / 20 | 400 | Most text |
| `bodySmall` | Public Sans | 13 / 18 | 400 | Captions, timestamps, help |
| `label` | Public Sans | 14 / 20 | 600 | Buttons, field labels, tabs |
| `caps` | Public Sans | 12 / 16 | 600, spaced | Chips, table headings, eyebrows |
| `mono` | Roboto Mono | 13 / 18 | 500 | `#RPT-0101`, `#WO-1` |

Each style carries its usual colour (for example `body` is `textSecondary`).
Change the colour with `copyWith(color: …)`. Do not change the size. If no
style fits, the scale needs a new style, so add it here.

`AppType.textTheme()` feeds Material's text theme, so Material widgets
(buttons, fields, dialogs) use the same fonts without being told.

`lib/core/constants/app_text_styles.dart` holds the older per-screen styles.
Screens move off it onto `AppType` as Phase 3 rolls out, and it shrinks as
they do.

## Space, corners, shadows

`lib/core/constants/app_spacing.dart`

- **Spacing** (`AppSpacing`): `xxs` 2, `xs` 4, `sm` 8, `md` 12, `lg` 16,
  `xlSm` 20, `xl` 24, `xxl` 32, `xxxl` 40, `huge` 48. Cards are padded
  `card` (20) or `cardCompact` (16). The gap between cards is `gap` (16).
- **Corners** (`AppRadius`): `sm` 4 (tiny marks), `md` 8 (buttons, fields,
  chips that are not pills), `lg` 12 (cards), `xl` 16 (dialogs, sheets),
  `full` (pills). Each also comes as a ready `BorderRadius`: `small`,
  `medium`, `large`, `xLarge`, `pill`.
- **Shadows** (`AppShadows`): `resting` for cards on the page, `raised` for
  a hovered card, `floating` for menus and the bottom bar, `modal` for
  dialogs. Dark mode uses deeper, softer shadows. Prefer a border to a shadow.
  Most cards have both, and the shadow is faint.

## Motion

`lib/core/widgets/motion.dart` (`AppMotion`)

- `fast` 120 ms (hover, press), `base` 180 ms (most changes), `slow` 260 ms
  (a panel opening).
- `enter` (ease-out) for things appearing. `move` (ease-in-out) for things
  moving.
- Always `motionDuration(context, AppMotion.base)`, never a bare `Duration`,
  so reduced motion turns it off.
- Page changes use the theme's `ReducedMotionTransitions`.

## Icons

Material **Rounded** icons (`Icons.*_rounded`), one style throughout. Today
the code still mixes rounded, outlined and plain icons. Each screen moves to
rounded as Phase 3 reaches it, so use rounded in anything new.
24 px in buttons and navigation, 20 px in fields and rows, 16 or 13 px inside
chips. An icon that only decorates is wrapped in `ExcludeSemantics`. An icon
button always has a `tooltip`, which is also what a screen reader says.

The design's SVG icons were drawn in the light theme's colours.
`themedSvgColors` (`themed_svg.dart`) maps them for dark mode.

## The theme

`lib/core/theme/app_theme.dart` (`buildAppTheme(brightness)`), used by
`GsuhubApp.theme` in `lib/app.dart`.

It styles Material's own widgets so screens rarely need a `style:` at all:
filled, outlined, text and icon buttons (8 px corners, at least 64 × 40, a
2 px focus ring in `primary`), fields (filled `surface`, `inputOutline` edge,
a 2 px `primary` edge when focused, `danger` on error), checkboxes, switches,
chips, cards, dialogs (16 px corners, `surfaceRaised`), bottom sheets, menus,
tooltips (shown at once), snack bars (floating), dividers, list tiles, data
tables, progress bars, the navigation bar, tabs and scroll bars.

If a widget needs a `style:` to look right, check whether the theme should
change instead.

### Which theme each app uses

- **Console**: the account menu's Light / Dark / System choice
  (`theme_choice.dart`), remembered per browser.
- **Sign-in pages** (the console's and the phone apps'): always light.
- **Faculty and Utility apps**: the phone's own light or dark setting
  (`phoneAppsFollowSystemThemeProvider` in `app.dart`, which a test can
  override to hold them light).

## Components

All in `lib/core/widgets/`. Reach for these before writing a new one.

| Widget | File | Use it for |
|---|---|---|
| `AppCard` | `app_card.dart` | Any card. Tones: `plain`, `outlined`, `tinted`, `sunken`. An `accent` edge colour, an `onTap` with hover lift and focus. |
| `IconTile` | `app_card.dart` | The rounded square behind a card's icon |
| `SectionCard` | `section_card.dart` | A titled card with a header row (the console's panels) |
| `StatCard` | `stat_card.dart` | Dashboard numbers. An `alert` shows a warning edge and a badge, not colour alone. |
| `PageHeader`, `PageActionButton` | `page_header.dart` | A console page's title, subtitle and main actions |
| `StatusChip` | `status_chip.dart` | A report or work order's status: word, icon and colour |
| `PriorityChip` | `priority_chip.dart` | A priority, with its word |
| `CategoryChip` | `category_chip.dart` | A damage type, with its icon |
| `AppBadge` | `badges.dart` | A small label with a meaning (`success`, `warning`…) |
| `CountBadge` | `badges.dart` | A number on a tab or a bell |
| `EmptyState` | `feedback_states.dart` | "Nothing here yet", with an optional action |
| `ErrorState` | `feedback_states.dart` | A failed load, with **Try again** |
| `InlineNotice` | `feedback_states.dart` | A notice inside a page: info, success, warning, danger |
| `AsyncValueView` | `async_value_view.dart` | A list's three states: loading (a spinner, or the skeleton you pass as `loading`), error → `ErrorState`, empty → `EmptyState` |
| `Skeleton`, `SkeletonBox`, `SkeletonLine` | `skeleton.dart` | Loading placeholders |
| `SearchField` | `search_field.dart` | Every search box (it has a clear button) |
| `FilterSelect` | `filter_select.dart` | A filter drop-down above a table |
| `AppDataTable`, `TablePagination` | `app_data_table.dart`, `table_pagination.dart` | The console's tables |
| `RowViewButton`, `RowMenuButton` | `row_menu.dart` | A table row's View button and its ⋮ menu: one menu, not a row of buttons |
| `ConsoleTabBar`, `ConsoleTabPages` | `console_tabs.dart` | Tabs on a console page, with counts |
| `BackLink` | `back_link.dart` | Back to the list a detail page came from; the top bar shows where it sits |
| `showWorkingDayPicker` | `working_day_picker.dart` | Picking a date that skips weekends and holidays |
| `PressScale` | `press_scale.dart` | The small press-down on tappable cards |

## Building a screen

1. Lay it out with `AppSpacing`. Cards are `AppCard` or `SectionCard`, 16
   apart.
2. Title the page with `PageHeader` on the console, or the phone app's title
   row on the phone.
3. Give each list its loading, empty and error states (`AsyncValueView`).
4. One main action per page or card, as a filled button. Everything else is
   an outlined or text button, or goes in a ⋮ menu (`RowMenuButton`).
5. Check it at 360 px wide, on a tablet and on a wide screen, in light and
   dark, with the keyboard (Tab, Enter, Esc), and with reduced motion on.

## Screenshots

Two harnesses in `tool/screenshots/` draw the apps with their real fonts,
icons and shadows, from the same sample data the tests use (no account or
database is touched):

- `redesign_shots_test.dart`: the three checkpoint screens and the sign-in
  page, before and after.
- `all_screens_test.dart`: every screen of the three apps, light and dark;
  the console at a desktop and a phone width.

```
flutter test tool/screenshots/all_screens_test.dart --update-goldens \
  --dart-define=SHOTS_DIR=docs/screenshots/redesign/final
```

The peso sign shows as a box in these pictures only: none of the bundled
fonts has it, and a test has no system font to fall back on, as a phone or
browser does.
