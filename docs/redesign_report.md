# UI/UX redesign: final report

Branch `feature/redesign`, December 5, 2026. Six phases, one or more commits
each. No feature was removed. Every action that existed before is still
there; the ones that moved are listed below.

Final screenshots of every main screen, light and dark, phone and desktop:
[docs/screenshots/redesign/final/](screenshots/redesign/final/) (116 images).
Redraw them with:

```
flutter test tool/screenshots/all_screens_test.dart --update-goldens --dart-define=SHOTS_DIR=docs/screenshots/redesign/final
```

## What each phase did

1. **Audit** (67a7dd6). [ui_audit.md](ui_audit.md) counts what the redesign
   had to tidy up: 211 text styles, 127 hard-coded colours, 42 corner radii,
   30 shadows, three icon families. It also lists the duplicated widgets
   (D1–D11) and the confusing spots (U1–U6).
2. **Design system** (bd6cb97). Colour, type, spacing, radius, shadow and
   motion tokens, with dark values, and one Material theme for all three
   apps, keeping the navy and gold. Shared widgets: AppCard, EmptyState,
   InlineNotice, AppBadge, SearchField and others. Applied first to the
   console Dashboard, the faculty Home and the Utility work order. See
   [design_system.md](design_system.md). The admin sign-in page's six
   failing tests pass again.
3. **Rollout** (73842f6, bf91b1e, 569ee37). Rounded icons everywhere, every
   text style on the type scale, radii and shadows on tokens, duplicated
   widgets merged. Three confusing spots fixed: U1 Create report, U2 Export
   data and U4 the footer. Both phone apps now follow the phone's light or
   dark setting.
4. **Utility Materials & Tools** (f8f239c). The tab used to show a
   full-width scan button on every tool. It now has sections with counts,
   with the urgent items first, and one ⋮ per row that opens a
   thumb-sized sheet of that row's actions.
5. **Six steps from GSU's paper forms** (f20ed02): diagnosis, on hold with
   a reason, issuing and returning materials, the requestor's "Conformed
   by" (fixed / not fixed, auto-confirm after 3 working days), workmanship
   words beside the stars, and an optional Date needed. One migration
   (`20261205120000_workflow_additions.sql`) with 49 database tests.
   Paragraphs for Chapter 3 are in
   [manuscript_updates.md](manuscript_updates.md).
6. **Final check** (this commit). I went through every screen of the three
   apps, light and dark, phone and desktop, and compared the actions on
   each screen before and after. Two things fixed, both listed below.
   Final screenshots taken.

## Actions that moved

| Action | Where it was | Where it is now |
| --- | --- | --- |
| Export data (CSV / Excel / PDF) | Console top bar, on every page | Analytics page header, next to the period it exports; from any page, the command palette ("Export analytics as CSV / Excel / PDF") |
| Create report | Damage Reports header (always disabled) | Removed: it never did anything. Reports are filed from the faculty app, and the page subtitle now says so |
| Support contact | Console footer, plain text | The same footer line, now a link to Settings |
| Scan to confirm (a tool GSU set aside for you) | Utility › Materials & Tools, full-width button on each request card | Same card, ⋮ › **Confirm by scanning** (tapping the card opens the same sheet) |
| Scan to return (a borrowed tool) | Utility › Materials & Tools, button on each tool; and on the work order page's tool list | ⋮ on the tool's row › **Return by scanning**, on both pages. New: **Return tools** at the top of the tab returns several tools, one scan after another |
| Add Material (record what was used on a job) | Utility › Materials & Tools, button under each job | ⋮ on the job › **Record a material used** (also **Request materials** there) |
| Open a job's work order | Utility › Materials & Tools, tap the job's title | ⋮ on the job, or tap the row › **Open work order** |
| Rate this service | Faculty report page, at the very bottom | Faculty report page, right under the progress steps, after "Is it fixed?" |

New actions, not moved: Put on hold / Resume work and Record diagnosis
(Utility work order; Resume also on the console), Return unused (Utility work
order, issued materials), Issue (console, pre-assigned materials), Reopen for
rework (console report page, when the requestor says not fixed), It's fixed /
Not fixed (faculty report page), Date needed (faculty report form), Report a
problem / View details on a tool (Utility ⋮), and Change amount / Remove on a
recorded material (Utility Materials & Tools; already on the work order page).

Checked by script: every button, menu item, sheet item and tooltip label in
`lib/` at 5b4b08a (before) and at f20ed02 (after). Labels before 162, after
183. Only three are gone: "Scan to confirm" and "Scan to return" (now the ⋮
items above), and "Scanned code", which was a page title and is still there.

## What I decided myself

- **Screenshots** come from Flutter's own renderer (golden tests), not a
  browser, so they are the same on every machine and cover all three apps.
- **Dark mode:** the phone apps follow the phone's setting. The two sign-in
  pages stay light, as the console's always has. The console keeps its own
  choice (light, dark or as the computer is set) in the account menu and the
  command palette.
- The admin sign-in success dialog **continues by itself after 1.2 s**.
  Without this, six tests failed on main.
- The admin sign-in page, the sidebar and the two bottom bars **keep their
  drawn styles**. The sign-in page's two fake dashboards (audit D11) were
  not merged into one; its colours and card grids were.
- **Upload Proof** keeps its text label on each task instead of becoming a
  bare icon (audit U6). The word says what the button does; an icon alone
  would not.
- **Report a problem** on a tool returns it in poor condition, so it goes
  to repair as before, and asks what is wrong.
- **Hold reasons** are picked from four (parts, equipment, access, other)
  and stored as text ("Parts not available: …"). Tasks are locked while on
  hold. An administrator can resume from the console too.
- **Issuing** is done at the console. Stock comes off when material is
  issued, and filing the report deducts only what goes beyond what was
  issued.
- **Reopen for rework** is offered only when the requestor says not fixed.
  It sends the work order back to In Progress and clears its sign-off time.
- **Old completed reports** are marked "confirmed automatically" by the
  migration, without notifications, so the first hourly sweep does not
  notify every past requestor.
- **Rating words** (Outstanding … Poor) go on all three star rows. Exports
  gain "Workmanship rating" (service quality) and "Overall rating".
- The faculty status pill says **On Hold**. Timeline steps read "Work
  submitted for review", "Approved and signed off", "Confirmed by
  requestor" and "Rated".
- **Phase 6:** "Is it fixed?" and the rating now come first on the faculty
  report page; they used to be about three screens down. On the Utility
  work order, the hold reason shows once, not twice.

## Left unfinished, and why

- **The migration is not on the live database.** Run `supabase db push`
  before deploying the apps. Until then the new steps fail on live.
- **Preventive maintenance is not built.** It waits for your adviser's OK.
- **The manuscript paragraph names three forms**, but I only had the Work
  Order Form's fields. Check the Observation Report and PM card parts of
  [manuscript_updates.md](manuscript_updates.md) before pasting.
- **The console's stat cards on a phone** stack one per row, so the reports
  list starts lower down. Nothing is cut off. Two columns would wrap values
  like "3.2 days" at that width, so I left them.
- **₱ shows as a box in the screenshots only.** The fonts bundled for tests
  lack the glyph; the apps on a device draw it.
- **"Facility not recorded"** on the Utility screenshots comes from the test
  data, which has no facility on that job. It is not a bug.

## Test results (December 5, 2026)

- `flutter analyze`: no issues.
- `flutter test`: 1617 passed, 9 skipped (the same 9 were skipped before the redesign).
- Supabase tests (`supabase/tests/`, run with `node tool/sql_tests/run.mjs`):
  30 files, 1056 / 1056 passed.
- Screenshot harness: 116 / 116 drawn, with no overflow or layout errors.
