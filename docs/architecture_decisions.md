# Architecture Decisions

Scope: WBS Objective **1.A** — "Set up project architecture, development
environment, and version control for the web and mobile components"
(`GSUhub_WBS_Simplified`, which supersedes the earlier, more granular WBS
this project started from). This document records every non-obvious
decision made while scaffolding, and flags where a decision was made in
the absence of a source document that should normally have settled it.

This ADR was originally written for the old WBS's Objective 1.1(a)
(Admin-web-only scaffolding) and has been rewritten here to cover the
full 1.A scope: three shells, a shared service layer, and version
control. Where something below says "carried forward," it was true under
1.1(a) and remains true now.

## 0. `GSUhub_Development_Plan.md` was not available (carried forward)

Neither this objective's brief nor the previous one's ever had this file
attached, despite both citing it as authoritative for the exact folder
layout, the report-lifecycle state machine, the Firestore collection
list, composite indexes, and two "known blockers" (conflicting priority
weights; an undefined criterion-rating source). The project directory was
also empty at the very start of this work.

Per explicit instruction (twice now), this build proceeds from the
**capstone manuscript** and the **current WBS** only. The two known
blockers are still not resolved — they don't block this objective, and
`PrioritizationWeights` (§6) stays overridable rather than hardcoded
specifically so a later classification/prioritization objective can
resolve them without touching this layer.

If `GSUhub_Development_Plan.md` turns up later and disagrees with a
decision below, that document should win.

## 1. Toolchain

Three pieces of toolchain were missing on this machine and were installed
over the course of this and the prior session, all before writing or
verifying any code:

- **Flutter 3.47.4 (stable) / Dart 3.13.3** → `C:\flutter`, added to user
  `PATH`. Analytics disabled, web support enabled.
- **Git 2.55.0** → `C:\Program Files\Git`. Required by Flutter's own
  tooling (`dart format`, `flutter --version` etc. shell out to git
  internally on Windows) — without it, even `dart format .` fails.
- **Eclipse Temurin JDK 17**, **Android SDK cmdline-tools**,
  **platform-tools**, **platforms;android-35**, and
  **build-tools;35.0.0** → `C:\Android\sdk`, `ANDROID_HOME` /
  `ANDROID_SDK_ROOT` set, `flutter config --android-sdk` pointed at it.
  The machine's only pre-existing Java was an Oracle **JRE 8**, too old
  for a modern Android Gradle Plugin build (JDK 17 is required).

  **Worth flagging for the rest of the team:** the *current* Android SDK
  cmdline-tools release (revision 16111833) ships a new "Android CLI"
  (`android.exe`) that replaces `sdkmanager` — and on this machine it
  reliably **crashes with a native stack-buffer-overrun** (exit code
  `-1073740791`) on any operation touching the `platforms` package
  category, whether invoked directly or via the `sdkmanager.bat`
  compatibility shim. `platform-tools` alone installs fine through it;
  `platforms;android-35` does not. The workaround was to download an
  **older cmdline-tools release (revision 11076708)** side-by-side and
  use its classic, Java-based `sdkmanager.bat` for the platform and
  build-tools install — that one worked without issue. If a teammate's
  `flutter build apk` mysteriously can't find an Android platform after
  what looks like a successful `sdkmanager` run, this is why: check
  whether their `sdkmanager` silently crashed after printing partial
  output. The old cmdline-tools zip does **not** need to stay installed
  permanently — the platform/build-tools it wrote into `C:\Android\sdk`
  are what matter; the tool that wrote them is disposable.

- **Chrome is not installed**; **Edge** substitutes for web verification
  (`flutter run -d edge`) — both Chromium-based, and `flutter create`
  doesn't depend on either being present to generate the `web/` folder.

Project scaffolded via `flutter create --platforms=android,web` — no iOS
or desktop platform folders, per manuscript §3.2 ("Android 8.0 and above
... accessible through standard web browsers").

## 2. Three shells, one router, one backend

One Flutter project (`gsuhub`) serves all three roles. Within it, routing
is **one `GoRouter` instance, path-prefixed** (`/admin/*`, `/staff/*`,
`/personnel/*`) rather than three separate entry points with independent
routers (e.g. `main_admin.dart` / `main_staff.dart` /
`main_personnel.dart`, built via `flutter run --target=...`).

This was an explicit choice between two real options, not a default:

- **Chosen — one router, path-prefixed:** simplest to scaffold and test
  now; all three shells' routes exist in one binary, and role-based
  access (built in 2.A) restricts which prefix a signed-in user can
  reach at runtime rather than at build time.
- **Rejected — separate entry points per shell:** would keep the admin
  web build from bundling mobile-only shell code and vice versa, at the
  cost of three build targets and three router configs to keep in sync
  this early in the project. Worth revisiting if bundle size or build
  separation becomes a real problem later — nothing about the current
  structure prevents splitting `app_router.dart`'s three sections into
  separate files/routers if that becomes necessary.

Each shell (`lib/shells/admin/admin_shell.dart`,
`lib/shells/requestor/requestor_shell.dart`,
`lib/shells/personnel/personnel_shell.dart`) is currently just
`Widget build(context) => child;` — a `ShellRoute` outlet with no layout,
no nav chrome. Real layout is 2.A (admin) and the corresponding mobile
objectives (3.x, 5.x).

## 3. The Shared Backend Contract

This is the rule set that makes the three shells cohere into one system
instead of three unrelated apps that happen to share a repo. It is
enforced by structure now and must be enforced by review discipline
later, since Dart has no way to make "don't import this package here"
a compile error project-wide.

1. **No shell talks to Firebase directly.** All Firebase access goes
   through `lib/core/services/` — see §4. A shell (or a `features/`
   module) that imports `cloud_firestore`, `firebase_auth`,
   `firebase_storage`, or `firebase_messaging` is a bug, full stop.
2. **`lib/core/` is platform-agnostic.** Nothing under it may import
   anything web-only or mobile-only (`dart:io`, `dart:html`, a
   file-picker plugin, etc.). The service *interfaces* in
   `core/services/` reflect this: `StorageService.uploadFile` takes raw
   `Uint8List` bytes rather than a platform-specific file type, precisely
   so it stays callable from both the web and mobile shells.
3. **Collection path strings live in exactly one file** —
   `lib/core/constants/table_names.dart`. No collection name should
   ever appear as a string literal anywhere else in the codebase.
4. **One shared lifecycle enum.** All three shells and every feature
   import the same `ReportStatus` (and `WorkOrderStatus`, `PriorityLevel`,
   `UserRole`) from `lib/core/enums/`. Never a shell-local copy, never a
   raw string standing in for a status.
5. **Shells own presentation only.** No business logic — classification,
   scoring, duplicate detection, inventory deduction, whatever — belongs
   in `shells/`. That logic lives in `lib/features/<name>/` and is called
   through the service interfaces.

A PR that violates any of these is a PR to send back for rework, not a
style nitpick — see the checklist in
`.github/pull_request_template.md`.

## 4. Service layer: abstract interfaces only

`lib/core/services/` defines four `abstract interface class`es —
`AuthService`, `FirestoreService`, `StorageService`,
`NotificationService` — with **zero implementations**. This is the
explicit line this objective was told not to cross: 1.A defines the
*contract*, concrete `Firebase*Service` implementations that actually
call Firebase are Objective 1.C's job, once 1.C has configured the actual
Firebase project to call.

Two of these interfaces needed a minimal supporting type to be
expressible at all, and both were kept deliberately thin to avoid
crossing into 1.B (data model) territory:

- `AuthService` introduces `AuthUser` (uid, email, role) — the identity
  subset routing/RBAC needs, **not** the full `users/{uid}` profile
  document. The full user model belongs to 1.B.
- `FirestoreService` is generic and collection-path-based
  (`getDocument<T>({collectionPath, documentId, fromMap})` etc.) rather
  than typed per entity, so it never needs to know what a
  `damage_reports` document looks like. `NotificationService.onMessage`
  similarly returns a loose `Map<String, dynamic>` payload rather than a
  typed notification model.

If a future edit to any of these four files ends up naming a Firestore
*field* (as opposed to a collection path) or hardcoding a concrete entity
type, that edit has drifted into 1.B and should be reconsidered.

## 5. Routing and the guard stub

`route_paths.dart` holds path constants for all three shells, each
annotated with the WBS sub-objective that owns its real screen (2.A/B/C,
3.A/B/C, 5.A/B/C). `route_guards.dart`'s `AppRouteGuard` is wired into
`GoRouter.redirect` as a single chokepoint across all three shells, but
always returns `null` — no enforcement yet. It's a class (not a bare
function) specifically so 2.A can inject an `AuthService` into it without
changing `app_router.dart`'s call site.

The root path `/` redirects to `/admin/dashboard` as a placeholder
default — arbitrary, and called out as such in the code comment. Once
2.A implements auth, root should redirect based on the signed-in user's
`UserRole` instead of always landing on the admin shell.

## 6. Config layer and the two known blockers (carried forward)

`AppConfig` holds a `PrioritizationWeights` value object defaulting to
manuscript Table 3.2 (Severity 0.40 / Safety Risk 0.30 / Frequency 0.20 /
Location Importance 0.10). `PriorityLevel` (the enum) only encodes the
**score-to-level thresholds** from Table 3.5, which the manuscript states
as fixed; the **weights** are configuration, overridable once a later
objective resolves:

- a conflicting statement elsewhere about what the weight values should
  be, and
- no stated source for who assigns the 1-4 criterion ratings that feed
  the formula, or when.

Both were resolved by Chris for Objective 4.B (see §18): the formula's
weights, and the administrator rates in review.

`Env` distinguishes development/production via `dart.vm.product` (set
automatically by the build tooling) plus an optional
`--dart-define=IS_PRODUCTION` override.

## 6b. Firebase wiring (Objective 1.C)

> Since Objective 1 the data is in Supabase (§21). The start-up result,
> the emulator default and the call guard below still hold, for Auth;
> the transactions moved into database functions.

The Firebase project `gsuhub-dorsu` is live (Spark plan, `asia-southeast1`).
Details and the console checklist are in `docs/firebase_setup.md`; the
local workflow is in `docs/local_setup.md`. Decisions worth recording:

**Startup is a sealed result, not an exception.**
`FirebaseInitializer.initialize` never throws; it returns success (with
the four Firebase handles) or failure (with a summary and technical
detail). `main.dart` switches on it and renders `StartupErrorScreen`
rather than letting an exception escape `main`, which in Flutter means a
white screen and a cause the user cannot see.

**Emulator mode is the debug default, and visible.** 1.C first made it
opt-in, on the reasoning that a developer who forgot to start the
emulators should see diagnosable errors. That traded the wrong risk:
`gsuhub-dorsu` is the only project the team demos from, and an opt-in flag
meant a forgotten one wrote test records into it. Development builds now
use the emulators unless `--dart-define=USE_LIVE_FIREBASE=true` is passed;
release builds use the live project unless `USE_EMULATOR=true` forces the
emulators, and both flags together refuse to start. The orange EMULATOR
banner still marks the mode, and a debug build on the live project prints
a warning at startup.

**One choke point for errors.** `FirebaseCallGuard` applies timeout,
retry-on-transient-only, and `FirebaseErrorMapper` translation to every
call. A single method that forgot its own try/catch would leak Firebase
types past the service boundary and break the Shared Backend Contract; the
guard makes that impossible rather than merely discouraged. Retries are
restricted to transient codes — retrying `permission-denied` only delays
the error the user needs to see.

**`FirestoreServiceImpl.raw` is a deliberate seam.** Repositories need
Firestore's query builder and transactions; reinventing those behind the
generic interface would be a large, leaky abstraction that still could not
express everything. The raw handle is exposed to repositories only, which
keeps the boundary where it matters — shells and features talk to
repositories, never to Firestore.

**Invariants are enforced in transactions, not just documented.** 1.B
specified three; 1.C implements them:
- Accomplishment submission writes the report and all its `consumption`
  ledger entries atomically, validating every stock level before writing
  anything.
- `recordTransaction` computes the new balance from the value read *inside*
  the transaction, never from the caller's figure.
- Tool borrow/return flips status, holder and loan record together.
- `WorkOrderRepository.setStatus` re-reads the current status and rejects
  transitions the enum's table disallows, rather than trusting the caller.
- `TaskRepository.setStatus` adjusts `users.activeTaskCount` in the same
  transaction, using `FieldValue.increment` so concurrent assignments
  cannot lose a count.

**Android `minSdk` is pinned to 26**, not tracked from
`flutter.minSdkVersion`. The manuscript promises Android 8.0+ (§1.5,
§3.4); letting Flutter's rising default silently drop that would
contradict the approved scope.

**No project-specific values are committed.** The VAPID key, emulator
host/ports and environment flag all arrive via `--dart-define`. The web
service worker cannot read those, so `web/index.html` hands it the config
at runtime via `postMessage` rather than hardcoding a project id into a
committed JavaScript file.

**Rules tests are tagged `emulator` and excluded from `flutter test`.** A
suite that fails whenever an external service is not running trains people
to ignore red suites. They run deliberately against a seeded emulator.

## 7. Firebase: package set (updated in 1.C)

> Since Objective 1, `firebase_storage` is gone (photos are in
> Supabase Storage) and `cloud_firestore` stays for its types only (§21).

All five Firebase packages are now dependencies: `firebase_core` (1.A),
`cloud_firestore` (1.B, for `DocumentSnapshot`/`GeoPoint`/`Timestamp`
types), and `firebase_auth`, `firebase_storage`, `firebase_messaging`
(1.C, when their services were implemented). Each was added at the point
it was actually used rather than up front.

Credentials live in `lib/firebase_options.dart`, generated by
`flutterfire configure` at **its own default path** — 1.A had placed a
placeholder at `lib/core/config/firebase_options.dart`, which meant a
re-run of `flutterfire configure` would write a second, diverging copy.
The generated file is now the single source of truth and is gitignored,
alongside `android/app/google-services.json`. `lib/firebase_options.example.dart`
documents the shape.

Consequence worth stating plainly: **a fresh clone does not compile until
`flutterfire configure` has been run**, because `main.dart` imports the
generated file. That is the accepted trade against committing project
credentials, and it is called out at the top of `docs/firebase_setup.md`.

## 8. Report / work-order lifecycle: assumptions beyond the manuscript (carried forward)

`ReportStatus` and `WorkOrderStatus` encode explicit transition tables so
illegal jumps are compile-time-adjacent mistakes to catch, not just a
convention to remember. Two choices are **assumptions, not manuscript
facts**:

1. `ReportStatus.underReview` branches to `merged` / `rejected` /
   `archived` — taken from the duplicate-report handling options in
   manuscript §3.4 ("merge, dismiss, or retain"). Since 4.C a
   `submitted` report may also go straight to `merged`: a duplicate is
   often spotted the moment it arrives (see §18).
2. Both `ReportStatus.forReview` and `WorkOrderStatus.forReview` allow a
   transition back to `inProgress` — a rework loop for an incomplete
   accomplishment report. The manuscript never states whether rework is
   possible. **Flagged for confirmation.**

`PriorityLevel.fromScore` thresholds are copied verbatim from manuscript
Table 3.5.

## 9. Firestore collections and indexes (carried forward)

> Since Objective 1 these are Postgres tables (§21,
> docs/data_dictionary.md).

The fifteen collection names in `table_names.dart` (`users`,
`facilities`, `assets`, `damage_reports`, `work_orders`, `tasks`,
`accomplishment_reports`, `inventory_items`, `inventory_transactions`,
`tools`, `tool_loans`, `feedback`, `notifications`, `audit_logs`,
`config`) were derived from entities the manuscript explicitly describes.
**Not sourced from the missing development plan** — a one-file rename if
that document says otherwise.

`firestore.indexes.json` is intentionally **empty array**, and
`firestore.rules` / `storage.rules` are **deny-all** baselines. Real
schemas, indexes, and populated rules are Objective 1.B/1.C's job — this
objective defines *names and vocabulary* (collection path strings, status
enums, abstract service interfaces), not *structure* (field names,
document models, indexes, rules content). Writing a field name anywhere
in this codebase right now would mean this objective had crossed into
1.B; it hasn't.

## 10. UI: strictly no design decisions (carried forward)

(Historical: every route now has its screen, and the placeholder was
removed on 2026-11-12, §25.)

Every route resolves to one shared `RoutePlaceholderScreen` (`Scaffold` +
centered route-name `Text`). `app_colors.dart` / `app_text_styles.dart`
hold Material-default placeholders with `// TODO: pending design
confirmation` — manuscript §3.5's figures are duplicated/mislabeled and
are being resolved separately.

## 11. Lints (carried forward)

`analysis_options.yaml` extends `package:flutter_lints/flutter.yaml` with
stricter analyzer settings (`strict-casts`, `strict-inference`,
`strict-raw-types`) plus rules for resource leaks, unnecessary
allocations, and import hygiene. Not a manuscript requirement — a
reasonable strict baseline for a 3-developer team.

## 12. Version control

`git init` was run against the existing scaffold (previously untracked
across two work sessions). Branch/commit conventions are in
`docs/git_workflow.md`; the PR checklist in
`.github/pull_request_template.md` directly enforces §3's five rules
(specifically: no direct Firebase imports in shells, no stray collection
name literals) so a violation gets caught at review time, not discovered
three features later.

## 13. Objective 2.C: accounts, analytics, export

**Creating accounts without a server.** The project is on the Spark plan,
so there are no Cloud Functions to call the Admin SDK from. Creating a
user with the client SDK signs that user in, which on the default app
would sign the administrator out. `FirebaseAccountProvisioningService`
creates the sign-in on a second, separately named Firebase app, writes the
`users` profile through the repository, and signs the second app out
again. The password is 32 random characters that nobody sees; the person
is emailed a link to set their own. If the profile write fails the new
sign-in is deleted, so no login is ever left without a profile. The
service sits beside `AuthService` rather than inside it: `AuthService` is
about the signed-in user and was not to be modified.

**No self-lockout.** An administrator cannot change their own role or
deactivate their own account. The repository refuses both inside the
transaction, and the security rules refuse them too, so a client that
skipped the repository is still stopped. A role change is also refused
for someone holding active work orders, which would otherwise be
stranded. Deactivation of such a person is allowed with a warning: someone
who has left must be deactivatable, and there is no reassignment screen
yet.

**Every account change is audited** (`created`, `updated`,
`statusChanged`) in the same transaction as the change, as 2.B's report
and work-order moves are.

**Staff status is derived.** "Busy" is read from `activeTaskCount`, which
2.B's assignment transactions maintain, not from the stored
`availability` field, which nothing kept in step with the work. Leave is
the one status work cannot reveal, so it alone is set by hand.

**Analytics is computed, not stored.** Every figure comes from the live
report and work-order feeds, for the same reason as 2.B: at one campus's
volume that is a few hundred documents, and nothing can drift from the
tables elsewhere. Each metric's definition is in
`AnalyticsSummary` and shown as its card's tooltip. Comparisons are
against the period of equal length before the selected one; the
PENDING / OVERDUE count at the start of a period is recovered from
`reviewedAt` and the work orders' dates, without a history table.

**Export is CSV.** It opens in Excel on any GSU machine and needs no new
dependency. A field starting with `=`, `+`, `-` or `@` is prefixed with an
apostrophe: report titles are typed by requestors, and unguarded they
would run as formulas when an administrator opened the file. The file
carries a UTF-8 byte-order mark so accented names survive in Excel.

**Riverpod pauses unlistened providers.** A stream provider nobody is
listening to is paused, and a bare `ref.read(provider.future)` on it then
waits forever — the cause of 2.B's `authStateProvider` finding. The export
runs from any page's top bar, so it listens to each feed while it waits.

**Design sources.** Personnel is built from node `200:4316` (manuscript
Figure 17) with full design context. Analytics is node `61:5086`; the
Figma MCP Starter plan's monthly quota ran out partway, so its KPI row
and first chart row use full context, while the second chart row, the
issues table and the range control were built from the file metadata's
exact geometry with colours sampled from the rendered frame. User
Accounts is node `89:4626`, content only: the one other User Accounts
frame, `61:5666`, contains "DOrSUMaintain" and is excluded by standing
instruction. The designs' photos, bulk-select checkboxes and chart menus
are left out because no data or action stands behind them.

## 14. Objective 3.C: the damage report form

**Numbering.** 1.A labelled the requestor routes 3.A/3.B/3.C by guess; the
WBS numbers report submission 3.C. There is no faculty and staff sign-in
yet (3.A), so a debug-only `DevSignInScreen` at `/staff/login` stands in —
emulator only, no credentials in the code. Off the web the app opens on
the requestor area, and the report form is the requestor's home until a
home screen exists. The guard now keeps other roles out of `/staff/*`,
because the rules accept reports from requestors only.

**Photos go up before the report exists.** `newReportId()` reserves an id
without writing; each photo uploads to `damage_reports/{id}/`, and the
report is then filed naming them. Photos are scaled to 1920px at JPEG
quality 80 on the device (a few hundred KB, well under the rules' 10 MB).
A file name is unique per attempt, because Storage rules refuse
overwriting and an upload can land and still fail on the way back.

**Filing is a transaction that reads first.** The call guard retries a
write that times out, and a timed-out write may already be on the server;
its retry would be an update, which requestors may not make. Reading the
id first turns that retry into a no-op, so a report can never be filed
twice. A transaction also needs the server, so the form never says
"submitted" about a write only queued on the phone. The audit entry goes
in the same transaction (§3.4 names report submissions). The rules let a
requestor `get` a missing report id for this read; a missing random id
discloses nothing.

**A security fix carried from 1.B.** The requestor `list` rule checked
the page size and nothing else, so any requestor could query every
report. It now requires `reporterId == request.auth.uid`. The create
rule also validates the submission's shape and refuses pre-set review
fields; classification and scoring fields are left to Objective 4, whose
keyword classifier may run on the submitting device.

**DAMAGE TYPE is a suggestion.** The design lets the requestor pick a
type; the manuscript has the classifier or an Administrator set the
category. The pick is stored as `requestorCategory`, beside `category`,
the way `requestorPriority` sits beside `officialPriority`, and the
admin report detail shows it as "Suggested by requestor".

**Geo-tag and map.** The tag is optional (§2.2). The map is
OpenStreetMap through `flutter_map`: no key and no billing, which the
Spark plan and the no-secrets rule need; the tile policy's User-Agent
and attribution are both met. "Tap to adjust location on map" opens a
full-screen picker, because indoors a GPS fix can be tens of metres out.

**QR lookup.** A code is tried as a facility, then as an asset whose
facility is then read; retired ones are refused. The design has no scan
button — its header button is the bell — so a scan icon sits at the
right end of the title row, by Chris's decision.

**Design source.** Figma `165:137` with full design context. Additions
where the design is silent, plain Material and listed in the 3.C report:
the scan button, the camera-or-gallery sheet, the scanner and pin-picker
screens, validation messages (a light red on navy and a dark red on gold,
since the console's red is unreadable on both), the AUTO-CAPTURE off
state, upload progress in the Submit button, and the confirmation.

## 15. Objective 3.A: faculty and staff sign-in, home and My Reports

**Scope.** Chris's 3.A brief bundles the report form with sign-in, the
home screen, My Reports and the bottom bar. The form is 3.C, already
built and merged, so 3.A builds only the rest and opens the 3.C form
from the new screens unchanged.

**One sign-in path.** `AuthService` gains `register()`, beside sign-in,
so faculty sign-up goes through the same service as everyone else. It
creates the Firebase account, runs a callback that writes the `users`
profile, and deletes the account again if the profile cannot be saved
(the pattern 2.C's provisioning uses). It leaves nobody signed in. The
create call is not retried — `FirebaseCallGuard.callOnce()` — because a
retry after a timeout would fail as "email already in use" and hide that
the account exists. The emulator-only `DevSignInScreen` is gone.

**Sign-up asks; an administrator lets in.** §1.5 limits GSUhub to
authorized faculty and staff, so a sign-up is a request.
`AccountStatus` gains `pending`: kept apart from `inactive` so an
administrator can tell a new request from someone who left, and so the
person is told "waiting for approval" rather than "deactivated". The
service refuses a pending account at sign-in with that message, given
only after the password checks out. Any valid address may sign up
(Chris's decision); approval is the gate. Passwords need eight
characters.

**The self-registration rule.** `users` creation was administrator-only.
A person may now create their own document, and only as: a requestor,
`pending`, under the email in their sign-in token, with none of the
personnel fields, a known set of keys, and server timestamps (a device
clock cannot back-date a request). The client lower-cases the address
so it matches the token. No audit entry: the rules let only active
accounts write the trail, and the administrator's approval is what is
recorded ("Approved the account request of …").

**Approval lives in 2.C's User Accounts.** The brief assumed activation
would wait for 2.C; 2.C already shipped Activate and Deactivate. A
pending row reads PENDING in amber, sorts to the top, and its menu
offers Approve and Decline (decline leaves the account `inactive`).

**Reads, not listeners.** Home and My Reports share one read of the
requestor's reports (`getByReporter`, newest first, 100 at most); live
updates are 3.B's. Pull down to read again; filing a report refreshes
it. `watchByReporter` had no limit since 1.B, which the list rule
refuses for a requestor; both queries now carry the limit the rule
allows.

**Three stages.** `ReportStatus.progress` collapses the eleven statuses
into Pending, In Progress, Completed, plus Closed (merged, rejected,
archived). The faculty app's chips, filters and counts read it, and the
admin chip palette now does too, unchanged. The home banner counts the
three stages and leaves Closed out.

**Navigation.** A `ShellRoute` holds Home, Reports, Alerts and Profile
under the header and the floating bar. The report form opens over it
with `push` (its frame has no bar), so Back returns where it came from,
and filing a report pops back and refreshes. Tabs switch with `go`; the
device's Back on a tab other than Home returns Home rather than closing
the app. A report's detail page sits under Reports.

**Design source.** Figma's MCP quota was spent, so the screens were
built from Chris's 1x PNG exports of `193:310`, `194:455`, `170:2050`
and `169:1251` (the last is My Reports, not in the brief's table), with
positions and text from the saved file metadata and colours sampled
from the PNGs. Not yet checked against the file: exact colours, font
families (Public Sans on the sign-in pages, Poppins on the rest, both
assumptions) and the icons (Material stand-ins; the SVGs were too large
to send). The banner's campus photo (`image 9`) has not been exported,
so the banner shows its navy-to-purple wash alone.

**Decisions where the design disagreed with itself or was silent.**
Status colours differ between the home screen and My Reports; Chris
chose the home screen's yellow, blue and green for both. The My Reports
frame highlights Home in the bar; the current tab is highlighted. The
home rows' coloured rules follow each report's stage. The grey squares
show the report's first photo. The greeting's second line shows the
department, or "Faculty & Staff" — accounts do not record faculty versus
staff. "Username" is relabelled Email, as on 2.A's login, and there is
no forgot-password link because the design has none. Unselected My
Reports filters are neutral, as yellow text is unreadable there. Plain
additions: field validation, the sign-in notices, the report detail
page, and the Alerts and Profile placeholders (Profile holds Sign out).

## 16. Objective 3.B: live tracking, the status timeline and notifications

**Live, not read once.** Home, My Reports and a report's detail page now
listen (`watchByReporter`, `watchById`, `watchStatusHistory`) where 3.A
read once; `getByReporter` and pull-to-refresh are gone. The providers
are `autoDispose`, so a listener closes with the last screen using it,
and they switch to an empty list on sign-out before the rules would
refuse them. A strip under the header says when the app is offline; the
last loaded data stays on screen. Not in the design.

**Status history is a subcollection.** 1.B recorded moves only in
`audit_logs`, which requestors cannot read, and a work order's moves were
logged against the work order, not its reports. Approved with the plan:
`damage_reports/{id}/status_history`, one entry per move — status, server
time, who, and a note (a rejection's reason) or the assigned person's
name and trade, which the detail page's staff card needs because a
requestor cannot read `users` or `work_orders`. A list on the report was
ruled out: Firestore cannot put server timestamps inside an array.

Every move writes its entry in the same transaction as the status, so
the timeline cannot disagree with the report. That touched filing (3.C),
`transitionStatus` and assignment (2.B), the work-order status change
(2.B), and `mergeDuplicates` (1.B, unused by any screen yet), which
became a transaction so each duplicate can be read for its reporter.
The rules make entries append-only: an administrator writes any, a
requestor only the first `submitted` entry while filing that report, and
personnel only on a report with a work order (Objective 5's need). Old
reports with no history still show their filing and current status, from
`submittedAt` and `updatedAt`.

**The timeline's words.** `ReportStatus.timelineLabel` is the single
source: Report received, Under review, Approved, Personnel assigned, Work
started, Work done, being checked, Completed, Closed, Not accepted,
Merged with an existing report, Archived.

**Official versus suggested.** The detail page shows GSU's priority only
once `officialPriority` is set, and "AWAITING REVIEW" until then — never
the requestor's urgency in its place. A damage type counts as GSU's only
once the report has been reviewed and approved (or set by hand), so the
keyword classifier's guess is not shown as a decision; Home and My
Reports use the same rule. Ended reports (rejected, merged, archived)
show a note card with the reason in place of the progress steps.

**Notifications without Cloud Functions.** 1.B left notifications to
server code, and the rules refused every client write. The project is on
the Spark plan, which has none, so the client that moves a report writes
the reporter's notification in the same transaction (`stageReportMove`
writes the history entry and the notice together, so no caller can do
one without the other). The rules hold each notice to the report's own
reporter, checked with `getAfter` against the report as the transaction
leaves it: an administrator may notify any report's reporter; a
requestor only themselves, with "Report received", while filing that
report; personnel only on a report with a work order. A recipient may
only mark their own notice read, at server time, and not unread again.

Notified moves: received, approved, assigned, work started (or resumed
after a send-back), completed (with a prompt to rate), rejected (with the
reason) and merged (naming the report it joined). Review, sign-off,
closing and archiving appear on the timeline only. The wording lives in
`ReportNotice.forMove`, which the seed script also uses.

**What Spark can and cannot do.** Without a server nothing can *push* to
a phone: sending an FCM message needs a server credential, and shipping
one inside the app would let anyone who unpacks the APK message every
user. So, on Spark:

- the Alerts list and its badge update live, from Firestore;
- while GSUhub is running — open, or in the background for as long as
  Android keeps it alive — `PushCoordinator` raises a system notification
  itself for each new notice;
- the push token is saved on sign-in, kept current when it rotates, and
  cleared and deleted on sign-out, so the next account on the phone never
  receives the last one's;
- a push that does arrive (sent from the Firebase console today, or a
  Cloud Function later) is shown in the foreground and opens its report
  when tapped, from foreground, background or a cold start.

A phone whose GSUhub has been closed hears nothing until it is opened.
Guaranteed delivery to a closed app needs the Blaze plan and a Cloud
Function that sends to `users/{uid}.fcmToken` when a notice is written.
Nothing in the app changes for that: the notices and tokens are already
there.

**Permission.** Android 13+ asks at run time. The app asks once per
sign-in while Android will still show the prompt; refused, the Alerts tab
offers Allow, and refused for good, Open settings. In-app notifications
never depend on it. `permission_handler` is pinned to 12.0.1: 13.x needs
compile SDK 37, which the build machine does not have.
`flutter_local_notifications` needs core-library desugaring, now enabled.
Neither needs more than API 24, below the project's pinned 26. One Android channel,
`report_updates`, is also FCM's default, so pushes and the app's own
notices land together.

**Alerts.** Built from Chris's PNG of `169:1459`: Today and Earlier,
unread notices pale gold with a gold edge, read ones white. Tapping one
marks it read and opens its report; the header's bell opens the tab; the
Alerts tab carries the live unread count. Not in the design: Mark all as
read, the empty state, the permission card, and the times ("2 minutes
ago" through today, the date after).

**Design source.** The one Figma call allowed for 3.B (`169:1355`) was
refused — the Starter quota was still spent — and not retried. Both
screens were built from Chris's 1x PNG exports (`Group 28.png`,
`Group 29.png` in `Desktop\Mobile app SS`), with colours sampled from the
pixels and positions from the saved file metadata. Fonts and icons are
assumptions: Public Sans, as on the 3.C form the frame matches, and
Material icons. The design draws a work order ("Work Order Details",
"WO-2023-0892", "Linked Report"); until a report is assigned the page is
the report's own, and from assignment on it reads as drawn. The staff
card shows initials and the person's trade: accounts have no photo and
no job title. The design's written updates ("Spare parts ordered",
"ADMIN FOLLOW-UP") have no source in GSUhub yet, so the timeline shows
status changes only. "Rate this Service" shows on completed reports and
opens the Ratings screen (§17).

## 17. Objective 3.C: post-service feedback and rating

**Numbering.** The prompt briefs number feedback and rating 3.C; the
report form built earlier under "3.C" is the same objective's submission
step, already merged. No brief was written for this one, so it was built
from the manuscript (§1.5, §1.7, §3.4 requestor capabilities), the 1.B
`feedback` model, and Chris's export of the Ratings frame (Figma
`169:1797`, `Mobile app SS/Group 32.png`).

**Three ratings, as the manuscript asks.** §1.5 and §1.7 rate the service
on response time, service quality and overall satisfaction, and 1.B
stores the three separately. The frame draws one star row. Chris chose
three rows in the drawn style; submitting waits for all three, since
none can be guessed from the others. The word under each row is Chris's
scale: Poor, Fair, Good, Very Good, Excellent (the frame shows "Very
Good" at four). Comments are optional, up to 1,000 characters.

**One rating per report, filed under the report's id.** `feedback/{id}`
uses the report's id, so "has this been rated?" is one document read —
which a requestor may make before the document exists (`resource ==
null`, as for report ids in 3.C) — and a second rating is an update the
rules refuse. 1.B's `submit` checked for an earlier rating with a list
query only administrators may run; `FeedbackRepository.rate` replaces it.

**Rating closes the report.** The lifecycle ends "completion, and
feedback evaluation" (§1.7), and nothing in the console moves a report
to `closed`. Chris chose: rating it closes it. `rate` runs one
transaction — the rating, the report's move from `completed` to
`closed`, its timeline entry, and an audit entry — and is idempotent
like `submit`. Skip leaves the report completed; the detail page keeps
offering "Rate this Service", and shows the rating once given. Closing
sends no notification: the requestor just did it.

**Rules.** A requestor gets exactly one new write on a report: their own,
from `completed` to `closed`, status and `updatedAt` only, and only in
the write that creates its rating. The rating must be theirs, under the
report's id and its work order, three integers 1–5, a known set of keys
and server time, and only as the report closes. They may also write the
`closed` timeline entry in that write. Personnel still cannot read
feedback (§1.5).

**Seed.** Every closed report in the six-month history now has a rating,
and its `closed` step is the requestor's. `rep-0005` stays completed and
unrated, with its "Work completed … rate the service" notice, to try the
flow on.

**Design notes.** Colours were sampled from the export; the type is
Public Sans like the detail frame. The job card shows the work order,
the date the work was completed, the building, "room • confirmed type",
and the assigned person with their trade — initials in place of the
photo, as on the detail page. Plain additions: the hint under an
unrated row, "Rate all three to submit", the error line, the read-only
view of a rating already given, and a note when the report is not yet
completed (a stale link).

## 18. Objectives 4.A–4.C: classification, priority scoring, review and duplicates

**Scope and sources.** Chris's development plan: 4.A the keyword
classification engine, 4.B the weighted priority score, 4.C confirming
or modifying the official priority level ("before work-order
assignment", §1.5). Built from manuscript §1.5, §3.4 and Tables 3.2–3.5,
and four decisions Chris made on 2026-10-12, noted below. No Figma frame
exists for any of it; the screens are built from the console's existing
components. The engines are pure Dart in
`features/classification/domain/`: `KeywordClassifier`,
`PriorityScorer`, `DuplicateDetector`.

**4.A: classification runs on the filing phone.** There are no Cloud
Functions on the Spark plan, so the faculty app classifies a report as
it is filed and stores the damage type with `classifiedAutomatically:
true`. The rules accept a category from a requestor only when it is a
known one and marked automatic. When no keyword matches, two types tie,
or the dictionary cannot be read, the report is filed unclassified and
an administrator classifies it (§3.4). Matching is **DERIVED**: a
keyword's words in order, case ignored, punctuation as spaces, each word
allowed a longer ending, in the title and description both; the type
with the most keywords found wins. The requestor's own DAMAGE TYPE
(3.C) stays a suggestion beside it.

**4.A: the keyword editor is on the Settings page (Chris).** The
console's Settings item, disabled until now, opens a page with the
classification keywords per damage type: add, remove, discard, save. A
"Try a description" box classifies typed text with the unsaved list. A
keyword is 3–60 characters, needs a letter or digit, and belongs to one
type only, compared the way the classifier compares. Saving writes the
administrator's uid and the time; the new list classifies reports filed
afterwards and changes no filed report. With no saved document, the
manuscript's Table 3.3 list is in use and the page says it is not saved
yet. The same fallback applies to all three `config/*` documents, so a
live project works before anyone saves them; any other read failure is
shown as one.

**4.B: the formula's weights (Chris).** The §3.4 formula (0.40 / 0.30 /
0.20 / 0.10) over Table 3.2 (3 / 4 / 2 / 3); **Table 3.2 in the
manuscript needs correcting to match.** Score = Σ weight × rating ÷ Σ
weight, so another scheme would stay on Table 3.5's 1.00–4.00 scale,
rounded to two decimals before banding (2.5000000000000004 is 2.50,
High, as on paper).

**4.B: the administrator rates all four, in review (Chris).** On the
report page, with the score and recommended level updating as they rate.
Frequency is pre-filled from how many reports of the same damage type
were filed at the same facility in the last 30 days, this one included:
2, 3 and 5 reports suggest Moderate, High and Very High (**DERIVED**,
held in `config/prioritization`). It counts every report filed, merged
duplicates and rejected reports included. The count is one aggregate
query on the existing (facility, category, submitted) index.

**4.C: the official priority is set before assignment.** The review
panel shows the keywords found, the requestor's suggestion and urgency,
the four ratings with their weights and §3.4 meanings, the score with
its formula and bands, and the official level. That level follows the
recommendation until the administrator picks another; a different level
is saved as their change, and the audit entry says so ("official
priority CRITICAL, raised from the recommended HIGH (score 3.10)"). The
type, ratings, score and both levels are saved in one transaction with
the audit entry, and may be revised until a work order is raised; after
that the panel is gone and the summary card remains. Assignment now
refuses a report without a confirmed official priority, and the work
order takes the official priority. In the Task Assignment queue, such a
report's button reads "Review type and priority" and opens its page.

**4.C: duplicate detection (added by Chris).** Two reports are flagged
when both are open and unmerged, an administrator has not kept them
separate, they are at the same place (the same facility, or the same
stated location), they were filed within 72 hours of each other, and
they share a damage type — or their wording is at least half alike and
shares at least two key words. This combination of §3.4's five factors
is **DERIVED**. Wording is the share of the shorter text's key words the
other uses. Common words, words under three letters and each report's
own location words are left out, so "Room 101" in two descriptions does
not make two jobs in that room alike. The flags are computed in the
console over the reports it already holds, with no extra reads: a mark
in the reports table, and a Possible duplicates card on the report page.
**Merge**, confirmed in a dialog, closes the report still awaiting
review as a duplicate of the other (the later one, when both are); its
requestor is told, as in 2.B, and the parent's work order carries the
job. **Keep separate** records the ruling on both reports
(`dismissedDuplicateIds`), so the pair is not flagged again. A merge is
refused unless the duplicate is awaiting review with no work order and
the parent is open and not itself merged.

**`submitted → merged`.** A duplicate is often spotted on arrival, but
the rules require every timeline entry to match the report's final
status, so one transaction cannot write "under review" and then
"merged". The lifecycle allows the direct move instead.

**Accessibility fix found while testing (outside 4.A–4.C).** Each
page's route draws a modal barrier, and a barrier drops from the
semantics tree everything painted before it in the same container. In
the console that was the whole sidebar and top bar; in the faculty app,
the header and offline banner. Screen readers could not reach them. The
page area in both shells is now a semantics container of its own; a test
for each shell covers it.

**Report page layout.** Below 1000 pixels the two-column layout stacked
its columns while still wrapped in `Expanded`, inside a scrolling page,
which fails. The columns are no longer wrapped there, and the
`IntrinsicHeight` around the wide layout, which changed nothing visible,
is gone.

**Seed.** Reviewed reports carry ratings that produce their official
priority. Only reports whose text holds a Table 3.3 keyword are marked
as classified automatically. `rep-0007` (approved before 4.C, no
official priority) and `rep-0008` (unclassified) wait for review in Task
Assignment. `rep-ana-0002`, Ana's report of the same fan as `rep-0001`,
is flagged as its duplicate. `rep-0002` and `rep-0007` (plumbing at the
same building) are seeded as already kept separate. The duplicate
threshold is 0.5, and the frequency window and bands are in
`config/prioritization`.

**Not built.** The weights, bands and duplicate settings have no editor
(Chris chose the keyword editor only); they are edited in the
documents. Merging is one pair at a time. A merged duplicate is closed,
not attached to the parent's work order.

## 19. Objectives 5.A–5.C: the maintenance personnel app

**Scope and sources.** Chris's development plan: 5.A the personnel
dashboard, task list and work-order detail; 5.B status updates and the
accomplishment report; 5.C QR and barcode scanning for material and tool
usage. Built from the Figma export's personnel frames (Group 47
dashboard and Group 39 Tasks, manuscript Fig 24; Group 41 My Work Orders
and Group 42 work-order detail, Fig 25; Group 43 materials), manuscript
§3.4, and four decisions Chris made on 2026-10-12, noted below. The
older personnel passes in the export (Frame, iPhone 13&14, image 4/5,
Html→Body) are not used. The scan result page and the console's
work-order page have no frame; they are built from the existing cards
and flagged in the code.

**One mobile sign-in (Chris).** Personnel sign in on the same page as
faculty and staff; the role decides where they land, and a personnel
account reaching a faculty page (or the reverse) is sent home. The
separate personnel login route is gone. CREATE ACCOUNT stays, for
faculty and staff only, with a line under it saying GSU creates
personnel accounts. The wording on the page no longer says "faculty".

**The shell.** The faculty app's header and bottom bar became shared
widgets (`shells/mobile/`), which both apps now use. The personnel tabs
are Home, Tasks, the gold **+**, Materials and Profile; the work-order
pages count as Home, and the bell opens Alerts. Profile is the faculty
app's (Sign out only).

**Tasks: the administrator adds them (Chris).** Assigning a report now
also creates the work order's first task: the report's title, its
location as the details, due on the scheduled date or at once. The
technician is told of it. The console gained a page per work order
(the number on the board and in the table links to it) where the
administrator adds more tasks, with a due date, or deletes one not yet
done; the technician is told of each new one. Technicians tick tasks off
and upload proof photos; they cannot add, rename or reassign one. The
first task ticked or proof uploaded on pending work starts it, as Start
work does. `activeTaskCount` still counts open work orders, as in 2.B;
tasks do not change it.

**Today's to-do (DERIVED).** The open tasks of open work orders that are
due today, overdue or undated, then the tasks finished today. Coming up
is the open tasks due after today. Overdue is due before today and not
done.

**Status moves.** Personnel may start their work (pending → in
progress) and submit it (in progress → for review), nothing else;
sign-off and send-back are the administrator's. Every move — from the
board, a task, the report or the review — goes through one shared step
(`WorkOrderMove`) that moves the linked reports with it, writes their
timeline entries, tells the requestor, releases the technicians' counts
on completion and writes the audit entry, all in the same transaction.

**The accomplishment report.** Completion notes (up to 2000 characters)
and 1–5 photos of the finished work, filed with Mark Complete after a
confirmation that lists what comes off stock and any tasks still open.
One transaction files the report, takes each recorded material off
stock with a consumption entry in the inventory ledger, clears the
recorded list and moves the work order to for review. The id is
reserved before the photos upload and the transaction reads first, so a
retry after a timeout cannot file twice (as in 3.C). It is refused
unless the work is in progress and the person filing is assigned to it.

**Review.** The console's work-order page shows the report with **Approve
and sign off** (the work order and its reports complete, and the
requestor is asked to rate it, 3.C) and **Send back for rework**. A
send-back needs a note: the work order returns to in progress and the
note appears at the top of the technician's page. The technician is
told either way. A report is reviewed once; the newest is the one acted
on.

**Materials: usage now, requests later (Chris).** While the work is
open, the technician records the materials used on it, by scan or from
the list, in `work_orders/{id}/materials_used/{itemId}`. A quantity
above what is in stock is refused when recorded; stock changes only
when the report is filed. "Request Additional Materials" (Group 43)
waits for Objective 6, inventory.

**Tools.** Borrowed and returned by scan or from the list, against a
work order or none. A loan stays with the technician until returned. A
tool returned in poor condition goes to repair. Personnel see their own
loans only.

**The gold + opens the scanner (Chris).** It reads any code GSUhub
prints, QR or barcode, and looks it up as a material, then a tool, then
a room or piece of equipment (3.C's lookup). The result page offers
what fits: record the material on a work order, borrow or return the
tool, or the technician's work orders at that place. An unknown code
says so; a failed read is shown as one, not as "unknown".

**Notifications to technicians.** A new work order, a new task, work sent
back and work signed off each write a notice to the technician (type
`workOrderAssigned`, `taskAssigned`, `statusUpdate`,
`maintenanceCompleted`; related to the work order). Push on the phone
works as in 3.B, and tapping one opens the work order.

**Rules.** Personnel now list only their own work orders, tasks,
accomplishment reports and loans, and read a damage report only when it
belongs to their work. The two status moves above are the only work
order change they may make. A recorded material is the assigned
technician's own, stamped at server time, while the work is open. An
accomplishment report is filed only in the write that submits the work,
with `inventoryDeducted` true exactly when materials were used; the
rules cannot see the ledger entries themselves (known gap, as before).
A technician may ask whether a report id is taken, as a requestor may
in 3.C.

**Fixes found while testing (outside 5.A–5.C).** A `Semantics(button:
true)` without `container: true` merges into its parent, so screen
readers could not reach the task tick and the app's other custom
buttons; all of them are containers now. On the web, an error thrown
inside a Firestore transaction reached the app wrapped in a JavaScript
error and showed as "Something went wrong"; `FirestoreServiceImpl` now
rethrows the original, which also fixes the console's refusals since
2.B. The scan result page re-reads a tool after it is borrowed or
returned.

**Seed.** `personnel@` (Marcus Wright) has "Flickering Lights"
(`wo-0003`) in progress with four tasks, 4 LED bulbs recorded and the
multimeter borrowed; "Sparking Wall Outlet" (`wo-0013`, new) not yet
started with two tasks; and "Cracked Wall Near Stairwell" (`wo-0005`)
signed off. "Loose Ceiling Panel" (`wo-0009`, `structural@`) waits for
sign-off in the console.

**Not built.** Requesting materials (Objective 6). The board's columns
still move a work order to For Review or Completed without an
accomplishment report or its review. A filed report cannot be edited;
a send-back asks for a new one.

## 20. Objectives 6.A–6.C: inventory, tools, requests, QR codes and reports

**Scope and sources.** The development plan names Objective 6 only as
"inventory, tools, QR generation/scanning". Split as: 6.A materials,
6.B tools and materials requests, 6.C QR generation and inventory
reports. Built from Figma `200:4032` (manuscript Figure 15, Admin
Inventory Management, read through the Figma API for its exact styles
and icons), Figure Group 43 (the technician's materials page), manuscript
§1.5 and §3.4, and four decisions Chris made on 2026-10-13, noted below.
The console's Material Requests list, its dialogs, the work-order page's
pre-assigned card, the Facilities & Equipment page and Analytics'
inventory section have no frame; they use the console's existing cards,
tables and dialogs, and are flagged in the code.

**6.A: the Inventory Management page (Figure 15).** Four cards, the
material cards and the tool table, all read live; none of the mockup's
numbers appear. The material cards keep the design's photo, badge, name,
"category • size", quantity, edit and cart buttons. ORDER replaces the
cart on a low material. The manuscript excludes procurement (§1.5
limitations), so the cart and ORDER both **record stock received** — a
`replenishment` ledger entry — rather than placing an order. Not in the
design but needed: Add Material, a search box that searches, a category
filter, and each material's details with its stock history (§3.4
"review material usage history"), Record delivery, Record stock count
(an `adjustment` entry with a reason, either direction) and its QR
label. A material's photo is optional; without one the card shows an
icon. A new material's opening stock arrives as a ledger entry, so even
the first units are traceable.

**6.A: unit cost (Chris).** Figure 15's first card is Total Stock Value,
and §3.4's list of material fields has no price, so each material gains
an optional `unitCost` in pesos. The card sums quantity × cost and says
how many materials have no cost yet. The mockup's "+2.4% from last
month" is left out: there is no price history to compare with.
`specification` (Figure 15's "Bulk", "10ft") and `photoUrl` are also
new, both optional and DERIVED.

**6.A: low-stock alerts (DERIVED).** §1.5's "automatic low-stock alerts"
are shown live wherever the console is open, the moment a movement takes
a material to its minimum: a red count on Inventory Management in the
sidebar, the Low Stock Alerts card, the LOW STOCK badge and ORDER on the
card, and LOW STOCK on the technician's pre-assigned list. No
notification document is written: the console has no notification
centre yet, and a technician's phone cannot list the administrators to
address one to (the rules let personnel read only their own account).

**6.B: tools (Figure 15).** The table's Check Out lends a tool to an
active technician, for one of their open work orders or none, with an
optional return date (the Active Tool Loans card counts loans due today
and overdue). Check In closes the loan with the condition it came back
in; poor sends it to repair. "Locked", as drawn, marks a tool in repair.
Bringing it back, sending one to repair or retiring one is in the tool's
details, with its loan history and QR label. Add New Tool registers one;
its code defaults to `TOOL-<tool ID>`, the form the scanner already
reads. Scan QR uses the computer's camera and opens the material or
tool it reads. The rules now let an administrator create a loan for a
technician. The mockup's "Est. completion: 3 days" under Tools in Repair
has no data behind it (nothing records a repair's expected end), so the
card says how many tools there are in all.

**6.B: requests and pre-assigned materials (Chris).** The administrator
pre-assigns materials to a work order on its console page. A technician
asks for more from Group 43's page (items, quantities, a note), opened
from the work order's new Pre-assigned Materials card. The console lists
waiting requests above the materials; **Approve** (an optional note)
adds the items to the work order's pre-assigned list, **Decline** needs
a note, and the technician is told either way. Pre-assigning and
approving move no stock: §1.5 deducts "after the corresponding
accomplishment report is submitted", so stock still comes off only by
what the technician records as used. Approval is refused when the store
holds less than asked, or the work is no longer open. A request is filed
under a reserved id, so a retry cannot file it twice. The design's draft
lines say "Pending" before they are sent; the note box and the list of
what each request asked for are added, flagged.

**6.C: QR codes (Chris).** Every material, tool, room and piece of
equipment shows its code as a QR on screen and downloads it as a
printable A4 label sheet (3 × 5, a 4 cm code with its name and the code
in text), drawn with the `pdf` and `barcode_widget` packages (pure Dart).
A code may belong to one thing only, across all four kinds: one scanner
reads them all. The check runs before the save, since Firestore
transactions cannot query; two administrators saving the same new code
in the same second could both pass, acceptable at GSU's scale. New
codes default to `INV-<NAME>`, `TOOL-<ID>`, `FAC-<ID>` and `AST-<ID>`.

**6.C: Facilities & Equipment (Chris).** A new console page, beside User
Accounts in the sidebar: rooms (building, room, where it is,
coordinates, code) and the equipment in them (name, room, type, serial
number, condition, code), added, edited, deactivated and reactivated,
each with its label, and Print all labels for every active one. A room
is never deleted, so old reports keep resolving; an inactive one leaves
the report form. Until now rooms were added to Firestore by hand.

**6.C: inventory reports (Chris).** Each material's stock history in its
details. Analytics gains Most Used Materials for the chosen period:
consumption ranked by how many work orders used each material, then by
quantity (ranking quantities alone would compare rolls with bulbs). Its
Export inventory report saves a CSV of every material's stock, then
every movement in the period.

**Ledger names.** A ledger entry now carries `performedByName`, as it
already carried the item's name, so the history reads with a name for as
long as it is kept. Entries from before show the technician's name from
the personnel list, or "Not recorded".

**Seed.** Eight materials (Figure 15's five, Group 43's socket plates
and insulation tape, and floor sealant without a cost), three of them
low; five tools, the multimeter due back today; a ledger behind today's
stock (each six-month history job's materials, and an opening delivery);
four requests: two waiting (Marcus on `wo-0003`, Juan on `wo-0002`), one
declined with GSU's note, and one approved, its materials pre-assigned
to `wo-0013`.

**Fixes found while testing.** On the desktop web build, compact visual
density took all 8px of vertical padding from Figure 15's small navy
buttons, squashing them to their text; the inventory buttons now keep
standard density. ORDER's tooltip was spoken as the whole card's label;
the button now says "Order more <material>" itself.

**Not built.** Low-stock notifications as documents, and the console's
notification centre. Material photos on live need Cloud Storage, so the
Blaze plan, like every photo. Labels are a PDF to print, not sent to a
label printer.

## 21. Objective 1: data on Supabase, sign-in on Firebase

**Scope and sources.** Chris's brief of 2026-10-16: keep Firebase for
signing in only, and move every record and photo to Supabase, with no
server of our own. Firebase keeps email-and-password sign-in, password
reset emails, the administrator's "create a maintenance account" (the
second app instance, §13), and the phone's FCM token. Supabase holds the
19 tables (Postgres), the photos (Storage), the live updates (Realtime)
and one Edge Function. The repository interfaces, models, `Result` and
providers did not change: only the `*_impl.dart` files and the
`core/services` data pieces did, so no screen changed (7.A later took
Firebase's types out of the models: §22). Chris confirmed
four decisions (2026-10-16), noted below. This replaces §6b's Firestore
transactions, §7's `firebase_storage` and §9's collections; their other
points stand.

**19 tables (Chris).** One per collection, a table for each of the three
subcollections, and `app_config` for the settings documents
(docs/data_dictionary.md, "Since Objective 1"). Ids stay text: Firebase
uids are not UUIDs, and old links keep working. A geo-tag is two
`double precision` columns, not PostGIS: nothing searches by distance.
Notifications are included: the brief predates 3.B, which built them.

**Signing in: an Edge Function trades the token (Chris).** Postgres must
know who is asking. Supabase's Third-Party Auth could trust Firebase
tokens directly, but only with a `role: authenticated` custom claim set
through the Admin SDK, which in practice means Cloud Functions and the
Blaze plan, and it cannot read the Auth emulator's unsigned tokens.
Instead `supabase/functions/firebase-token-exchange` checks the Firebase
ID token against Google's keys (RS256, this project's issuer and
audience) and returns a Supabase token: `sub` is the uid, `role` and
`aud` are `authenticated`, the sign-in email is passed on, and it expires
with the Firebase token or within the hour, whichever is sooner. The
function grants nothing; it only proves who is calling. The emulator's
unsigned tokens are accepted only when `ALLOW_EMULATOR_TOKENS=true`, and
the function refuses to start with that flag on a `*.supabase.co`
project. Hosted, it signs with an ES256 key imported as the project's
signing key (same `kid`); locally, with the stack's JWT secret
(`tool/supabase_function_env.mjs` writes either).

In the app, `SupabaseSession` is the client's `accessToken` callback: it
caches the token, shares one exchange among concurrent calls, renews it a
minute early, and hands each new token to Realtime (`realtime.setAuth`),
which otherwise keeps sending the first one until it expires.

**Who may do what lives in the database.** Row level security reads the
caller's role and account status from their `users` row on every request
(`app.uid()` reads `auth.jwt()->>'sub'`), so a deactivated account is shut
out at once, without waiting for its token to expire. App accounts may
read tables and write none. Every change is a database function: a
`public.*` wrapper (security invoker, the API) calls an `app.*` function
(security definer, `search_path = ''`, not exposed) that checks the
caller, re-reads the stored state, applies the lifecycle tables (copied
from the Dart enums), and writes the change, its status history, the
reporter's notice and the audit entry in one transaction. 45 functions
replace roughly 40 Firestore transactions. Refusals carry a `PTxxx` code
(PT403 permission, PT404 not found, PT409 and PT422 a rule) and a message
written for the screen; `SupabaseErrorMapper` turns them back into the
app's `Failure` types. The matrix is in docs/data_dictionary.md, "Who may
read and change what", **derived from §3.4: verify against Development
Plan §4 when available.**

Rules that moved from the phone to the database became stricter in a few
places, each deliberate:

- A technician moves a work order in one way only: starting it
  (`set_work_order_status`, pending to in progress). Submitting work goes
  through the accomplishment report, as 5.B intended.
- Deliveries and stock counts are an administrator's.
- A report filed is the reporter's own, and only that requestor rates it,
  once, after completion.
- A material or tool code is unique across all four kinds of thing
  inside one function call. Two codes within one kind are also stopped
  by a unique index; across kinds, two administrators saving the same
  new code in the same second could still both pass (§20).
- The audit log names its actor from their account, never from the
  caller's say-so.
- `tasks.title` allows 200 characters, not 120: an assigned report's
  title becomes its first task's, and reports allow 200.

**Stock moves only through the ledger (item 1).** `inventory_transactions`
is insert-only, for the database owner too. A trigger before each insert
works out the balance from the stored quantity, refuses one below zero,
writes both balances onto the entry and moves the stock. A direct change
to `quantity_available` is refused, so no function, script or console
query can change stock without an entry. A new material starts at zero
and its opening stock arrives as an entry. `audit_logs` and
`report_status_history` are insert-only the same way.
`supabase/tests/stock_ledger.test.sql` proves each refusal.

**Photos: a private bucket and ten-year links (Chris).** One private
bucket, `photos`, holding images only, up to 10 MB each. Every path
starts with its kind and, for anything a person files, their uid
(`damage_reports/{uid}/{report}/…`), so the storage policies decide
uploads from the path alone. Reads follow who may read the record; only
an administrator deletes, and nothing is overwritten (item 2,
`supabase/tests/storage_policies.test.sql`). `SupabaseStorageService`
puts the uid into the path itself, so `StoragePaths` and the screens are
unchanged, and it stores a signed link valid for ten years, which behaves
like the Firebase download links the models already hold. Photos no
longer need the Blaze plan.

**Reading rows as documents.** `RowSnapshot` presents a row as a
`DocumentSnapshot`: `snake_case` columns as the app's field names,
timestamps as `Timestamp`, latitude and longitude as a `GeoPoint`. The
models' `fromFirestore` constructors read it unchanged. `cloud_firestore`
stays as a dependency for those types and for the test harnesses;
nothing in the app talks to Firestore. *Superseded in 7.A: models read a
`DataRecord`, which `RowRecord` builds from a row (§22).*

**Live lists filter only on what never changes.** Realtime tells a
listener about a row that changes inside its filter, never about one
that leaves it. A list filtered by status would keep showing a report
after it moved on. Streams therefore filter the server side only on
columns fixed at creation (`reporter_id`, `recipient_id`, `work_order_id`)
and apply status and other filters in the app.

**Local development needs Docker (item 3).** `npx supabase start` runs
the stack (Postgres, the API, Storage, Realtime and the function) next to
the Firebase Auth emulator. The Firestore and Storage emulators are no
longer used. Debug builds use both local services, as §6b's emulator
default did; docs/local_setup.md walks through it. On a laptop with 8 GB,
start the stack without Studio and the logging services. The web reload
fix: before Firebase starts, a debug build on `localhost` records that
it uses the emulator, and anything else clears saved emulator sign-ins
from the browser. Start-up then refuses unless Auth really is attached to
the emulator, so a reload can no longer sign a local account in to the
live project. The account-provisioning helper app is checked the same
way.

**Moving the data.** `tool/migrate` reads Firestore (live, an export, or
the emulator), turns each document into a row, and loads the tables in
dependency order. A dry run reports every problem, row by row, and
commits nothing. A real run commits only when there are none and needs
`--yes`, and both refuse a database that already holds data. Stock and
ledger rows arrive exactly as they are; the run then checks that each
quantity matches its last ledger entry. `--copy-photos` moves the photos
into the new bucket and rewrites their links. docs/manual_deploy.md,
"Going live", gives the order.

**Tests.** 643 pgTAP tests in `supabase/tests`, on an empty and on a
seeded database: every policy, for each role, active and not; every
function, allowed and refused; the ledger; storage. `function_privileges`
reads the catalog, so a new function without its grants fails.
`test/unit/repositories/supabase_contract_test.dart` checks each
repository call against the migrations' function signatures (47 calls,
all 45 functions). 25 Deno tests cover the token exchange.
`test/e2e/supabase_flows_test.dart` runs three flows against a running
local stack (`SUPABASE_E2E=1`): a report with photos and a geo-tag; its
review and approval; assignment, work, materials, sign-off and rating,
checking the audit trail, the ledger and `activeTaskCount` at each step.
The old Firestore implementations moved to `test/support/firestore_backend`,
where they back the widget tests through `fake_cloud_firestore`. Since
Objective 7: 696 pgTAP tests, and 48 calls covering 46 functions (§22).

**Unused repository methods (item 4).** `WorkOrderRepository.assignPersonnel`
is deleted. Nothing in the app calls the methods below; they are kept
for Chris to decide on. The general-purpose writes have no function
behind them and refuse ("changes like this go through the operation that
makes them"), since one would open a way around the rules:
`AuditLogRepository.record`, `DamageReportRepository.create` and
`update`, `InventoryRepository.recordTransaction`,
`NotificationRepository.create`, `UserRepository.create`, `update`,
`setAvailability` and `adjustActiveTaskCount`, and
`WorkOrderRepository.create` and `update`. These reads work but nothing
uses them: `AccomplishmentReportRepository.getById`,
`AuditLogRepository.getForActor`, `ConfigRepository.getPrioritization`,
`updatePrioritization`, `getDuplicateDetection` and
`updateDuplicateDetection`, `FacilityRepository.getAssetById` and
`getAssetsForFacility`, `FeedbackRepository.getById`, `getByWorkOrder`,
`getByRequestor` and `getInRange`, `InventoryRepository.watchLowStockItems`,
`getTransactionsForItem` and `getTransactionsForWorkOrder`,
`DamageReportRepository.getById`, `TaskRepository.getById`,
`ToolRepository.getToolById`, `getOpenLoansForPersonnel` and
`getLoanHistory`, `UserRepository.watchById`, `getAll` and
`getPersonnel`, and `WorkOrderRepository.getById`.

**Flagged.**

- The brief said the category screen did not exist; 4.A and 4.C's review
  panel sets it, and it moved with the rest.
- FCM keeps only each phone's token. A push to a closed app still needs
  a server to send it; notices appear in the app as before.
- The console's Kanban columns can still move a work order to For Review
  or Completed without an accomplishment report (an administrator may
  make any move the lifecycle allows); unchanged, on the still-to-do
  list. *Fixed in 7.B (§22).*
- A free Supabase project pauses after a week without use, and must be
  resumed from the dashboard before a demo.
- **Nothing has run against a real Supabase stack yet.** This machine has
  no Docker. The SQL tests ran on PGlite (Postgres 18 in Node, where
  Supabase runs 17, with a stub of Supabase's `auth` and `storage`
  schemas, `tool/sql_tests`) and the function on Deno. `npx supabase test db`, `tool/storage_api_test.mjs`
  and the e2e flows wait for Docker. Importing the hosted signing key, and
  Supabase accepting the function's tokens with it, wait for the hosted
  project. *Since done (2026-10-20): every set passed on the local Docker
  stack, and on the hosted project the imported key signs the tokens
  Supabase accepts; the whole report lifecycle ran there
  (docs/manual_deploy.md, "Check it works on live").*
- Firestore and Storage keep their old data and rules until the move is
  done; locking them afterwards is Chris's decision (docs/manual_deploy.md).

## 22. Objective 7: one system, tested, ready to present

**Scope and sources.** Chris's brief of 2026-10-20: finish every
unfinished objective so the whole system is complete and running. The
manuscript and the WBS are the authority. No invented UI: Figma or the
PDFs, otherwise a plain working screen listed for the GUI pass. Open
manuscript questions are asked, or made configurable and flagged. Nothing
works around a Blaze-only feature. Only Objective 7 was unfinished:

- 7.A: join the faculty and staff app, the personnel app, the console and
  the backend into one working system;
- 7.B: functionality and usability testing, fixing what it finds;
- 7.C: documentation, deployment and the final presentation.

Checking the manuscript (§1.5, §3.4) against what was built found two
administrator requirements with nothing behind them:

- managing system notifications: the console's Notifications page was
  disabled;
- modifying assignments: work could be assigned, never reassigned.

The weights, score bands and duplicate rules had no editor either
(still-to-do item 2).

**7.A: the administrator's notifications (Figma `202:5608`).** The
Notifications page follows the frame:

- the header, with **Mark All as Read**;
- the All, Unread, Reports and System filters, and a date range;
- unread rows tinted, each row with its icon tile, a priority tag and the
  record number in bold;
- **View Older Notifications**, 50 at a time.

The bell and the sidebar open it, and the sidebar counts the unread. A
row opens what it is about: the report, the work order, Inventory, or
User Accounts.

The manuscript says the administrator manages "system notifications" but
not which events reach them. **The six events are derived** from the
frame's examples and the console's pages; confirm them with the adviser:

1. A report is submitted ("New urgent report submitted" when the
   requestor chose High or Critical).
2. A technician starts work.
3. An accomplishment report waits for sign-off.
4. A technician requests materials.
5. A sign-up waits for approval.
6. A material reaches its minimum or runs out.

Database triggers write them (`20261020111840_admin_notifications.sql`),
so no path that makes the change can skip the notice. Each goes to every
active administrator except the one who acted. They fire only for a
signed-in caller (`app.uid()`), so loading the demo data or moving the
old data does not flood the list. Five of the types are new, in
`notifications_type_check` and `NotificationType`; the low-stock notice
uses the existing `lowStockAlert`. The phones' Alerts tab knows them too.

**7.A: reassigning a work order (§3.4, "modify ... assignments").**
`reassign_work_order` is the administrator's. It hands pending or
in-progress work to one other active technician:

- the assignee, both technicians' open-work counts and the unfinished
  tasks move;
- each linked report gets a history entry ("Reassigned to …"), and its
  timeline shows the newest assignment;
- the requestor, the new technician and the former one are told;
- the audit entry says who had it.

Finished work, an account that is not an active technician, and the
technician who already has the work are refused, each with the reason.
The work order's page offers **Reassign** while the work is open. Its
dialog lists the active technicians, the matching trade first, then the
least busy. No frame exists for it, so it is a plain dialog, listed for
the GUI pass.

**7.A: Settings for the scoring and the duplicates.** Under the keyword
editor (§18), Settings gains two sections. Each shows its effect on a
sample report before saving.

- **Priority scoring**: which weights are in use, both weight sets, the
  score bands, and the Frequency window with the report counts that
  make a 2, 3 or 4.
- **Duplicate detection**: on or off; what is compared (the facility or
  asset's QR code, the stated location, the damage type); the
  description similarity; the window, in hours.

**Flagged:** both of the manuscript's weight sets are stored and
editable. Chris chose the formula's on 2026-10-12, and Table 3.2 still
needs correcting. The administrator rates all four criteria in review,
also Chris's decision (§18).

`update_config` now refuses any setting the app could not read
(`20261020111849_config_validation.sql`), so a setting saved some other
way cannot break the scoring or the classification:

- weights from 0 to 100, at least one above zero;
- ratings from 1 to 4 (Table 3.4);
- score bands between 1.00 and 4.00, falling from Critical to Low;
- a Frequency window of 1 to 365 days, with counts that rise;
- a duplicate window of 1 to 2160 hours;
- known damage types only, and keywords of 1 to 80 characters. This is
  a backstop: the keyword editor itself asks for 3 to 60.

The Settings frame (`61:5550`) shows a system information card, not
these sections, so they are plain and listed for the GUI pass.

**7.A: the dashboard links.** **View All** opens Reports, and each
recent report opens its page. The 2.A placeholders are gone.

**7.A: models free of Firebase.** This supersedes §21's "the models did
not change" and "Reading rows as documents".

- Models read a `DataRecord` (an id and its fields) with `fromRecord`,
  and write `toFields()`.
- Times are UTC `DateTime`s (`RecordConverters`, which replaces
  `FirestoreConverters`). A geo-tag is a `GeoCoordinates` (`core/data`).
- `RowRecord` turns a Postgres row into a `DataRecord`.
- `cloud_firestore` is a dev dependency, for the test harness only, which
  converts with `firestoreRecord` and `.forFirestore`.
- `firebase_initializer.dart` and `firebase_error_mapper.dart` moved to
  `core/services/firebase`. `main.dart` registers the background message
  handler through the FCM service.

Firebase is imported in `core/services` only, apart from the generated
`firebase_options.dart`.

**7.A: one command runs it all.** `tool\run_local.cmd` (untracked until
Chris decides) does the following:

1. starts the Supabase stack, or reuses it;
2. the first time, writes the token exchange's local secrets;
3. starts the Auth emulator on Java 21, in its own window;
4. adds the sign-in accounts;
5. runs the app with the stack's key.

`-Server` serves the app on a fixed port, `-Reseed` loads the demo data
again, and `-Stop` stops everything. The seed now adds ten notices for
each of the two administrators.

**7.B: the board can no longer skip the sign-off.** This was still-to-do
item 8, confirmed on live on 2026-10-20. An administrator dragged a work
order For Review → In Progress → For Review → Completed in nine
seconds, and its accomplishment report was never reviewed.

`set_work_order_status` now only starts work, Pending to In Progress, for
everyone (`20261020111846_work_order_signoff.sql`). For Review comes only
from the technician's report. Completed, or a send-back, comes only from
`review_accomplishment`.

The board follows the same rules:

- Pending's menu starts the work.
- A card waiting for sign-off opens its accomplishment report. This
  happens from its menu, or when it is dropped on Completed or In
  Progress.
- A card dropped on For Review gets a message saying how work gets there.

**7.B: other bugs found and fixed.**

- The board's date filter hid open work older than the period, so
  overdue work vanished after 30 days. The period now narrows finished
  work only.
- Two quick refusals on the board queued their messages. The newer one
  now replaces the older.
- Starting a task with a proof photo wrote no audit entry
  (`20261020112150_task_start_audit.sql`, still-to-do 20).
- The Alerts test failed between midnight and 00:45, because its "45
  minutes ago" crossed midnight. The app now reads the time from
  `package:clock`, which the tests fix.
- The record-material sheet now picks the technician's only open work
  order. Opening a sheet clears an older message that would cover it
  (still-to-do 10).
- The release check also refuses the local stack's ports, `:54321` and
  `:54322` (still-to-do 17).
- Stale text: the dashboard's 2.A tooltips (still-to-do 7) and the
  faculty Profile's note.
- The new tests caught two bugs in new code before they shipped. The
  score bands were checked in the wrong order. The review menu's item
  never fired, because a `PopupMenuItem` with no value counts as
  dismissed.

**7.B: the test plan.** docs/testing.md does three things:

- maps each requirement in §3.4 and §1.5 to the tests that prove it;
- says how to run each test set;
- gives the team's usability tasks for each role.

**7.C: the documents.**

- docs/demo_script.md: the defense walkthrough.
- docs/local_setup.md and docs/manual_deploy.md: the five new
  migrations, and the order for going live.
- docs/data_dictionary.md: the new notification types and rules.
- supabase/README.md and the README.

**Flagged.**

- Push to a phone whose app is closed still needs a server: Cloud
  Functions, on the Blaze plan. Not built, by the brief's rule (§16).
- The six notice events are derived; confirm them with the adviser.
- Map View (Figma `202:5356`) is not in the manuscript; its sidebar item
  stays disabled. (Built on 2026-11-12 from the manuscript's geo-tagging
  passages: §25.)
- The Settings frame's system information card is not a manuscript
  feature, and is not built.
- Usability testing with users, and the camera, GPS, scanning and
  notifications on real phones, are the team's (docs/testing.md).
- `docs/diagrams` (untracked): `generate.mjs` redraws the application
  architecture, deployment, and development-versus-production diagrams
  for the Supabase design. The context diagram and the data flow
  diagrams still predate Objectives 4 to 6, and the second stage (PNG
  and PDF) waits for approval.
- The 35 unused repository methods (§21) are still Chris's to decide on.

## 23. Deleting a material (2026-11-05)

Chris asked for a delete option on the Inventory page's Consumable
Materials.

**A delete that keeps the ledger.** Every ledger entry points at its
material, and the ledger is never changed or removed (§3.4
Auditability; `stock_ledger.sql`). A material that ever held stock,
which is nearly every one, cannot leave the table. So deleting marks it
deleted (`inventory_items.deleted_at`), as a room is deactivated and a
tool retired:

- the repositories never return it: not listed, not found by its id or
  its code, so it leaves the cards, the totals, the low-stock alerts,
  scans and the technicians' material lists;
- its stock history stays, and the work orders, requests and reports
  that name it read as they were written;
- the database refuses anything new on it (triggers): a ledger entry,
  an edit, a recorded use, a set-aside, a request;
- its code is free: the unique index on `qr_code` covers only the
  materials still in the inventory, so it can be re-added under the
  same label;
- the audit entry records the stock it still had. The stock is not
  written off in the ledger: a write-off would read as a stock count
  and send an out-of-stock notice for a material nobody keeps any more.

**Refused while open work counts on it**: recorded as used on pending
or in-progress work (not yet off stock), set aside for it, or on a
request waiting for review. The message names the work order or
request. Finished work does not block it.

**Where.** A **Delete** button in the material's Edit dialog (the
card's pencil) and in its details (a click on the card), each asking
first. Not on the card itself: at the console's usual width a card is
about 180 pixels wide, and a third button there would squeeze out the
quantity. No design covers it; listed for the GUI pass.

**Not built**: undoing a delete. Re-adding the material under the same
code works, but starts a new history.

Migration `20261105104825_delete_material.sql`; tests
`supabase/tests/material_delete.test.sql`,
`test/unit/repositories/inventory_deleted_test.dart` and two in
`test/widget/inventory_screen_test.dart`.

## 24. A console for every screen size, and delete everywhere (2026-11-08)

Chris asked for the admin web to fit desktop, laptop, tablet and phone
browsers, and for a delete button on everything the console lists, with
damage reports and work orders archived instead of deleted.

**Responsive layout.** The Figma frames are 1440 wide; above 1200 the
console is laid out as drawn. `core/constants/breakpoints.dart` holds the
widths:

- 1200 and up: the design's 305 px sidebar.
- 720 to 1200: the sidebar as an icon rail (76 px), names in tooltips,
  the low-stock count as a bubble.
- Below 720: the sidebar in a drawer behind a menu button in the top bar;
  pages keep a 16 px margin instead of 32.
- The top bar's card, narrower than 640, keeps the title, a page's own
  control, Export Data as an icon, and the bell; the date, the disabled
  Report New Damage and Help buttons return with the room. On a phone
  the bar is a single row (menu, title, export, bell) without the logo
  or the avatar.
- The header (2026-11-09, matched to the dashboard frame): 80 px of
  white across the whole window, the GSUhub logo over the sidebar's
  column (150 px beside the icon rail), the controls in a white card
  with a soft bottom shadow that starts where the sidebar ends, the
  section name in grey after the divider, and the avatar on its own at
  the right. The 13 px gold rule runs full width under it, and the
  sidebar starts below the rule.
- Tables keep their columns and scroll sideways inside their card when
  narrower than the columns need (`core/widgets/scroll_when_narrow.dart`,
  used by `AppDataTable` and the custom tables). The page itself never
  scrolls sideways.
- Stat rows go from four columns to two, then one; filter bars, button
  rows and legends wrap; section headers put their control under the
  title on a phone; the Analytics donut goes above its legend.
- `test/widget/responsive_console_test.dart` opens every console page at
  360, 768, 1024 and 1440 px over a full set of data and fails on any
  overflow.

**Delete.** Firestore holds no GSUhub data since Objective 1 (§21), so the
"security rules" for delete are the database's: each delete is a
security-definer function that checks the caller is an administrator,
refuses what something open depends on, and writes the audit entry; the
tests are pgTAP (`supabase/tests/console_delete_archive.test.sql`,
`material_delete.test.sql`). Every delete asks first, naming the item
(`core/widgets/confirm_delete_dialog.dart`), shows a refusal in the dialog,
and announces success; the lists are live, so the row goes at once.

| List | What delete does | Refused while |
|---|---|---|
| Consumable materials | Marks it deleted (§23) | recorded as used on open work, set aside, on a pending request |
| Tools | Marks it deleted; loans keep it; tool ID and code freed | out on loan |
| Rooms | Marks it deleted; reports keep it; code freed | open reports or work orders about it, equipment in it |
| Equipment | Marks it deleted; reports keep it; code freed | open reports about it |
| User accounts, Personnel | Removes the profile (and the person's notifications) | one's own; open work orders; a tool on loan; **any record** naming them: then deactivate instead |
| Damage reports | **Archives** it (never deleted) | not closed, merged or rejected |
| Work orders | **Archives** it (never deleted) | not completed |

Marking deleted rather than removing: every one of those rows is named
by records the manuscript keeps (§3.4 Auditability): the stock ledger,
loans, reports, work orders. Removing them would break those records or
need them removed too. A deleted row is left out of every list, picker
and scan, nothing new can happen to it (triggers refuse edits, loans,
reports against it), and its code can be reused.

Archiving sets `archived_at` and nothing else: the status (including the
manuscript's own ARCHIVED status, which is a lifecycle outcome, not this),
the timeline, the audit trail, and the requestor's and the technician's
views are unchanged. The Damage Reports list and the Work Orders board
leave archived ones out; their **Archived** filter shows them, with
Restore. Analytics still counts them: they are history.

**Accounts and Firebase.** Deleting an account removes its profile; the
sign-in admits no one without a profile (`FirebaseAuthService`), so the
person can no longer use GSUhub. The Firebase Authentication login itself
stays: removing it needs the Admin SDK on a server. Cloud Functions need
the Blaze plan, so by the brief it is not built; an administrator can
delete the login by hand in the Firebase console (Authentication → Users).

**Not given a delete, on purpose:** the audit trail and the stock ledger
(insert-only, §3.4); accomplishment reports, feedback and tool loans
(records of work done); material requests (decided records; a pending
one is declined); notifications (messages to their reader, already marked
read; auditing each removal would be noise); a work order's tasks keep
their own delete (5.A).

Migrations `20261108141827_console_delete_and_archive.sql`; tests
`supabase/tests/console_delete_archive.test.sql`,
`test/widget/console_delete_test.dart`,
`test/widget/responsive_console_test.dart`.

## 25. Map View, from the manuscript's geo-tagging passages (2026-11-12)

The sidebar's Map View item was drawn in the design (Figma `202:5356`)
and left disabled since 2.A, because the manuscript has no Map View
section. It still has none. The page is built from what the manuscript
does say a geo-tag is for, and from nothing else:

- §1.5 lists "facility damage reporting with descriptions, photo
  evidence, facility or location details, and geo-tagged coordinates" and
  "web-based monitoring and management of facility damage reports".
- Chapter II, "Geo-Tagging and Location-Based Reporting": the system
  "captures approximate device coordinates at submission, helping
  administrators and personnel pinpoint concerns across large campus
  areas or when a written description is unclear"; coordinates "are
  combined with the facility name, location description, photo evidence,
  and QR code identification so personnel can cross-check and locate
  concerns more quickly"; geo-tagging "serves only as a supplementary
  reference for verification and response".
- §1.5's limitation: the coordinates' accuracy depends on the phone's
  location services.

**What it does.** `/admin/map`
(`features/map_view/presentation/`): one pin per geo-tagged damage
report, at the coordinates stored with it at submission, on the same
OpenStreetMap tiles the faculty and staff app already shows a geo-tag on
(no API key, no billing). The reports are listed beside the map, newest
first. Choosing a pin or a row shows what the manuscript reads a geo-tag
together with: the facility (and whether it was identified by QR code),
the requestor's location description, the photo evidence, with the
status, priority and category, and **Open report** leads to the report
page, where review and assignment already happen. Open reports by
default ("for verification and response"); the **Finished reports**
filter adds the completed, closed and rejected ones. A note under the
map says, in the manuscript's terms, how far to trust a pin, and counts
the reports filed without a geo-tag (the geo-tag is optional, so they
are named rather than silently missing). Archived reports stay off the
map, as off every console list (§24). The feed is the live one behind
the reports table, so a new report's pin appears without a reload.

**What it does not do, on purpose.** No density or heat map, no building
outlines, no routes or directions, no live position of personnel, no
map of facilities or equipment, no editing of a geo-tag. None is in the
manuscript. The design's "Campus View" card on Damage Reports (Figma
`198:2968`) showed per-building density bars; it is now a still preview
of the same pins with a link to Map View, without the bars.

**No new data, no new permissions.** The coordinates have been stored
since 3.A (`damage_reports.latitude`/`longitude`), and administrators
already read every report. No migration.

**Layout.** The Figma frame was not consulted (the team's Figma quota);
the page is built from the console's shared widgets (`PageHeader`,
`SectionCard`, `AsyncValueView`, the chips) and is listed for the GUI
pass. Side by side from 1000 px, the reports under the map below that.

**Removed with it.** `core/routing/route_placeholder_screen.dart`, the
bare screen every route once resolved to (§10): Map View was its last
user.

Tests: `test/widget/map_view_test.dart`,
`test/unit/map_view/report_map_data_test.dart`,
`test/widget/admin_shell_test.dart` (the sidebar item),
`test/widget/responsive_console_test.dart` (360, 768, 1024, 1440).

## 26. The phone apps keep their design on every phone (2026-11-12)

The mobile screens were drawn at 390 px wide, with sizes and type fixed
to that width. On a real phone 360 wide with the system font size one
step up (about 115%), the sign-in page read as zoomed in: the card's
contents had 230 px instead of the design's 260, so LOGIN TO DASHBOARD
wrapped onto two lines, the email hint was cut, and the note and the
subtitle ran a line longer each. The same squeeze reached every page: at
320 the bottom bar's "Materials" broke in two and building names broke
mid-word, and at 130% text the home screens' tiles overflowed.

One place fixes it for both phone apps, `shells/app_viewport.dart` (renamed from `shells/mobile/phone_viewport.dart` in §28),
set around the app in `app.dart`:

- **Width.** On a phone narrower than 390, a `/staff/*` or
  `/personnel/*` page is laid out at 390 and scaled down to fit. The page
  is told the design's measurements throughout (window, notch and gesture
  areas, keyboard), so every screen keeps the proportions it was drawn
  with. At 390 or wider nothing is scaled.
- **Text size.** On those pages the phone's font-size setting cannot make
  text larger than drawn; smaller is honoured. The fixed-height cards,
  tiles and buttons have no room for larger text. This is a trade: a
  reader who has set a large system font gets the design's sizes, not
  larger ones. Making every screen reflow for large text is the
  alternative, and is not done.
- **The console is untouched.** `/admin/*` has its own layout for every
  width (§24) and follows the browser's text size.

The wrapper keeps the same widgets around the app on every page (a scale
of 1 where nothing is fitted), so moving between a phone page and the
console, or turning the phone, does not rebuild the open page.

Fixed alongside:

- The sign-in and sign-up buttons' labels stay on one line whatever the
  room (`AuthButton`).
- A recent report with no photo shows a faint picture mark instead of an
  empty square (faculty and staff home).
- The console's report page, on a phone: a History entry's time goes
  under the entry instead of beside it, where a long stamp left the
  entry no room. (This was the test that failed at some times of day.)

Checked in a browser with the real fonts at 360x811 (the phone it was
found on), 320x640 and 412x915, at 115% and 130% system text: both apps,
every page, no overflow. Tests: `test/widget/app_viewport_test.dart`.

## 27. Every phone size, sign-in that fits, and the dead dropdowns (2026-11-13)

**The Building and Room dropdowns that could not be pressed.** In the
faculty and staff report form they are disabled while there is nothing
to choose. On the live system the only registered room had been deleted
(§24), so the form showed two greyed boxes that ignored every press, and
because a report needs a registered room, no report could be filed at
all. Nothing covered or blocked the controls. Three changes:

- A select that cannot open says why when it is pressed: the buildings
  are still loading, could not be loaded, none are registered, the
  building has not been chosen yet, or the building has no rooms.
- With no room registered the form says so in words under the selects,
  with **Check again**, rather than leaving it to a greyed box.
- Deleting the only active room warns the administrator, in the
  confirmation, that faculty and staff cannot file a report until
  another is added (Facilities & Equipment).

The data is the administrator's to restore: rooms are added in
Facilities & Equipment. A chosen value may now take two lines in the
form's half-width selects, where "Engineering Building" was cut short.

**Sign-in and sign-up fit the screen.** As drawn they are 905 and 1046
px tall, more than most phones, so both scrolled. `MobileAuthLayout`
now fits the page to the phone in two steps: the vertical spacing
(`AuthGap`s, the card's padding, the mark) tightens to no less than 35%
of the design's; then, only if needed, the page is scaled to no less
than 85%. It measures itself after layout (height is linear in the
spacing, so one measurement solves it) and re-fits when an error line
appears. With the keyboard up the fit is left alone and the page
scrolls, so the focused field comes into view instead of the page
shrinking. A phone too short even for the tightest fit scrolls, as
before.

**The console at 320 px.** Four places ran off a 320-wide screen and
now stack or wrap there: the four rating buttons under each criterion
and the confirm button in a report's review panel; a damage type above
its keywords in Settings; the photo button in the material dialog. Every
form dropdown fills its width, so a long choice is cut with an ellipsis
rather than pushing past the field (the personnel dialog's
Specialization). The Reassign dialog's list shrinks on a short phone.

**How it is checked now.** `test/support/app_fonts.dart` loads the
app's real fonts into a test; without it a test draws every letter as a
square about twice as wide, so "does it fit" was measured wrong (the
cause of the test that failed at some times of day, §26). With them:

- `test/widget/responsive_phone_test.dart`: both phone apps, every
  page, at 320x568, 360x640, 375x667, 390x844, 430x932 and a tablet.
- `test/widget/responsive_console_test.dart`: every console page at
  320, 360, 375, 390, 430, 768, 1024 and 1440.
- `test/widget/auth_fit_test.dart`: sign-in and sign-up need no
  scrolling on seven phone sizes, and the keyboard case.

And in a browser against the local demo data, which reaches states the
tests' sample data does not: the console's pages at 320, 375, 390 and
430, eight of its dialogs at 320x640, and the two dropdowns opened and
chosen from at phone and desktop sizes.

## 28. The console at 90%, the account menu, and the profile pages (2026-11-13)

**The console's size.** At the Figma sizes the console read as zoomed in
on a laptop: a 305 px sidebar and an 80 px header leave little of a
1536 px screen for the work. The reference the team supplied was the
same screen with everything nine tenths the size (the sidebar 343 px
against 381 on a 125% display). `shells/app_viewport.dart` (the phone
apps' `PhoneViewport` of §26, renamed and widened) now draws the console
that way itself: on a window 720 wide or more, every `/admin/*` page is
laid out in a window 1/0.9 times larger and scaled to fit, so each page
is the same design at 90% with more of it on screen. One constant,
`AppViewport.consoleScale`, sets it. A phone-width window keeps the
console's phone layout at full size, where the type is already small.

This is a uniform scale, on purpose: the reference is exactly that, and
retuning every size, padding and type style by hand would have been
hundreds of edits for the same picture. The breakpoints (§24) are
unchanged; they now see the larger layout window, so the full sidebar
arrives at a 1080 px window instead of 1200.

**The account menu.** The header's gold circle (Figma `196:743`) is the
account menu: who is signed in, **My Profile**, and **Logout**, which
asks first (`core/widgets/sign_out_dialog.dart`, shared with the phone).
It opens under the circle, with a ring on hover. The sidebar footer no
longer has a logout button; it still says who is signed in. On a phone
the circle is in the top bar, since the sidebar is a drawer there.
There is no Account Settings entry: the system has no account settings
to open. Sign-out itself is unchanged.

**My Profile** (`/admin/profile`) and the **Profile tab** of both phone
apps share `user_management/presentation/widgets/profile_cards.dart`: a
header card (initials on gold, name, email, role, account status), then
Contact, Work (maintenance personnel only: specialization, availability,
open work orders) and Account. The phone's Logout also asks first. What
the pages do not have, because the system does not: a photo (`users`
has no photo field), an assigned building or room (accounts are not
tied to one), and an Edit Profile button (the manuscript gives account
management to the GSU administrator, §1.5; the page says who to ask).

No design draws the menu, My Profile or the Profile tab; they are built
from shared widgets and listed for the GUI pass.

Tests: `test/widget/app_viewport_test.dart` (the scale),
`test/widget/admin_shell_test.dart` (the menu, at every width),
`test/widget/profile_test.dart`, and the two responsive sweeps.

## 29. Settings in tabs (2026-11-14)

The Settings page had grown into one page about five screens long:
the keywords card at part of the width with the try box beside it, then
priority scoring and duplicate detection at full width, each ending in
its own save button with its own name, sixteen number boxes in four rows,
switches a screen's width from their labels, and wording written for the
team ("manuscript §3.4, Table 3.3"). Rearranged, with what the settings
do and how they are stored unchanged:

- **Three tabs**, Keywords, Priority scoring and Duplicate detection:
  one topic on screen at a time, each in a column no wider than reads
  well (`SettingsTab.maxWidth`). Every tab stays built while another is
  open, so nothing typed is lost by looking at another, and a tab with
  edits that are not saved carries a gold dot.
- **One save bar**, the same on every tab
  (`settings/presentation/widgets/settings_parts.dart`): where the
  settings stand (unsaved, saved, or the defaults still in use), then
  Discard changes and Save changes.
- **Keywords.** The box for a new keyword opens on Add keyword, after
  the last chip, instead of an empty box under each of the seven damage
  types.
- **Priority scoring.** The worked example first, then three named
  groups: Weights (only the set in use is shown; the other is kept and
  shows when chosen), Priority levels, Frequency.
- **Duplicate detection.** The switch with what turning it off does;
  tick boxes before their labels under "Compare on"; the slider with
  its value beside it; the window as a small box marked in hours.
- **Plain wording.** The manuscript's section and table numbers are out
  of what the administrator reads. The two weight sets are "Formula
  weights" and "Table weights".

The second set of weights is still there only because the manuscript's
Table 3.2 disagrees with its formula (§22). Once the table is corrected
the choice can go, and the Weights group becomes four boxes.

Tests: `test/widget/settings_screen_test.dart` (the tabs, the dot, the
save bar, and every tab at 320 and 768 wide with the real fonts).

## 30. The project reorganized for finding things (2026-11-14)

The team asked for a folder structure where any feature can be found
quickly during the defense, with a README and a code guide. The project
was already arranged by feature (`lib/features/<feature>/` with `data`,
`domain` and `presentation`), so it was not rebuilt. What made features
hard to find was fixed: three features were scattered across other
features' folders, one folder name was ambiguous, and several shared
files were named for one app. Nothing in what the system does changed:
no screen, rule, database function, table or migration.

**Moved and renamed** (every move a `git mv`, so each file's history
follows it; every import was recomputed from the file's new place):

| Was | Now | Why |
|---|---|---|
| `lib/features/reporting/` | `lib/features/damage_reports/` | "reporting" could be read as report generation (that is Analytics) |
| `reporting/presentation/map/` (3 files), `reporting/presentation/submission/widgets/geo_tag_map.dart` | `lib/features/map_view/presentation/` | Map View and geo-tagging had no folder of their own |
| `lib/features/qr_labels/` (3 files), `lib/features/scanning/` (2 files), `reporting/presentation/submission/qr_scanner_screen.dart`, `facilities/presentation/qr_lookup.dart` | `lib/features/qr_codes/` (`domain/`, `presentation/`) | QR generation and scanning were spread over four folders |
| `inventory/presentation/widgets/tool_dialogs.dart` | `lib/features/tools/presentation/widgets/tool_dialogs.dart` | The tools' screens lived in the inventory feature |
| `auth/presentation/login_screen.dart` (`LoginScreen`) | `admin_login_screen.dart` (`AdminLoginScreen`) | Pairs with the phone sign-in |
| `auth/presentation/requestor_login_screen.dart` (`RequestorLoginScreen`) | `mobile_login_screen.dart` (`MobileLoginScreen`) | Maintenance personnel sign in there too |
| `auth/presentation/widgets/requestor_auth_layout.dart` (`RequestorAuthLayout`) | `mobile_auth_layout.dart` (`MobileAuthLayout`) | Laid out the shared sign-in |
| `user_management/presentation/requestor_profile_screen.dart` (`RequestorProfileScreen`) | `mobile_profile_screen.dart` (`MobileProfileScreen`) | Both phone apps' Profile tab |
| `notifications/presentation/alerts_screen.dart` (`AlertsScreen`) | `mobile_alerts_screen.dart` (`MobileAlertsScreen`) | Both phone apps' Alerts tab |
| `shells/requestor/requestor_title_row.dart` (`RequestorTitleRow`) | `shells/mobile/mobile_title_row.dart` (`MobileTitleRow`) | Used by pages of both phone apps |
| `core/constants/firestore_paths.dart` (`FirestorePaths`) | `core/constants/table_names.dart` (`TableNames`) | The names are the Supabase tables'; the old name dated from before Objective 1 |
| `test/support/firestore_backend/features/reporting/` | `.../features/damage_reports/` | Mirrors the feature's new name |
| `test/widget_test.dart` | `test/widget/app_test.dart` | The template's name, for the app-level tests |
| `test/widget/login_screen_test.dart` | `test/widget/admin_login_screen_test.dart` | Follows its screen |
| `test/unit/facilities/qr_lookup_test.dart`, `test/unit/personnel/scan_resolver_test.dart` | `test/unit/qr_codes/` | Follow the QR code |
| `test/unit/presentation/report_map_data_test.dart` | `test/unit/map_view/` | Follows Map View |

**Code moved between files**, unchanged otherwise:

- The console's "Tool Assets & Tracking" table (`_ToolsSection`,
  `_ToolTable`, `_TableFooter`) left
  `inventory/presentation/inventory_screen.dart` for
  `tools/presentation/tools_section.dart`, as the public `ToolsSection`;
  the Inventory page still shows it in the same place.
- `allToolsProvider`, `toolProvider`, `openLoansProvider` and
  `toolLoanHistoryProvider` left `inventory/presentation/inventory_providers.dart`
  for `tools/presentation/tool_providers.dart`.
- `consoleScanLauncherProvider` left the inventory screen for
  `qr_codes/presentation/qr_scanner_screen.dart`, beside the other two
  scan launchers.

**Corrected:** doc comments that described a shared file as one app's
own (the title row, the phone sign-in, the Alerts tab, the scan
resolver); the Alerts tab's also still said it reads Firestore.

**Removed, then put back:** the `cupertino_icons` dependency. Nothing in
GSUhub's own code uses it (the app draws Material icons only), but with
it gone the release builds warned that the compiled app still refers to
its font, from code in Flutter or a package rather than ours. It went
back in, unchanged, rather than risk icons drawn as empty boxes. No
files were deleted by the reorganization.

**Written:** the README, rewritten around what a reader needs (overview,
technologies, structure, setup, running the console, backend and phone
apps, the database connection, the main modules), and `CODE_GUIDE.md`, a
feature-by-feature map from each screen to its controller, repository,
database function and tests.

**Left as it was, on purpose:**

- Tests stay arranged by kind (`unit/`, `widget/`, `e2e/`), with
  `docs/testing.md` mapping each requirement to its tests.
- Rooms and equipment stay one feature (`facilities/`): equipment
  belongs to a room, and one page manages both.
- Maintenance management stays three features (`work_orders/`,
  `tasks/`, `accomplishment/`), each with its own tables; the code guide
  groups them.
- Screens are not split into `admin/` and `mobile/` subfolders: the file
  names say which app (the naming conventions in `CODE_GUIDE.md`), and
  the split would have moved a hundred more files for the same answer.
- `scripts/` and `tool/` keep their names and contents: the team runs
  `.\scripts\deploy_web.ps1` and `tool\run_local.cmd` as they are.
- Kept although rarely used: `tool/migrate/` (the Firestore → Supabase
  migration, documented and tested, never needed because the live
  Firestore held no data), `firebase/` and `test/rules/` (the Firestore
  rules, until Firestore is locked), and `docs/diagrams/`, untouched.

## 31. Sessions end after 30 minutes of inactivity (2026-11-14)

*The limit is 15 minutes since 2026-11-15 (§37); the design below is
unchanged.*

**The brief (Chris, 2026-11-14).** Sign people out after 30 minutes
without activity, on the web console and on both phone apps alike.
Activity is mouse movement, clicks and keys on the web, taps and other
touches on the phone, and moving between pages. Warn at 28 minutes with
a countdown; any interaction during the warning resets it; at 30 minutes
end the session and show the sign-in page. And: "handled securely by the
backend, not just through frontend timers." Never sign out someone who
is using the app.

**Two clocks, and the database's is the one that counts.** A timer in
the app can warn and sign out politely, but a client that ignores its
timer (a tampered build, a browser tab with scripts paused) would keep a
working token. So the database decides, in the one place every policy
and every function already pass through:

- The token exchange now copies Firebase's `auth_time` — when the
  password was last typed — into the Supabase token. A fresh sign-in is
  activity in itself, which is how an idle account comes back without
  any record having to change first.
- `app.user_activity` (schema `app`, not exposed by the API) holds when
  each account last did something. The app records it through
  `touch_session` while it is being used, at most once a minute
  (`SessionPolicy.touchInterval`): one small upsert per active user per
  minute, not a write on every request.
- `app.active_role()` requires activity, or a sign-in, within
  `app.inactivity_limit()` (30 minutes), besides an active account. Past
  it the caller is nobody: reads see no rows, Realtime delivers nothing,
  and `require_active` / `require_admin` refuse with a new code,
  **PT401**, whose message says the session ended. `touch_session`
  checks the same thing first, so touching late revives nothing.
- A token without `auth_time` and an account with no record count as
  alive. Only the exchange can mint tokens, and it has always set the
  claim since this change; the tests' own tokens set `sub` alone.

Why not simply shorten the token's life to 30 minutes: the app renews a
token a minute before it expires whether or not the person is active,
and a token minted at minute 29 of activity would be good for 30 more
idle minutes. The activity record is exact to the minute.

Why RLS stays silent (no rows) rather than raising PT401 too: policies
are also evaluated by Realtime for every change it considers delivering,
and an exception there is noise at best. The functions raise; the app's
own timer is what the person normally meets; and the first function call
or `touch_session` after an idle gap surfaces PT401 if the timer somehow
did not fire.

**In the app** (`lib/core/session/`):

- `InactivityMonitor` keeps the time of the last activity and compares
  it with the wall clock every second — not by counting ticks, so a
  laptop closed for an hour or a phone app left in the background wakes
  to a session that has ended. Phases: active, warning (28:00 on), expired.
- `SessionActivityListener` wraps the whole app, outside the router: a
  translucent `Listener` for presses, drags, mouse movement and scrolling,
  a `HardwareKeyboard` handler for keys, the router's delegate for page
  changes, and `AppLifecycleListener.onResume` so a phone app checks the
  clock the moment it returns to the foreground. It consumes nothing.
- `SessionWarningOverlay` draws the warning and its countdown over the
  page, in the tree rather than as a dialog route: it sits above the
  router, so it shows over any page and over any dialog a page has open,
  and it needs no Navigator. The brief counts mouse movement as activity,
  so the warning disappears the moment the person does anything; its
  buttons ("Stay signed in", "Sign out now") say so in words.
- `SessionWatch` ties them together: starts and stops the monitor with
  the sign-in, throttles the touches, and on expiry retires the phone's
  push token, signs out through the same `AuthController`, and sends the
  person to their area's sign-in page with the page remembered
  (`AppRouteGuard.signedOutLocationFor`), so signing in again returns
  them to where they were. The sign-in page shows a neutral notice
  (`LoginState.sessionNotice`): "You were signed out after 30 minutes of
  inactivity." A PT401 from any call, caught by the Supabase call guard's
  new `onFailure` hook, ends the session the same way.
- `SessionPolicy` holds the numbers; a unit test reads the migration and
  checks they match the database's.

**Deploying it, in this order:** the Edge Function first
(`npx supabase functions deploy firebase-token-exchange`), then the
migration (`npx supabase db push`). The other way round, a person whose
last recorded activity is older than 30 minutes could not sign back in
until the function was issuing `auth_time`, because nothing would prove
their sign-in was fresh.

Tests: `supabase/tests/session_inactivity.test.sql` (25), the exchange's
`auth_time` tests, `test/unit/core/inactivity_monitor_test.dart`,
`test/unit/core/session_backend_test.dart`, and
`test/widget/session_expiry_test.dart` (the warning and the countdown,
any tap, mouse movement or key clearing it, the sign-out and the notice
on the phone and in the console, a phone waking past the limit, the
database's refusal, the once-a-minute touch, and returning to the page
after signing in again).

## 32. The header as one bar, and the account button (2026-11-15)

**The direction (Chris, 2026-11-15).** The Figma stays the visual
reference: no redesign, a refinement. "Formal, professional, clean,
organized"; keep the sidebar, the logo, the purple, gold and white;
remove decoration that does not earn its place. Two concrete items came
with it: the header's inset white card, which read as a second bar
floating inside the first, and the plain gold circle, which did not read
as a button.

**One bar.** `AdminTopBar` (§24) drew the design's controls in a white
card with its own shadow, inside the white header, with the avatar
outside it. The card is gone: the header is one 64 px white bar (was 80
with the card's inset), the logo over the sidebar's column, a hairline,
the page's name in the title weight, the date, and at the right Export
Data, Report New Damage, the bell, Help, a hairline and the account
button. The 13 px gold rule still runs under it, full width, and the
sidebar still starts beneath the rule. What the page's name used to
share with the date at the right of the card now sits at the left, where
a title belongs. Narrower windows drop the date (below 940 px of header)
and the disabled Report New Damage (below 820), then fall back to the
compact row (title, a page's control, Export as an icon, the bell) as
before; the phone's bar is unchanged.

**The account button.** The gold circle now carries the signed-in
person's initials (the generic figure until the profile is read), with a
chevron that says it opens and a tinted pill under the pointer. The menu
gained the person's avatar and a role pill in its heading, and a
**Settings** entry, which opens the system's Settings page the sidebar
also opens. There is still no *Account* Settings: the system has none
(§28). Logout still asks first; sign-out is unchanged.

**Also fixed on the way.** The shell's phone drawer was sized with
`AdminSidebar.width.clamp(0, width - 56)`, which throws for a window
narrower than 56 px. Headless Edge reports such a width for a frame
while resizing, and the console threw an `ArgumentError` on every frame
until the size settled. The drawer is now `(width - 56).clamp(0,
AdminSidebar.width)`.

Checked in Edge at 1440, 1280, 1024, 900, 768 and 390 px, the account
button under the pointer and the menu open (screenshots), and by
`test/widget/admin_shell_test.dart` and
`test/widget/responsive_console_test.dart`.

## 33. Inventory Management in tabs (2026-11-15)

The first of five refinements under the direction in §32 (Chris,
2026-11-15: the Figma stays the reference; refine, do not redesign; one
commit each). The Inventory page stacked Figure 15's two halves and the
material requests on one scroll: the four summary cards, then Material
Requests (only when there were any), then Consumable Materials, then
Tool Assets & Tracking, about three screens on a laptop and far more on
a phone. The tools table was out of sight below every material card.

- **Three tabs under the cards**, Materials, Requests and Tools, one on
  screen at a time. Each tab holds exactly the section it held before,
  heading, controls and all: Consumable Materials with its search,
  category filter and Add Material; Material Requests with Approve,
  Decline and Show recently decided; Tool Assets & Tracking with Scan QR,
  Add New Tool, the table and its pages. Nothing moved between them and
  no button changed. The cards stay above the tabs, since they sum the
  whole store.
- **The Requests tab counts what waits** for review in a gold pill, so
  the administrator sees there is something to decide without opening
  it. The section used to hide itself when there was nothing; the tab is
  always there, and says when nothing has been requested yet.
- **Every tab stays built** while another is open, so a search, a
  category filter or the table's page survives a look at another tab;
  only the open one is laid out, painted and reachable by the keyboard
  (`ConsoleTabPages`).
- **The address can name the tab**: `/admin/inventory?tab=requests`
  opens on Requests, which is where the *Materials requested* notice now
  leads (`RoutePaths.adminInventoryTab`); a low-stock notice still opens
  the page as it opens by default, on Materials. An unknown name opens
  Materials.
- **One tab component for the console.** Settings' tab row and pages
  (§29) moved from the Settings screen to
  `lib/core/widgets/console_tabs.dart` (`ConsoleTabBar`,
  `ConsoleTabPages`), gained the count pill, and are what both pages use.
  Settings looks and behaves as it did, including the gold dot for
  unsaved edits.

Checked by `test/widget/inventory_screen_test.dart` (the tabs, the count,
what was typed surviving a switch, `?tab=`, the notice landing on
Requests, and every earlier test on the tab its subject now lives on),
`console_delete_test.dart`, `settings_screen_test.dart` and the page at
every width in `responsive_console_test.dart`, and by rendering the page
at 1440 and 390 px with the real fonts.

## 34. One menu per table row, and the emergency card gone (2026-11-15)

The second refinement under §32's direction.

**The reports table's row.** The design (`196:1371`) ends each row with
View and four icons: assign, edit, merge, delete. Two of the four were
never functions of the console. Editing a submitted report is not an
administrator's function (a report is a record; corrections go through
GSU), and merging duplicates has repository support from 1.B but no
objective that surfaces it. So every row carried two greyed-out icons
whose tooltips explained why they did nothing, next to an assign icon
that was grey on most rows too. The row now ends in **View** and one
**⋮ menu**:

- **Assign**, offered when the report is approved and has no work order.
  Enabled when the damage type and official priority are confirmed; until
  then the entry is there but disabled, with the reason under it, since
  the repository would refuse (§18). Rows in any other state do not list
  it: the way to assignment runs through the report's page.
- **Archive**, or **Restore from archive**: the console's delete for a
  report (§24). Disabled with the reason on a report that is not closed,
  merged or rejected.
- Edit and merge are gone. If merging is ever brought into scope it goes
  here, as an entry, not as an icon on every row.

**The work orders table's row.** It had no actions at all: the number
was a link, and the board's cards had the moves and Archive in their
menus. The row now ends in the same View and ⋮ as the reports table,
and the menu offers what the board's card menu offers in that column
(§22): *Move to In Progress* for pending work, *Review the
accomplishment report* for work waiting for sign-off, and Archive or
Restore for completed work, through the same controller and the same
confirmations. Work in progress has no move, as on the board, and the
entry says archiving waits for completion.

**One pair of widgets** draws both (`lib/core/widgets/row_menu.dart`):
`RowViewButton`, the design's olive View; `RowMenuButton`, the ⋮, whose
tooltip names the row ("Actions for #REP-12") so screen readers and
tests can tell one row's menu from another's; and `RowMenuEntry`, a menu
line with the reason in a caption when the row cannot do it now. The
Actions column narrowed from 190 to 120 px.

**The emergency card.** "Need urgent assistance?" with Dispatch
Emergency Team (`198:2991`) was drawn as designed with the button
disabled, since emergency dispatch appears nowhere in the manuscript's
requirements: no recipient, channel or record for it exists. A
disabled call-to-action in the brand's amber, on every visit, read as
something broken. The card is removed; the Campus View map has the row
to itself. Its icon and two text styles went with it. Should emergency
dispatch ever be specified, the card is one commit away in the history.

Tests: `test/widget/reports_screen_test.dart` (the menu's entries and
reasons by status; no emergency card), `work_orders_screen_test.dart`
(the table's menu moves through the repository; reasons by status),
`console_delete_test.dart` (archive and restore through the menu) and
both pages at every width in `responsive_console_test.dart`.

## 35. The dashboard's chart: open reports by priority (2026-11-15)

The third refinement under §32's direction.

**What was there.** "Monthly Report Volume by Building" (`196:781`)
compared this month's reports with last month's, per building, five
bars. The design's numbers were illustrative; the real ones were zero
on nearly every bar, because a campus unit files a handful of reports a
month and the chart split them by building and then by month. A chart
that reads 0 on every visit is decoration, and the first thing on the
dashboard below the table.

**What is there.** "Open Reports by Priority": one bar per level,
Critical first, in the level's own colour, the colour its chip carries
in every table. The bars are scaled against the busiest level. The
solid part of a bar is the reports whose level an administrator has
confirmed; the pale part still carries the system's recommendation or
the requestor's own choice, which the manuscript has confirmed before
work-order assignment (§1.5, §18). So the chart answers the two
questions the dashboard is opened for: how much is open, and how much
of it still waits for a decision. The card's key says what solid and
pale mean; each bar reads to a screen reader as "High: 3 open reports,
1 awaiting confirmation".

**Where the numbers come from.** The same live stream as the stat
cards (`reportsStreamProvider`, every row of `damage_reports`, not a
page of it), counted in `openReportsByPriorityProvider`: open statuses
only, by `effectivePriority`, split on `isPriorityConfirmed`. The four
totals add up to the Damage Reports page's TOTAL OPEN, and move the
moment a report does. It is not a database aggregate, for one reason:
the level in force is the administrator's decision, falling back to the
recommendation and then to the requestor's choice, and the model
resolves that in one place; an SQL `coalesce` would be a second copy of
the rule. Nothing on the card is a constant: with no open report it
says so instead of drawing four empty tracks.

`building_volume_chart.dart` is gone; `priority_chart.dart` replaces
it. Tests: `test/widget/dashboard_populated_test.dart` (the counts by
level from a fixture with one confirmed and two recommended levels and
one completed report, the key, and the card at 360 px) and
`dashboard_screen_test.dart` (the empty state).

## 36. One page header, one rhythm, one button (2026-11-15)

The fourth and fifth refinements under §32's direction, in one commit
because they edit the same lines: how each console page opens, and the
spacing, type and buttons around it.

**One header.** Thirteen pages opened thirteen ways: a `PageHeader`
with a title column and an action (Damage Reports, Personnel, Map
View, Notifications, My Profile), a bare title and subtitle (Work Order
Management, Task Assignment, User Accounts, Settings), a title with no
subtitle (Analytics), a `Wrap` of its own (Facilities & Equipment), and
no title at all (Dashboard, Inventory Management), with the gap under
the title anywhere from 20 to 48 px and the subtitle 4 or 12 px below
the name. `PageHeader` now takes the page's name, one line of purpose
and an optional action, and every page uses it: the name in the title
style, the purpose line under it, the action at the right (under the
title on a phone), and the first block of the page at
`PageHeader.gapBelow` (24 px) on every page. Dashboard and Inventory
Management gained a name and a purpose line like the rest; Analytics
gained its purpose line; the two subtitles that ended without a full
stop end with one.

**One rhythm.** Every page's scroll padding is the gutter on all four
sides (32 px, 16 on a phone); the dashboard's 25/24/48/48 and the
inventory and notifications pages' 1.5× vertical padding are gone.
Stat-card rows gap at 24 px on every page (the dashboard's was 18, the
work orders' 16); a row of stat cards is followed by 32 px; the table
and the map on Damage Reports are 32 apart (were 48); the dashboard's
chart card sits 32 under the row above it (was 16, a grid gap). Inside
a block, nothing moved.

**One button.** The pages' primary actions were four hand-made
buttons: Create Report (padding 24/12, 16 px label), Add Personnel (the
same in another style constant), Print all labels (outlined, 20/14),
Mark All as Read (outlined, 24/13, its own text style).
`PageActionButton` draws all four: navy, square corners, the design's
16 px label, filled or outlined, with or without an icon. Buttons inside
pages that are a design's own (Figure 15's inventory buttons, the
sign-in page, the save bar) are untouched: the pass is about the page's
head, not about every button in the system.

Not changed, on purpose: the top bar still names the page as well, as
the Figma frames do (every page frame carries both); the phone apps
share none of this and are not touched.

Tests: `test/widget/admin_shell_test.dart` (the page name now appears
three times on the dashboard: sidebar, bar, page),
`admin_notifications_test.dart` (the subtitle's wording), and every
page at every width in `responsive_console_test.dart`; the thirteen
pages rendered with the real fonts at 1440 px and two at 390 px.

## 37. The session limit is 15 minutes (2026-11-15)

Chris's brief of 2026-11-15 shortens the inactivity limit of §31 from
30 minutes to 15, with the same behaviour otherwise: the warning and its
two-minute countdown now show at 13 minutes, any interaction during the
warning resets the clock, and at 15 minutes the session ends and the
person lands on the sign-in page with the reason. Nothing counts as
activity that is not the person doing something; an app left open does
not keep itself signed in (§31's listener and the database's record of
activity are what they were).

The number lives in two places and the change touches exactly those:
`app.inactivity_limit()` and the words of `app.require_session()`'s
refusal, replaced by `20261115093218_session_inactivity_15_minutes.sql`;
and `SessionPolicy.inactivityLimit`, whose unit test reads the migration
to keep the two equal. The token exchange carries no limit, so it is not
redeployed for this; `supabase db push` is what puts the 15 minutes on
the server, and until it runs the server still allows 30 while the app
signs out at 15, which is safe in that direction. The pgTAP test's
boundaries moved with the limit (14 minutes alive, 15 minutes and a
second not).

Tests: `supabase/tests/session_inactivity.test.sql`,
`test/unit/core/inactivity_monitor_test.dart`,
`test/unit/core/session_backend_test.dart`,
`test/widget/session_expiry_test.dart`, all now written against the
policy's constants rather than the number.

## 38. The sign-in page's photograph and card (2026-11-15)

Chris's brief of 2026-11-15, part 5: the console's sign-in page looked
plain, the white box flat, the photograph "too zoomed in".

**The photograph.** It is square, 474 × 474: the graduates' monument,
sky above, plants below. Drawn with `BoxFit.cover` on a wide page it
showed its top third at three times its size, which is the zoom Chris
saw, and the softness with it. Now the whole photograph is drawn, as
taken, as large as the page allows, its edges fading into the same
picture stretched to fill and blurred behind it, under the same indigo
wash: the page is still full-bleed, with no seam. Nothing is cropped, the monument is whole, and the upscaling is
under two to one on a laptop. The brief asked for the image's aspect
ratio to be kept and cropping avoided; this is the only way to do both
with a square photograph on a wide page. A larger photograph would
still look better than this one can.

**The card.** It was drawn at 80% opacity as a whole, type included.
Now only its fill is translucent (94%), with a hairline of white, a
soft long shadow and a short one, and a 4 px gold rule along its top
that draws in from the left as the card settles. The card fades in and
rises 16 px after the page; the photograph fades in first. The fields
tint faintly under the pointer and their border still animates to the
focus colour; the button lifts a little under the pointer and swaps
its label for the spinner with a short cross-fade.

**Motion that respects the setting.** Every one of these is a
`TweenAnimationBuilder` or an implicit animation: declarative, so
nothing is left pending in tests, and all of them read
`MediaQuery.disableAnimationsOf`, which on the web follows the
browser's reduced-motion preference. With it on, the page appears as it
ends up, and the photograph stands still.

Tests: `test/widget/admin_login_screen_test.dart` (unchanged: the
form, validation, errors and the reset dialog still pass through the
animated card), `app_viewport_test.dart`, `session_expiry_test.dart`;
rendered with the real fonts at 1440, 1024 and 390 px.

**2026-12-01: the groupmate's photograph, Figure 13 kept.** The adviser
found the page unattractive on wide monitors. A split-screen redesign
was tried and reverted; the page stays as manuscript Figure 13 (§3.5
System Design) draws it: white logo bar, campus photo under the indigo
wash, the university's name on the left, the "Welcome back!" card on
the right. Three changes:

- The photo is the groupmate's 16:9 picture of the graduates' monument
  (`assets/images/login_monument.jpg`), filling the page with
  `BoxFit.cover`, a little above centre. The square
  `campus_background.png`, and the blurred, faded-edge treatment it
  needed, are gone. The wash is 65% indigo.
- On wide windows the heading and card stay together, at most 1240
  across at their drawn size, centred, with the photo filling the rest.
  From a 1440 monitor up they are drawn larger, reaching 1.25× on a
  2560 one, without reflowing (`_scaleFor`).
- The pair sits in the middle of the window's height, as in the figure,
  rather than at its top. On a tablet or phone the heading stacks over
  the card, no wider than the card's designed 561.

Tests: the "Figure 13 on every screen" group in
`admin_login_screen_test.dart`. It checks the photo and its fit, then
runs with the real fonts at the window a 1366, 1440, 1920 and 2560
monitor gives the page, a tablet and a phone. At each size: nothing
overflows, the card is no wider than 561 × the scale, and LOGIN needs no
scrolling on a desktop or tablet. On wide windows the heading is left
of the card, the pair is centred across, and the card is centred down
the page.

## 39. Starting, loading and touching, on the phone (2026-11-15)

Parts 2, 3 and 4 of the same brief: the phone apps' launch, their
loading states, their transitions and their buttons' response, without
redesigning them.

**The logo at launch** (`lib/core/widgets/launch_splash.dart`). From
the first frame until the session is known, Firebase is restoring the
sign-in and the router holds still; that gap was a blank page on both
the phone and the web. The GSUhub logo now fades in and settles over
it, stays at least as long as its own entrance (900 ms), and fades out
(350 ms) the moment the session is known, into the page the person was
headed for. It is a real loading state, not a timer: with the session
already known it is gone after one entrance; while Firebase is slow it
stays, and nothing behind it takes a tap. Tickers, not timers, so it
settles in tests. Under reduced motion the logo appears and goes
without scaling. The page under it keeps its place in the tree
when the logo leaves: a first version returned the page on its own once
the logo had gone, which moved it, and Flutter rebuilt every page and
listener under it (`report_detail_test` counted three listeners where
two belong; `launch_splash_test` now checks the page is built once).

**Skeletons in place of spinners** (`skeleton.dart`, and the
`loading:` slot of `AsyncValueView`). A list that loaded behind a
spinner was a blank area that jumped to its full height when the data
landed. Now the eleven phone screens that load lists or records show
the shape of what is coming, in grey, with a soft sheen moving across
it: three cards where cards will be, four lines where a paragraph will
be, the tiles and cards of the technician's home. Nothing is shown
that is not loading; a screen whose data is already in hand draws it
at once, as before. Drawn with the framework alone, one ticker per
skeleton, still under reduced motion, and one thing to a screen reader
("Loading"). The console keeps its spinners: its tables are read on a
wired connection and its loading states were never the complaint.

**Transitions.** Each platform keeps its own page transition. On
Android that already is Material 3's fade-forwards, with the predictive
back gesture on top, so it is not overridden: naming fade-forwards
directly would only lose the gesture's preview. What changed is reduced
motion. The framework's transitions ignore that setting, so
`ReducedMotionTransitions` (`lib/core/widgets/`) wraps each
platform's default: the same transition and durations as before, and
under reduced motion the new page is simply there.

**One gutter on the phone.** Every phone page now keeps 16 px from the
screen's edges. The faculty home kept the frame's own offsets (9 and 11
at the edges, then 3, 13 and 2 more per block), so its cards' edges sat
a few pixels apart, and My Reports alone used 24. The home also has one
vertical rhythm now: 16 between blocks, 8 within.

**Starting on Android.** With the phone in dark mode, the native launch
window and the window behind Flutter while it starts were black
(`?android:colorBackground` under the night theme), and then the white
logo screen appeared. Both are white now
(`android/app/src/main/res/drawable-v21/launch_background.xml`,
`values-night/styles.xml`); the app has no dark theme. On Android 12
and later the system's own splash, the launcher icon, comes first and
is Android's to draw.

**Touch.** `PressScale` shrinks a control to 97% while a finger is on
it, before the ripple has spread, and lets go on release or cancel. It
is a listener, not a gesture, so the button underneath still gets its
tap. On the sign-in and sign-up buttons, the home tiles, the gold +
and Submit Report. Nothing moves under reduced motion.

**Submitting a report** already showed its progress (the upload count
and "Submitting…" across the button); it is unchanged.

Not done, on purpose: no new package, no Lottie, no shimmer library;
no spinner shown where data is already there; the phone's spacing and
type are as the design has them, and only the pieces above changed.

Tests: `test/widget/launch_splash_test.dart`, `skeleton_test.dart`,
`press_scale_test.dart`, `reduced_motion_transitions_test.dart`, and
every phone test that boots the app, which
now waits through the logo.

## 40. The app icon is the GSUhub gear (2026-11-16)

The installed app still carried Flutter's default icon, and so did the
web console's install icons (the tab icon was already the gear). Both
now show the gear mark from the GSUhub logo, on white.

**Why the gear and not the whole logo.** The logo is a wordmark: the
gear "d", then "GSUhub". At launcher size, about 48 dp, the word would
be a few pixels tall and unreadable, and Android prints the app's name,
GSUhub, under the icon anyway. The gear is the part that survives being
small, and it is what the tab icon already shows.

**Android.** An adaptive icon for Android 8 and later
(`mipmap-anydpi-v26/ic_launcher.xml`): a white back layer
(`values/ic_launcher_background.xml`) and the gear on a transparent
front layer (`mipmap-*/ic_launcher_foreground.png`), which the phone
masks to its own shape, circle, squircle or rounded square. The gear is
drawn about 50 dp across on the 108 dp layer, inside the 66 dp that is
sure to show, with room around it as launcher logos have. Older phones
get the classic `ic_launcher.png`: the gear on a white tile with rounded
corners.

**Web.** `web/icons/`: `Icon-192` and `Icon-512` (the gear on a white
tile), the two maskable ones (white to the edges, the gear inside the
middle 80 % the browser keeps) and `apple-touch-icon` (white to the
edges, since iOS rounds the corners itself and fills transparency with
black). The manifest already had GSUhub's name, colours and description.

**How they are made.** `scripts/generate_app_icons.ps1` finds the gear
in `assets/images/gsuhub_logo.png` (its first run of drawn columns) and
draws every size from it, with Windows' own imaging, so nothing is added
to the project. The gear in that file is only 141 px wide, so the
largest sizes are drawn up from it and are a little soft. Exporting the
logo larger from the Figma file (1024 px, say) and running the script
with `-Logo` on that file would make them sharp.

Not done: a monochrome layer for Android 13's themed icons. Phones that
theme their icons show GSUhub's in its own colours.

## 41. A tool changes hands only when the technician scans it (2026-11-16)

Until now the console's **Check Out** lent a tool on the spot and
**Check In** closed the loan, whether or not the tool had moved. The
brief of 2026-11-16 asks the opposite: the administrator starts the
transaction, and nothing changes until the technician scans the tool's
QR code in GSUhub and confirms.

**Requests are their own table.** `tool_requests` holds both kinds, a
checkout (`checkOut`) and a return (`checkIn`): the tool, its code and
QR code as they were (kept after the tool is deleted), the technician,
the administrator who asked, when, the collect time, the expected
return, the purpose and message, and how it ended (`pending`,
`confirmed`, `cancelled`, `expired`) with the times. `tool_loans` keeps
its meaning, a tool in someone's hands; a confirmed checkout opens a
loan and a confirmed return closes one. Putting pending checkouts into
`tool_loans` would have made every loan query ask "but was it really
lent?". At most one request waits per tool (a unique partial index).

**The statuses people read** are the brief's table, worked out from the
request and the clock (`ToolRequest.statusAt`): Check-Out is Pending
Confirmation, Borrowed or Cancelled (or Expired, when nobody collected
it); Check-In is Awaiting Return, Overdue once the return time passes,
or Returned. Overdue and Expired show the moment the time passes; the
database's sweep (below) only adds the notices and the record.

**The tool is reserved while a checkout waits.** `ToolStatus.reserved`
(the RESERVED badge) means "asked for, not yet collected": no one else
can borrow it, it cannot go to repair or be deleted, and cancelling or
lapsing puts it back to available. A tool asked back stays Borrowed:
it is still in the technician's hands.

**Who may do what, in the database** (`20261116015224_tool_requests.sql`):

| Function | Who | Refuses |
|---|---|---|
| `request_tool_checkout` | administrator | an inactive or non-technician account, no purpose, a return before the collect time, a tool not available (reserved, out, in repair, retired, deleted) |
| `confirm_tool_checkout` | the technician it names (`PT403` for anyone else) | a second confirmation, a cancelled or lapsed request, a code that is not this tool's |
| `request_tool_return` | administrator | a returned loan, a time already past, a second request for the same loan |
| `confirm_tool_return` | the technician holding it | anyone else, a code that is not this tool's |
| `cancel_tool_request` | administrator | a request already closed |
| `borrow_tool_by_scan` | a technician, for themselves | a tool reserved (for them: "confirm that request instead"), a code that is not this tool's |

The scanned code is compared with the tool's own QR code
(`app.require_scanned_tool`), trimmed and ignoring case, and the refusal
says which tool was scanned instead. Every step writes an audit entry
("Received Hammer Drill (TL-0006), confirmed by scanning it").

**Scanning is required everywhere, not only for the console's
requests.** A technician who borrows on their own also scans the tool
(`borrow_tool_by_scan`), and returns by scanning it (`confirm_tool_return`,
which also closes a waiting return request). The phone's "pick a tool
from the list" is gone: it would have been the one way to borrow a tool
without having it. The old `borrow_tool` and `return_tool` stay in the
database but refuse, with a message to reload the console or update
GSUhub, so a phone still on 1.2.0 cannot lend a tool unscanned.

**Notifications**, eight new types:

| To | When | `type` |
|---|---|---|
| The technician | a checkout is asked of them | `toolCheckoutRequested` |
| | a return is asked | `toolReturnRequested` |
| | within the hour before the return is due | `toolReturnDue` |
| | a request cancelled, or a checkout lapsed | `toolRequestCancelled` |
| | the return time passed | `toolOverdue` |
| Every administrator | a checkout confirmed | `toolCheckoutConfirmed` |
| | a return confirmed (saying so when late) | `toolReturned` |
| | a checkout still uncollected an hour after its collect time | `toolCheckoutPending` |
| | the return time passed | `toolOverdue` |
| | a request cancelled, or a checkout lapsed | `toolRequestCancelled` |

On the console they open the Tools tab; on the phone, Materials & Tools.

**The sweep.** `app.sweep_tool_requests()` runs every five minutes from
pg_cron (installed by the migration where the server has it; the PGlite
tests call it directly). It lapses checkouts not collected by
`expires_at` (24 hours after the collect time, or the expected return
if sooner, but never less than an hour from when it was asked), and
sends the reminders above, each once. It writes its audit entries as
"GSUhub", since no one is signed in. Only the database can run it.

**On screen.** Console, Tools tab: the Check Out form (tool, technician,
collect on, expected back by, purpose, instructions, work order) and the
Check In form (the tool and who has it, return by, message); a "Waiting
for a Technician" panel above the table listing what is pending, with
Cancel; the tab's count; the row's RESERVED badge with "to collect"
under the name, or Awaiting Return / Overdue in place of Check In; a
REQUESTS section in the tool's details. Phone, Materials & Tools: a
"From GSU" section with each request and **Scan to confirm** / **Scan
to return**; scanning the tool from the gold button opens the same
confirmation. Confirming always shows the tool and the request first.

**Not done, and why.** If a technician's account is deactivated while
they hold a tool, no one can close that loan: the brief says only the
technician confirms a return, and there is no administrator override.
That needs a decision (for instance, an administrator's "recovered
without a scan", written to the audit log). Overdue is for a return
request's deadline; a loan's expected return from the checkout shows
as "due today" on the stock card but sends no notice until GSU asks
for the tool back.

Tests: `supabase/tests/tool_requests.test.sql` (43, the brief's eight
scenarios among them), `tool_functions.test.sql`;
`unit/models/tool_request_test.dart`,
`unit/repositories/inventory_management_test.dart` (requests),
`unit/repositories/personnel_work_test.dart`,
`widget/inventory_screen_test.dart` (check out and check in),
`widget/personnel_app_test.dart` (tool requests from GSU).

## 42. Saved changes show without a reload, and a review keeps what the requestor chose (2026-11-16)

The brief of 2026-11-16 reported two things about Damage Reports: the
console "sometimes behaves as if it has lost its internet connection",
with changes that only appear after a hard refresh; and the
classification and priority a requestor chooses must stay theirs when an
administrator reviews the report.

### What was actually wrong

Nothing failed to save. The live project's API log for 2026-11-16,
08:13 to 08:21 UTC, shows one administrator saving a classification six
times, moving a report's status six times and archiving five times.
Every call was answered `204`. None of it appeared on the page, and at
08:21:14 the page was reloaded.

The cause was in how every screen learned of a change. Each list and
each open record was a `SupabaseClient.stream()`: a first read, then
rows patched from Realtime events. Nothing read again after a save; the
page waited for the event. That stream ends for good in three ordinary
situations, and nothing reopened it:

| When | What the old stream did |
|---|---|
| **Signing out**, including the automatic one after 15 idle minutes (§37) | The app closes every Realtime channel at sign-out. Each stream closed with its channel. The providers holding them are kept for the life of the page, so after signing back in **in the same tab** every list already loaded still showed its old rows, and listened to nothing. This is what the log shows: the console, loaded at 07:37 and then left, signed in again at 08:13, and that sign-in read no report list at all |
| The server ending a channel (a token it found expired) | The same: closed, never reopened |
| **One failed read** when the channel rejoined | The stream closed itself ("no need to keep the realtime connection open") |

Two more faults came with it. A dropped socket was reported to the page
as `Cannot reach the server. Check your internet connection`, which is
the "lost its connection" the brief describes, on a working connection.
And a page patched from events depends on what each event carries and
on the order they arrive in; a read does not.

The 15-minute session limit shipped on 2026-11-15, which is why this
went from rare to daily.

### What changed

**Every live view is a query that is read again** when it may have
changed, never a list patched from events (`lib/core/data/live_sync.dart`,
`LiveSync`). It is read again:

- when a change is announced on the app's **one** Realtime channel (all
  of `public`, row level security deciding what reaches whom; it was one
  channel per list and per open record);
- **after every change the app itself makes**: a repository's function
  call returns only once the views on screen have been read again
  (`SupabaseRepository._settled`), so "saved" is said over a page that
  already shows it, with Realtime in any state at all;
- when the channel comes back, a few seconds after it joins (the server
  answers a join before its change stream is running, found against the
  local stack), on sign-in, when the connection returns, and when the
  tab or the app comes back to the front;
- on a timer, every 20 seconds, but only while the channel is down.

A channel that fails or is closed is replaced, at a growing interval,
for as long as someone is signed in; it is kept for ten seconds after
the last view goes, so a page replacing its views does not leave and
join again. A read that fails for a passing
reason keeps the rows on screen and is tried again; the offline banner,
which probes the API itself, is what says the connection is gone. Pages
out of sight read nothing until they are looked at again.

**Everything read for one sign-in is dropped at the next.** Every
repository provider watches `sessionScopeProvider` (the signed-in
account's id), so a sign-out or sign-in rebuilds every provider that
reads through one. This is also what keeps one account's lists out of
the next account's session on a shared computer.

**The report page answers every action** (`report_detail_screen.dart`,
`report_assessment_panel.dart`): the pressed button shows a spinner and
none can be pressed again until the database answers; "Review started",
"Report approved", "Report rejected" or "Classification and priority
saved" appears only then; a failure says why, leaves the page as the
database has it, and offers **Try again**. Nothing is shown as changed
before the database confirms it.

### The requestor's choices and the official values

The columns were already apart, and the brief's four names map onto
them:

| The brief | Column | Written by |
|---|---|---|
| Initial Classification | `requestor_category` | the requestor, at filing; never again |
| Initial Priority | `requestor_priority` | the requestor, at filing; never again |
| Official Classification | `category`, once an administrator has decided (`DamageReport.officialCategory`) | the review |
| Official Priority | `official_priority` | the review |
| System recommendation | `recommended_priority`, `priority_score` (§18's formula, unchanged) | the review, from the four ratings |

Before the review, `category` may hold the keyword classifier's match;
it is shown as "the keywords suggest", never as official.

What the migration `20261116115436_report_review_trail.sql` adds:

- **A trigger keeps the requestor's two values as filed.** No function
  changed them before; now none can, whoever writes one later.
- **`record_assessment` takes a reason** (optional, at most 500
  characters) and records the whole decision in its audit entry: what
  the requestor chose, the classification and official priority from
  and to, whether it was the first review, the reason, with the
  administrator's name and the time the trail always had.
- **A review is not saved over a newer one.** The console sends the
  report's `updated_at` as its page last read it; if the report has
  changed since, the save is refused with "Ana Reyes changed this report
  after you opened it here. The latest details are shown now: check
  them, then save again", and the page shows those details.
- **The same review sent twice is one decision**: nothing is written,
  and it succeeds. The six identical saves in the log would now be one
  audit entry.

On screen, the console's report page has one card with three groups:
**Requestor's submission** (initial classification and priority, marked
"Requestor-selected"), **Administrator's review** (official values,
"Administrator-confirmed", how they differ from the requestor's, or
"Awaiting administrative review"), and **System recommendation**
(the level and score). The history lists each review with what it
changed. The faculty and staff app's report page gains a "GSU's review"
card under "What you reported", from the same rule
(`DamageReport.officialCategory`), so the phone and the console agree.

### Deploying it

The database first, then the apps. The new console and phone app send
`reason` and `expected_updated_at`, which only the new function
accepts; the old console and the 1.2.0 app keep working against the new
function, which treats both as optional.

    npx supabase db push --remote --dry-run
    npx supabase db push --remote

### Not done

- A status move still relies on the lifecycle for conflicts (a move the
  report's current status does not allow is refused, by name), not on
  the version check.
- Reviews by two administrators with unsaved ratings: when the other's
  review arrives, the form is replaced by the saved values. Nothing is
  overwritten in the database, but the unsaved ratings are gone without
  a notice.
- The administrator's "recent activity" and the audit log page are still
  read once and on request, not live.
- One mistake of this change was caught by an existing test and is worth
  knowing about: the migrations' closing line, a grant on every function
  in `app`, would have handed the scheduler's `app.sweep_tool_requests`
  (§41) back to signed-in users. This migration grants its own two
  functions only; `tool_requests.test.sql` and
  `report_review_trail.test.sql` both check the sweep stays closed.
- `test/e2e/supabase_flows_test.dart` had stopped passing when the
  session limit shipped (§31): its tokens carried no `auth_time`, so
  seeded accounts counted as idle. It carries one now.

Tests: `unit/core/live_sync_test.dart` (24), `unit/core/live_wiring_test.dart`
(the sign-out and sign-in of the log, through the app's own providers),
`unit/repositories/live_views_test.dart` (6),
`unit/repositories/classification_review_test.dart`,
`unit/models/model_validation_test.dart`,
`widget/admin_report_detail_test.dart`, `widget/report_detail_test.dart`,
`supabase/tests/report_review_trail.test.sql` (29), and against the
local stack `e2e/live_views_e2e_test.dart` (3).

## 43. Deactivating an account, or changing its role, signs it out everywhere; departments come from a list (2026-11-17)

The brief of 2026-11-17 asked for four things: a deactivated account
signed out at once, on every device, with a notice; the same when an
administrator changes an account's role; Create Account checked field by
field, with a password checklist and an eye on the password; and a
Department or Faculty chosen from a list. All of it is enforced by the
database, as §31's session limit is.

### Ending sessions

What was already true: a deactivated account could not sign in again
(the profile check at sign-in), and the database treated it as nobody
(`app.active_role()` requires an active account). What was not: a
person already signed in stayed on their pages, with reads quietly
coming back empty, and a role change left the old sign-in going.

The migration `20261117102846_account_sessions_and_departments.sql`:

- adds `users.sessions_revoked_at` and `users.sessions_revoked_reason`.
  Deactivating (`set_account_status`) and changing the role
  (`update_account`) set them to now, and "deactivated" or
  "roleChanged". A sign-in from before then is over; the token's
  `auth_time` (when the password was typed, §31) says which side a
  sign-in is on. That is what makes it every device at once: each
  device's token carries its own sign-in time, and every one from before
  the change is refused, while a sign-in afterwards works;
- adds `app.session_end_reason()`: deactivated (the account is inactive,
  or was deactivated after this sign-in), roleChanged, idle, or none.
  `app.active_role()`, which every policy and function goes through,
  now requires none, so the old role's permissions end the moment the
  role changes, not at the next sign-in;
- `app.require_session()` refuses with `PT401`, the reason in the
  error's hint and the brief's words in its message; and `app.refuse`
  turns any "you may not" (`PT403`) to a caller whose session has ended
  into that `PT401`, so every function says why, whichever check refused
  first;
- `public.session_state()` says where the caller's session stands,
  without counting as activity.

Kept as before: every account, report and record (nothing is deleted),
a reactivated account's old sessions stay ended, and a role change that
leaves the role as it was ends nothing.

The apps (one code base for the console and both phone apps):

- `SessionWatch` watches the signed-in person's own `users` row, live
  (§42's `LiveSync`; the owner can always read their own row), and asks
  `session_state` whenever it changes. "deactivated" or "roleChanged"
  ends the session as the idle limit does, through `InactivityMonitor`,
  now with a `SessionEndReason`;
- a `PT401` on any call does the same, with the reason from the hint
  (`SupabaseErrorMapper`);
- the sign-in page shows the reason's message (`SessionPolicy.messageFor`):
  the brief's two messages, word for word, or the idle one. After a
  deactivation or a role change the console goes to the plain sign-in
  page, not back to the page it was on: that page may be none of theirs
  now;
- the console says what saving does: the Deactivate confirmation, and
  the account dialog when the role is changed ("Saving signs … out on
  every device").

Faculty and staff are one role in GSUhub (`requestor`); the three roles
are requestor, maintenance personnel and administrator.

### Create Account, checked

There is no username: GSUhub signs in with an email address, so the
checks are the email, the department, the mobile number where there is
one, and the password (`lib/core/utils/account_validation.dart`).

| Field | App | Database |
|---|---|---|
| Email | `^[^@\s]+@[^@\s]+\.[^@\s]+$`, at most 254 | `app.check_email`, the same pattern, stored lower-cased |
| Mobile number | `^(09\|\+639)\d{9}$` once spaces and dashes are dropped; optional | `app.check_contact_number`, the same; an account's number from before is kept until it is changed |
| Department | one from the list, required while the list has any | `app.department_named`: an active department, stored as the list spells it; an account's department from before the list is kept until it is changed |
| Password | `PasswordPolicy`: 8 characters, an uppercase and a lowercase letter, a number, a special character (8 to 12 and no spaces since §44) | never reaches the database; Firebase's password policy, set to the same rules (docs/manual_deploy.md) |

Passwords typed to sign in are not held to the new rules: accounts made
before them keep their passwords.

On the phone, Create Account lists the requirements under the password
once the first character is typed, each ticked off as it is met, and
both password fields, and the phone sign-in's, have the eye the
console's sign-in already had (same icons, same "Show password" and
"Hide password"). The list appears with the typing because at rest the
form has to fit the phone (2026-11-13, `auth_fit_test.dart`); with the
department field it no longer fitted a 640px screen, so the page's
fitting limits came down a step (spacing to 25% of the design, size to
80%; a field is still 45px tall). For the same reason sign-up asks for
no mobile number, which the brief did not ask for there; the console's
account dialog has one, checked.

### Departments

There was no list anywhere: `users.department` was free text, and the
live project held one value, "General Services Unit". So
`public.departments` (name, unique whatever the case; active or
retired), seeded by the migration from the departments accounts already
name, and kept by the administrator in **Settings → Departments**: add,
rename (on the accounts that name it too), retire, restore, each saved
and audited as it is made. Anyone may read the active ones, signed in or
not, because Create Account lists them before there is an account; the
retired ones only administrators see. Accounts keep the department as a
name, as before, so nothing that shows one changed (User Accounts, both
profile pages, the faculty home's greeting).

### Deploying it

The database first, then the web console and the APK:

    npx supabase db push --remote --dry-run
    npx supabase db push --remote

Then, in the Firebase console, **Authentication → Settings → Password
policy**: require uppercase, lowercase, numeric and non-alphanumeric
characters, minimum length 8, and enforce it. The app checks the same
rules before it sends a password; this is the server's side of it.

Then add DOrSU's departments and faculties in Settings → Departments.
Until there are any besides "General Services Unit", that is the only
choice Create Account offers.

### Not done

- Deleting an account (2026-11-08) does not sign out its sessions with a
  notice: the account is simply gone, and its reads come back empty. It
  can only be deleted when no record names it.
- Firebase's own sign-in is not revoked (that needs its Admin SDK on a
  server). It does not need to be: the database refuses every request
  the old sign-in makes, and the app signs out on the first.

### Two fixes after the first APK (2026-11-17)

- **"The list could not be loaded"** on Create Account. The APK was
  installed before the database was pushed: the live project's API log
  shows the app's request for `/rest/v1/departments` answered 404, and
  the live database had neither the table nor this migration. Nothing in
  the app was wrong with the request; the fix is `db push --remote`. The
  form now says what each state is: a spinner while it loads; "No
  departments listed yet", and that none is needed, for an empty list
  (it used to hide the field); and for a failure, why (no connection, or
  "not available right now", never the database's own wording) with a
  **Retry**.
- **The masked password sat above the middle of its box.** The eye was a
  suffix inside a collapsed text field, which makes the field as tall as
  the icon's tap area and pins the text to its top: 24% of the box's
  height off centre, on every phone. The eye now sits beside the text in
  a row, so the text is laid out as every other field's is
  (`auth_field_alignment_test.dart` measures it on five phone sizes,
  masked and shown, and the cursor).

Tests: `supabase/tests/account_sessions.test.sql` (45);
`unit/core/account_validation_test.dart`,
`unit/core/inactivity_monitor_test.dart`,
`unit/core/supabase_error_mapper_test.dart`,
`unit/presentation/sign_up_controller_test.dart`,
`unit/repositories/supabase_contract_test.dart`;
`widget/account_session_end_test.dart`, `widget/requestor_auth_test.dart`,
`widget/user_accounts_screen_test.dart`,
`widget/departments_settings_test.dart`, `widget/auth_fit_test.dart`,
`widget/auth_field_alignment_test.dart`.

## 44. A new password is 8 to 12 characters, checked by one regular expression; Create Account asks for the terms (2026-11-25)

The brief asked for the password rules as a regular expression, a
maximum of 12 characters, no spaces, a character counter, a live
"passwords match", and an account created only once the Terms of
Service and Privacy Policy are accepted.

**The rules are one expression.** `PasswordPolicy.pattern` in
`lib/core/utils/account_validation.dart`:

    ^(?=.*[A-Z])(?=.*[a-z])(?=.*[0-9])(?=.*[special])\S{8,12}$

The brief's example ended `[A-Za-z\d\W]{8,12}`; `\W` takes a space, which
the brief also refused, so the body is `\S{8,12}`. The five lines under
the field ("8–12 characters", "One uppercase letter", "One lowercase
letter", "One number", "One special character (e.g., @ # $ ! % &)") are
the expression taken apart, and a unit test runs 20,000 passwords
through both to hold them to the same answer.

**The special character is one Firebase counts.** Firebase's password
policy accepts only `^ $ * . [ ] { } ( ) ? " ! @ # % & / \ , > < ' : ; | _ ~`
as non-alphanumeric. The old rule took any symbol, so `-` or `+` would
have passed on the phone and then been refused by Firebase. Other
symbols may still be in a password; they just do not meet the rule. The
backtick is left out because Google's two pages disagree on it.

**On the form.** Spaces are not let into either password field, typed
or pasted, nor a 13th character; "5/12" sits at the end of the
PASSWORD label's line, where it adds no height. The requirements show
as soon as the field is entered, every circle empty, and tick off as it
is typed. Confirm Password says "Passwords match" or "The passwords do
not match." as either field changes; once the form is sent, the form's
own error takes that line's place, so it is not said twice. The eye on
each field already toggled it without clearing it (§43).

**The terms.** GSUhub had no terms or privacy notice. Chris chose a
checkbox and a notice drafted from what the system actually collects
(name, email, department, contact number, report text, photos, GPS
location, report history, ratings, last activity, notification token),
who sees it (GSU administrators, assigned personnel), and the rights
under the Data Privacy Act of 2012 (RA 10173). It is a **draft** for him
and the adviser, in `lib/features/auth/presentation/widgets/terms_notice.dart`.
The box sits above REGISTER; "Terms and Privacy Notice" opens it, and
its I Agree ticks the box. Unticked, the form says so and sends nothing.
Acceptance is not recorded in the database: the brief did not ask, and
it would need a migration.

**REGISTER stays tappable.** It does not grey out until the form is
valid: tapping it with something wrong marks each problem, which says
more than a dead button. Nothing reaches Firebase or the database
until `SignUpController.validate` is empty.

**The server's side.** A password goes to Firebase Authentication only;
Firebase stores a hash, and no GSUhub code logs it. Firebase's password
policy is the check that cannot be bypassed: Chris sets the maximum to
12 there (docs/manual_deploy.md, step 1.3), with force upgrade on
sign-in left off so existing accounts keep signing in. Firebase's
policy cannot refuse a space; only the apps do. A refusal from Firebase
(`weak-password`, `password-does-not-meet-requirements`) now states the
rules instead of "at least 6 characters".

**The console's starter password.** Create Account on the console gives
the new Firebase account a random password nobody sees, then emails a
link to set one. It was 32 characters, which a 12-character maximum
would refuse; it is now 12, with one of each kind the policy asks for
(`starter_password_test.dart` checks 5,000).

**Still fitting the phone.** The terms line made sign-up 22px too tall
for a 320×568 phone. The line is one short line at the form's helper
size, the 40px above REGISTER is shared around it, and the layout's
spacing may now tighten to 20% of the design's (was 25%) rather than the
type shrinking. The fitter also stopped up to a pixel short on sign-up,
since it settled on a share of the spacing; it now settles at a tenth of
a pixel.

Tests: `unit/core/account_validation_test.dart` (the brief's cases, the
special characters, the list and the expression agreeing),
`unit/core/starter_password_test.dart`,
`unit/presentation/sign_up_controller_test.dart`;
`widget/requestor_auth_test.dart` (requirements on entering the field,
the counter, no spaces, no 13th character, the eye without clearing,
the live match, a mismatch and unaccepted terms creating nothing, the
notice's I Agree), `widget/auth_fit_test.dart`.

## 45. A navigation button pressed again reads its page again (2026-11-25)

The brief: pressing the module already open, on the console's sidebar or
the phone apps' bottom bar, should return to the module's own page and
show the latest data, without a browser reload, and without losing
unsaved work.

**What a press does now** (`lib/shells/page_refresh.dart`,
`navigateFromNav`):

| Where the person is | The press |
|---|---|
| Another module | Goes there, as before. Its page reads its data as it opens. |
| Inside the module (a report's details, a work order, a rating) | Back to the module's own page, then its data read again. |
| The module's own page | Its data read again, in place: nothing is navigated, so filters, a search, the open tab (Inventory's is in the address) and any form keep what they hold. |

Before, the console's active item ignored presses altogether, even on a
report's details; the phone tabs already went back to the tab's page
but did nothing on it.

**What "read again" is.** Every list and figure in the app is already a
live query (§42), so the refresh is one call: `LiveSync.refreshWatched`
reads every query on screen again and waits for all of them. Unlike the
reads after a save, it waits for the answers rather than five seconds,
up to 30, and says whether every read succeeded, because the person is
watching for the outcome. Queries out of sight are only marked and read
when they come back. The few views read once rather than kept live (the
dashboard's recent activity, a report's review history, the signed-in
profile) are read again too. Nothing is cleared first: what is on screen
stays until the new rows replace it, so a failed refresh never empties
a page. These are database reads through the existing repositories, so
permissions are the database's as always.

**What the person sees.** A thin indigo bar along the top of the page
while it reads, at least 0.4 seconds so a quick refresh is still seen.
It lies over the page's top edge and takes no room, so nothing moves.
Indigo, not gold: the console's gold rule sits right above it. If a read
fails: "Could not refresh this page. It shows the last information
received, and updates on its own once the connection is back."

**Repeated presses** join the refresh that is running (one set of reads,
however many presses), and a press after it ends starts a new one.

**Unsaved work.** Forms that can hold unsaved work join a register
(`lib/core/navigation/unsaved_work.dart`, `GuardsUnsavedWork`) and are
asked at the moment of the press. Leaving a page with any asks "Leave
without saving?", with **Stay on this page** (nothing is touched) and
**Leave and discard**. A refresh in place discards nothing, so it does
not ask. The forms: Settings (any tab with edits), a report's
assessment (ratings, category, level or reason), a work order's note
and its Add Task form, the materials set aside on a work order (console);
a rating, the completion notes and photos, a material request (phone).
Forms in dialogs and sheets need nothing: the dialog's barrier keeps the
navigation out of reach. The phone's Report Damage form is not under the
bottom bar, but its Back arrow and the phone's Back button now ask the
same question once anything is typed, chosen or photographed, so a
report begun is never lost by a slip.

**Not covered:** the browser's own Back button and address bar on the
console, which leave without asking, as before.

**A test pitfall found on the way:** awaiting a stream subscription's
`cancel()` under the widget test clock hangs the next `pump`, as
`live_sync_test.dart` already noted; the new tests do not await it. The
console's fake test scope now gives the real LiveSync a channel that
needs no server (`test/support/fake_live_sync.dart`) and a fake
connectivity service, as the phone harnesses do.

Tests: `widget/nav_reselect_test.dart` (every console module and phone
tab pressed again on its own page; Damage Reports from a report's
details, Work Order Management from a work order, Reports from a
report's details, Tasks; another module without a refresh; repeated
presses as one refresh; a failed refresh's message; Settings, a rating,
completion notes and the Report Damage form asking, Stay keeping the
work, Leave going, a refresh in place not asking, nothing asked with
nothing changed); `unit/core/live_sync_test.dart` (the refresh reads
every view on screen, reports a failure and keeps the rows, waits for a
slow read and gives up on one that never answers, leaves a view out of
sight for later); `unit/presentation/page_refresh_test.dart` (busy
meanwhile, one refresh for many presses, failures counted, the
dashboard's recent activity read again only when shown).

## 46. The adviser's consultation: one page from review to assignment, the map on Damage Reports, buildings, Faculty or Utility, numbered badges (2026-11-26)

Seven changes the capstone adviser asked for at the consultation. New
migration: `20261126101500_report_flow_buildings_and_roles.sql`; its
pgTAP file is `report_flow_buildings_roles.test.sql`.

**1. A report is handled from start to finish on its own page.**
The flow on `report_detail_screen.dart` is now Pending → Start review
(Under Review) → confirm the damage type and official priority →
Approve or Reject → assign or reschedule → Assigned → In Progress →
Completed. A row of four step chips at the top shows where the report is.
- *Why the adviser saw "Pending" after Start review.* The database was
  never wrong: `transition_report` set `underReview`, and the live audit
  trail shows it. Two displays hid it. The phone apps show three stages,
  and Under Review was collapsed into "Pending". On the console, the
  UNDER REVIEW chip used PENDING's red, so it read as not started. Now
  the phones say "Under Review" (`StatusChip.requestorLabelOf`), and the
  console chip has its own amber (`AppColors.statusReview*`).
- *Before the review starts*, the type-and-priority panel is replaced by
  a note telling the administrator to press Start review.
- *Approve waits* until the review has confirmed the damage type and the
  official priority. Assigning needs both (the database already refused
  without them), and assigning now comes straight after approval.
- *Once approved*, an "Assign personnel" section appears on the same page
  (`widgets/report_assignment_section.dart`). It lists only the
  personnel of the report's trade, per Table 3.3: a lights report shows
  electricians only. This replaces the earlier decision to rank the
  matching trade first without hiding the rest (`rankedForCategory`).
  Each person shows their availability (Available, Busy, On leave,
  Inactive) and the work orders they hold now, the first two by name.
- *Shared, not duplicated.* The report page and Task Assignment use the
  same pieces in `work_orders/presentation/widgets/personnel_assignment.dart`:
  the trade filter, the workload, the person row, the Assign dialog and
  the call. Task Assignment applies the same trade filter once a report
  is picked.
- *Assigning* is the same `assign_work_order` as before: it raises the
  work order, moves the report to Assigned, and notifies the technician
  ("New work order") and the requestor ("Personnel assigned").
- *Reschedule* is for when nobody, or no equipment, is free.
  `reschedule_report` requires a reason (at most 500 characters) and a
  date that is today or later. The report stays Approved and waiting.
  `damage_reports.rescheduled_to` and `reschedule_reason` hold the
  latest one. A `report_status_history` entry carries `rescheduled_to`,
  so the requestor's timeline shows "Rescheduled to …" with the reason.
  The requestor is also notified. On the phone, the report reads
  "Rescheduled", with a card giving the date and the reason. The Assign
  dialog opens on the rescheduled date as the target.
- Task Assignment and Work Orders stay, for reassigning and following
  the work later. They are no longer a required step.

**2. The map is on Damage Reports.** Map View left the sidebar. The
page's still preview, with its Open Map View button, became the whole
map (`map_view/presentation/report_map_panel.dart`, formerly
`report_map_screen.dart`). It can be zoomed, panned, and filtered to
include finished reports, and a pin opens its report. `/admin/map`
redirects to `/admin/reports`, so old links and bookmarks still land on
the map. `report_side_panels.dart` was deleted (its one widget was the
preview).

**3. Buildings.** New table `buildings`: name (one of each name among
those not deleted), an optional description and pin, and soft delete.
Anyone signed in can read it; it is on Realtime. Rooms
(`facilities`) gain `building_id` and `floor`.
- *Functions.* `create_building`, `update_building` and
  `delete_building`, for administrators, each audited. A rename carries
  over to the building's rooms. A building with rooms still in it is
  not deleted.
- *Rooms.* `create_facility` and `update_facility` take `building_id`
  and `floor`. The building's name is still accepted, so the console of
  before this change keeps working: it finds the building by name, or
  registers it.
- *No seeding.* The migration creates a building only for each
  building name a room still in use carries. The live database, whose
  only room is deleted, gets none.
- *Facilities page.* A Buildings section, then rooms, which are added
  into a chosen building, on a floor, each with an optional pin. "Pick
  on map" uses the report form's pin picker.
- *Report form and map.* The report form lists rooms with their floor,
  from this data. The map draws the buildings' pins under the reports'.
  The only fixed point left is where the pin picker opens when nothing
  has a pin yet (`campusFallbackCentre`). It is never stored.

**4. Faculty or Utility.** Create Account asks "I am a: Faculty or
Utility" in place of the department.
- *What is saved.* `register_self(…, role)` saves the role: Faculty is
  a requestor, Utility is maintenance personnel. Nobody can sign up as
  an administrator. The account waits for approval as before, so
  choosing grants nothing. After approval, the role decides which app
  opens, as it always has.
- *What the administrator sees.* The administrators' notice, the
  User Accounts row and the approval dialog all say what the person
  signed up as. A Utility account is approved with its trade, chosen in
  the dialog; `set_account_status` refuses one without, since
  assignments are routed by trade.
- *Department.* No department is asked for, and none is required by
  the database. A department given is still checked against the list
  (Settings → Departments and the account dialog keep it).
- *FACET and FTED.* They were never in the code or the seed. They are
  two rows of the live `departments` table, added from Settings →
  Departments (2026-11-18, 2026-11-20), and one faculty account names
  FACET. They are no longer offered at sign-up. They were not deleted:
  that is live data, and Chris was asked first.

**5. Numbered badges; Notifications left the sidebar.**
- *Counts* (`notifications/presentation/nav_badges.dart`). Each item of
  the console's sidebar and the phones' bottom bars counts, as a number,
  the unread notices about its section:
  - console: reports → Damage Reports; work orders → Work Order
    Management; materials, stock and tools → Inventory Management;
    sign-ups → User Accounts.
  - faculty and staff app: everything → Reports.
  - maintenance app: tasks → Tasks; tools and material answers →
    Materials; the rest of the work → Home.
- *Clearing.* Opening a section, or any page under it, reads its notices
  (`NavBadgeClearer`, through the new `mark_notifications_read`, which
  touches the caller's own notices only).
- *The full list.* (The faculty app's part was reversed the same day,
  §48: Notifications is a tab again, and the header has Help.) The bell
  in each header stays the way to the whole
  list, now with a number too. The faculty app lost its Alerts tab;
  `MobileBottomBar` now takes three tabs as well as four, with the
  button kept in the middle. Back from the notifications returns Home in
  both phone apps.
- *Inventory's count.* Inventory's badge was the low-stock count. It is
  now its unread notices, which include the low-stock ones, so opening
  it clears it. The page still shows the low-stock figure.

**6. No Delete account.** Gone from User Accounts and the Personnel
directory. `delete_account` is dropped from the database. Accounts are
deactivated, so the records they made keep their name.

**7. Damage Reports by priority.** Critical, High, Medium, Low, and the
oldest first within each (`byPriorityThenOldest`). The priority is the
one the report is listed under: the official one once confirmed, the
requestor's until then. The list is live, so a changed priority moves
the report at once.

**Tests.** Database, in `report_flow_buildings_roles.test.sql` (38):
buildings and rooms, rescheduling, Faculty or Utility and the trade on
approval, a section's notices read. Updated for the changes:
`account_functions`, `account_sessions`, `admin_notifications`,
`console_delete_archive` and `facility_functions`. The contract test
now follows the migrations in order, drops included.

App:
- New: `unit/presentation/report_flow_rules_test.dart`,
  `widget/report_flow_test.dart`, `widget/nav_badges_test.dart` and
  `widget/my_report_review_and_reschedule_test.dart`.
- Updated: the map, reports, facilities, sign-up, alerts, sidebar,
  Task Assignment, delete, nav-reselect and router tests.

## 47. Follow-up to the consultation: the reporter's type, Schedule and Reschedule, working days, live work-order filters, Faculty and Utility (2026-11-26)

The second brief of the day. New migration:
`20261126180000_scheduling_holidays_and_labels.sql`; its pgTAP file is
`scheduling_holidays.test.sql`.

**1. "Could not find the table 'public.buildings' in the schema cache."**
The live project's migration history ended at `20261117102846`:
`20261126101500` (buildings, Faculty or Utility, rescheduling, the
badges) was never pushed. The migration itself is sound. It applies on
the local stack (`npx supabase db reset --local`, Postgres 17), the
facility and buildings pgTAP files pass there, and the local API finds
`create_building`.
- *The fix is to push it* (with this one): `npx supabase db push --remote`.
  If PostgREST still answers from its old cache, run
  `notify pgrst, 'reload schema';`.
- *Until then.* A missing table, column or function (PGRST202, PGRST204,
  PGRST205, 42883, 42P01, 42703) maps to a new `DatabaseUpdateFailure`,
  which says a database update is needed. The Facilities page shows a
  notice in place of the buildings and disables Add Building.

**2. The damage type comes from the reporter.**
- *What the review starts with.* The type is filled in with what the
  reporter chose on the phone, or with the rule-based classification
  when they chose none. Once the review has been saved, it starts with
  the type that was confirmed.
- *Shown on the panel.* A "Reporter's choice" chip, and a line saying
  whether the box keeps that choice or changes it.
- *Approve.* It waits for the official priority only. The type is
  already there, and the same save confirms or changes it.
- *History.* `record_assessment`'s audit entry now says "the reporter's
  choice", "changed from the reporter's …" or "the reporter chose no
  type". The page's history spells it out the same way.

**3. Possible duplicates, compact.** The card moved to the narrow side
column, folded: "2 possible duplicates" opens to the list. With none
found, or while they are being looked for, it takes no space. Merge and
Keep separate are unchanged.

**4. Schedule first; reschedule and reassign from the work order.**
- *On the report page*, the button is now Schedule. It is the report's
  first date. The function keeps its name, `reschedule_report`, and now
  says "scheduled", and the requestor reads "Scheduled".
- *Reschedule, on the work order.* `reschedule_work_order` takes a
  working day and a required reason. The report keeps its status; a
  timeline entry carries the date and the reason. The requestor and
  everyone holding the work are notified, and it is audited on the work
  order.
- *Reassign staff, on the work order.* The dialog lists the work's trade
  only, as the report page does, with availability and current work.
  `reassign_work_order` now requires a reason, which goes on both
  histories and to the requestor and the new and former technicians. Its
  inline Reassign link is gone.
- *History card.* The work order page has a History card listing what
  was done to it.
- *Working days.* Every scheduling date picker opens through one helper,
  `pickSchedulingDay`, which calls `showWorkingDayPicker`:
  - Saturdays, Sundays and holidays cannot be picked.
  - It opens on the next working day, which also keeps Flutter from
    throwing on an unselectable initial date.
  - It covers the Schedule dialog, the Assign dialog's target date,
    Reschedule, and a task's due date.
- *Holidays.* Holidays are the new `holidays` table, kept in Settings →
  Holidays. Nothing is entered for the administrator, because the
  Philippine dates move every year.
- *The database checks too.* `app.require_working_day` refuses a
  weekend or holiday in `assign_work_order`, `reschedule_report`,
  `reschedule_work_order` and `add_task`. It reads the date as the
  Philippine calendar day (UTC+8).
- *A Riverpod 3 detail.* A provider nothing listens to is paused, so
  `pickSchedulingDay` listens to the holidays while it reads them.
  Without that, `.future` never completed.

**5. Work Order Management.**
- *Order.* Work orders are listed by priority, then oldest first, the
  same as Damage Reports. Both use one comparison,
  `core/utils/priority_order.dart`.
- *Filters.* The Apply button is gone. Each filter takes effect as it
  changes, and the search 300 ms after typing stops (Enter applies it at
  once). The separate draft and applied filters became one
  `workOrderFiltersProvider`.

**6. Faculty and Utility.**
- *The role labels.* End User became Faculty and Maintenance became
  Utility. The User Accounts tabs read Faculty, Utility Personnel and
  Administrators, and the profile shows Faculty or Utility Personnel.
- *The wording around them.* The Personnel page title, Create Utility
  Account, Task Assignment, the sign-in note (Utility personnel can now
  sign up), the terms notice, the requestor's "Assigned Utility
  Personnel" card, and the notices and refusals the database writes.
- *What did not change.* The stored role values, and the trade names of
  Table 3.3 (such as "Structural Maintenance Personnel").

## 48. The faculty app's bar balanced again, Help in the header, a lighter Home, and tabs that work from any page (2026-11-26)

The brief, for the faculty and staff app: put Notifications back in the
bar (Home, Reports, +, Notifications, Profile) with its unread count;
replace the header's bell with a help button that opens a Help page;
take the two quick-action tiles and View All off Home; and fix the Home
button doing nothing after a recent report was opened.

**The bug.** A recent report opens with `context.push`. Inside a
`ShellRoute`, a pushed page leaves the shell's `state.matchedLocation`
where it was (`/staff/home`), and `routerDelegate.currentConfiguration`
says the same. `navigateFromNav` compared that location with the tab's
page, found them equal, and only read the hidden Home page again: the
report stayed on screen. Only `GoRouter.state` (the topmost page) knows
about the pushed page. Now:

- `navigateFromNav` reads `router.state.uri.path`, so a tab from a
  pushed page goes to the tab's page (`go`), asking first about unsaved
  work as before;
- the three shells take their location from it too (`currentRoutePath`
  in `lib/shells/page_refresh.dart`), so the highlighted tab or sidebar
  item is the page actually on screen. A report opened on Home now
  lights Reports, where reports belong, and Help lights none.

The same fix covers the maintenance app (a work order opened from Home)
and the console (its pages open with `go`, but anything pushed is
covered). Tests: Home, open a recent report, Home: on Home (and the same
for every tab); Home, open a work order, Home; a page pushed over the
console's Dashboard, then Dashboard. The faculty test fails without the
fix.

**The bar.** `MobileBottomBar` lays its tabs out in two equal halves
around the button's slot, each tab as wide as its label (at least 52),
spread evenly in its half. Equal fifths gave each tab 68 at the 390 the
phone apps are laid out at, and "Notifications" needs 79. At 390 the
labels sit about 20 apart on the left and 9 on the right, the + in the
middle; narrower phones scale the whole app down (`AppViewport`), so
360 and 320 look the same, smaller. Should a label ever not fit (a font
wider than the app's, as in the tests), its half is scaled down as a
whole rather than overflow or cut a label. The maintenance app's bar is
the same widget and keeps its four tabs.

**The count.** The Notifications tab shows every unread notice, as a
number (what the bell showed). Opening it reads none of them: the list
shows which are new in bold, and they are read one by one or with Mark
all as read. So the faculty shell has no `NavBadgeClearer`, and
`requestorSectionOf` is gone; the console and the maintenance app keep
their per-section counts. The count is not on Reports as well.

**Help.** `MobileHeader.help` draws a question mark
(`Icons.help_outline_rounded`, "Help") where the bell was; the
maintenance app keeps the bell (`MobileHeader`'s default constructor).
It pushes `/staff/help` (`RequestorHelpScreen`), inside the faculty
shell so the bar stays, with four sections in the app's own words:
sending a report (the gold +, building and room or a QR code, title,
type or "Not sure", urgency, description, 1 to 5 photos, GPS, Submit
Report), the statuses (Pending, Under Review, Approved, Scheduled,
Assigned, In Progress, Completed, Rejected, with the chips' colours, and
a note that the list shows Approved and Assigned as In Progress),
scanning a QR code (the button at the top right of the report form, the
torch), and contacting GSU. **The GSU office's phone number and email
are not in the app**: none were given, and none were made up. The page
names the GSU Administrator's Office, as the app's other messages do,
and says to report anything dangerous in person too. Add the details
in `requestor_help_screen.dart` once GSU supplies them.

**Home.** The greeting, the reports overview and the three most recent
reports, 16 apart. The tiles and View All repeated the bar's + and
Reports.

Tests: `widget/nav_reselect_test.dart`, `widget/alerts_test.dart`,
`widget/requestor_app_test.dart`, `widget/personnel_app_test.dart`,
`widget/responsive_phone_test.dart` (the bar at every phone size, both
apps, with the real fonts: no label faded or cut, no half scaled, none
touching, the + centred; Help fits).

## 49. One count on the dashboard, every status in its own colour, and what is late and who is free (2026-12-01)

A review of the dashboard found the stat cards saying 10 reports and
the category donut saying 11. The cards left out merged, rejected and
archived reports; the donut counted everything, and took its
percentages from that larger number.

**One rule.** `DashboardScope` (`dashboard_providers.dart`) decides
which reports the dashboard counts, and `dashboardReportsProvider`
splits the reports once. The Total card, the status breakdown, Reports
by Category and Reports by Priority all read that split, so they agree
by construction.

- Counted: Pending to Closed (eight statuses).
- Not counted ("closed out"): rejected, merged, and archived. Archived
  means either the ARCHIVED status or an administrator's Archive
  (`archived_at`), and a report counts once.

The brief called this set "open/active" and asked for it to match
"Open Reports by Priority". But the cards counted completed and closed
reports while that chart counted only open ones, and the brief also put
Completed in the breakdown that adds up to the total. So the counted
set keeps completed and closed reports, and the chart now counts the
same set: it is "Reports by Priority", with finished reports as a
muted-green part of each bar, so what is still open stays visible. The
Total card says "Total Reports" rather than "Open reports", since
finished work is in it.

**The breakdown.** The three cards that grouped statuses (Needs Review,
In Progress, Completed) are replaced by:

- one Total card;
- Reports by Status, a tile for each counted status in lifecycle order,
  in its own colour, then a bar of the statuses' shares and the sum
  written out ("0 + 1 + … = 4 reports");
- Closed Out, the rejected, merged and archived counts, with a line on
  why they are not in the total.

"Scheduled" is not a status: it is an approved report given a date, so
the Approved tile notes how many are scheduled.

**Colours.** `StatusLook` (`status_chip.dart`) is the one map from a
status to a pale fill, a dark ink and an icon:

| Status | Colour |
|---|---|
| Pending | slate |
| Under Review | blue |
| Approved | teal |
| Assigned | indigo |
| In Progress | amber |
| For Review | purple |
| Completed | green |
| Closed | deep emerald |
| Rejected | red |
| Merged, Archived | warm neutral, told apart by icon |

Every chip carries its icon, so status never rests on colour alone. Ink
on fill and white on ink are both at least 4.5:1 (WCAG AA), checked in
`test/unit/core/status_look_test.dart`. The same word is the same
colour in every app:

- the faculty app's chips, filters, status pill, home accent and Help
  legend show what they say: its "In Progress" is In Progress's amber,
  "Scheduled" is Approved's teal;
- the utility app's work-order status and the console's Kanban counts
  use the work order's status: Pending slate, In Progress amber,
  Awaiting sign-off purple, Completed green.

**Recent Reports** gains Priority (the Damage Reports page's
`PriorityChip`), Date Submitted and Reporter, and shows the
`DisplayId.report` number. Where the card is narrower than the columns
need, Reporter goes first, then Location, then the date
(`RecentReportsColumns.fitting`). A stretching column needs 100 pixels
to stay, so a building's name is never broken mid-word.

**Under the table**, where the space stood empty:

- **Overdue Reports**: open work orders past their target day, by
  `WorkOrder.isOverdueAt` (the rule Analytics counts), the latest first.
  The card shows the count, the four latest with how many days late,
  each opening its report, and "and N more".
  `WorkOrder.daysOverdueAt` counts whole days.
- **Utility Personnel Workload**: every active utility person with the
  work orders they hold, counted by `personnelWorkloadProvider` (the
  assignment panels' own count), the freest first.

Both cards have loading skeletons and empty states. The two-column
layout no longer uses an IntrinsicHeight, so these cards and the
table's column choice can measure their width.

**The test reports on the live database** are left alone. Nothing in
the repository creates them; `docs/live_test_data_cleanup.md` gives the
preview query and the SQL that archives them with their work orders,
and an undo. It was checked against the migrations and seed in PGlite,
not on the live database.

Tests:

- `unit/presentation/dashboard_scope_test.dart`: with a rejected, a
  merged and two archived reports, the Total, the donut's sum and the
  priority chart's sum are equal; the donut's shares are of that total;
  every status adds up to it; overdue order and days; workload order.
- `unit/core/status_look_test.dart`: contrast, distinct colours and
  icons, the same word the same colour, the chip's icon.
- `widget/dashboard_populated_test.dart` and `dashboard_screen_test.dart`:
  the tiles and the sum, Closed Out, the new columns and which go first,
  overdue and workload, a phone width.

---

## 50. Console improvements: paging the Audit Log in the database, photos decoded small, and why the big lists still load whole (2026-12-01)

The 2026-12-01 console brief, Phase 7, asked for server-side pagination
with `range()` on the big lists, keeping LiveSync, or a reason why not.

**The Audit Log pages in the database.** It is the one list that only
grows, and read a period's newest 500 rows and paged them on the
device, so anything older in a long period could not be reached.
`AuditLogRepository.watchPage(AuditPageQuery)` now sends the action, the
person, the period and the search to PostgREST, and asks for one page
with `range()` and an exact count, in one request. LiveSync reads it
again when an entry is added (`watchRows` carries the rows and the count
as one row). The search is matched with `ilike` on what was done, who did
it, and the record id, including the id the console shows (`#DR-K3MPQ9`);
`AuditPageQuery.term` drops the characters PostgREST's filter syntax
reserves. The period starts at midnight, so the query stays the same all
day. The Person list is everyone with an account, plus anyone on the page
who no longer has one.

**Damage Reports and Work Orders still load whole, on purpose.**

- One read serves many screens. The same live list feeds the Damage
  Reports table and its stat cards, the dashboard, Analytics, the map, the
  stuck-report count and the header search. Paging the table would add a
  second query, not replace the first.
- What the table filters and sorts on is not all in the row. The search
  matches the assignee's name and the building; the sort goes by
  location, and Stuck needs working days with holidays. Doing these in the
  database would need views or functions for each, rebuilt as the rules
  change.
- Work Orders is a Kanban board: every open order is on screen at once.
- The size fits. One campus files reports by the hundreds, a few
  thousand a year; the rows are small, and the slow part of a page is its
  photos, not its rows.

Revisit when a year's reports pass about 5,000, or the Damage Reports
page takes over a second to show on a school computer. The way in would
be a `damage_reports_page` view with the joined names, paged like the
Audit Log, with the dashboard counts moved to a database function.
Notifications already reads a page at a time ("View older notifications"
raises the limit in the query).

**Photos are decoded at the size they are drawn** (`PhotoThumbnail`:
`cacheWidth` from the box and the screen's pixel ratio), with a grey box
while loading. Pressed, a photo opens full size. The report page, a
work order's completion photos and the map panel use it. The download is
still the original file: Supabase's image transformations would shrink it
but are a paid feature (`docs/operations.md` §3). Flutter's `Image`
already defers loading during fast scrolls. **The charts were not made
lazy:** they are `CustomPaint` over data the page already has, with no
library to load, so deferring them would save nothing.

**Backups and monitoring** are written up, not set up, as the brief
said: `docs/operations.md`.

Tests: `unit/presentation/audit_page_query_test.dart` (term, shown id,
paging, filters, midnight), `unit/repositories/audit_page_repository_test.dart`
(the request: filters, order, range, `or`, `count=exact`, the total read
from `Content-Range`), `widget/photo_thumbnail_test.dart` (decoded at 2×
the box on a 2× screen, labelled button, opens and closes),
`widget/core_features_test.dart` (the Audit Log as before, now paged).

---

## 51. The "nice to have" console brief: footer and Help, motion, dark mode, per-administrator preferences, palette, tour, weekly summary (2026-12-02)

**Per-administrator preferences live in the database** (migration
20261202110000): `admin_preferences`, one JSON document per administrator
(the reports table's hidden columns, the dashboard's arrangement, when
they saw the tour, the weekly summary), and `saved_report_filters`. Row
level security shows each administrator only their own rows; writes go
through `set_admin_preference`, `save_report_filter` and
`remove_report_filter`, which take whose rows from the sign-in. One
document rather than a column per preference: a new preference needs no
migration beyond allowing its key, and an older console reads a newer
document with defaults. Choices that belong to one browser (the theme,
the sidebar folded, the dashboard's period) stay in the browser.

**Dark mode is a palette switch, not a second set of widgets.** The
console's colour tokens that must change became getters choosing between
their light value and a dark one by `AppColors.brightness`, set by the
app from the account menu's choice before anything is drawn; the brand's
navy sidebar and gold, and the phone apps' tokens, stay constant. Text
styles became getters to follow it, and every `const` that enclosed a
themed colour was dropped (a script, then `dart fix` put back what could
stay constant). Changing the theme marks every element below the app for
one rebuild rather than mounting the tree afresh: go_router's navigators
carry GlobalKeys, which move rather than rebuild, and a fresh mount would
lose what is typed in a form. The sign-in page (Figure 13) and the phone
apps stay light; exports never read the tokens. A test checks every
status, priority, role and text colour at WCAG AA in both palettes.

**Loading and motion.** `LiveSync.firstReads` counts live views still
waiting for their first answer; the console's thin bar shows while any
are, after a quarter second. Console pages, and the phone apps' tabs,
fade in within 180 ms (`QuickFadePages`); pages pushed over a phone tab
keep the platform transition and its back gesture. Under reduced motion
there is no transition and the loading bars stand still.

**The dashboard keeps its drawn shape when arranged.** Each widget has a
zone (across the page, main column, side column); the administrator's
order applies within the zones, so any arrangement still reads as the
designed two-column page.

**The tour** starts once, only after the preferences have been read and
show no `tourSeenAt`; preferences that cannot be read mean no tour,
rather than one at every sign-in.

**The weekly summary** is built up to the sending: the figures and the
recipients in the database, the email in an Edge Function whose sender is
null until GSU chooses an email service (`docs/weekly_summary.md`). Its
database functions follow the house rule that every API function is
callable by a signed-in caller and decides inside: the recipients' list
refuses anyone but the service role or the database itself.

**Not built: preventive maintenance schedules**, which the manuscript
lists as future work; waiting for the adviser's approval.

## 52. The campus outline on every map, and report pins by priority (2026-12-08)

**One outline, defined once.** `lib/core/geo/dorsu_campus.dart` holds the
DOrSU main campus perimeter, its bounds and centre, and a point-in-polygon
check. The faculty app's geo-tag preview and pin picker and the console's
campus map (both its desktop and narrow layouts) draw it with one layer,
`CampusBoundaryLayer`: a navy edge and an 8% navy wash, from
`BrandColors`.

**Traced, not guessed.** The corners are OpenStreetMap way 169926966,
"Davao Oriental State University", as it stood on 2026-12-08. Every
campus building named on OpenStreetMap falls inside it. OSM draws the
campus with five corners, so the outline is coarse; each corner in the
file says what it is beside and which OSM node it came from, so it can be
moved, or a point added between two corners, without re-tracing.

**Maps stay on the campus.** flutter_map 8 has no bounds constraint, so
`CameraConstraint.containCenter` keeps the centre inside the campus bounds
plus about 220 m, and zoom stops at 16 going out. A map opens fitted to
the campus. The pin picker opens on its point when that point is on the
campus, and on the whole campus otherwise. It sends back what the pin
shows, not the far-off fix. A geo-tag from off the campus is still kept
and still filed: `isInsideDorsuCampus` is for display only, never for
deciding whether a report may be filed.

**Report pins by priority, never by colour alone.** On the console's
campus map each report's pin takes `effectivePriority`'s colour:

- Critical: red `#DC2626`
- High: orange `#EA580C`
- Medium: amber `#EAB308`
- Low: green `#16A34A`

These are the `AppColors.priorityPin*` tokens, a step lighter in the dark.
Each pin also carries its letter (C, H, M, L), in white or dark ink,
whichever stands out more. A priority the administrator has not
confirmed is drawn hollow: white inside a ring of the colour. The
selected pin is larger, with a gold edge. The faculty app's pin is the
same for every urgency level: the requestor's urgency is only a
suggestion.

The desktop pin was drawn with `Alignment.bottomCenter`, which in
flutter_map 8 places the marker below its point. Its tip was about 50 px
south of the report; the shared pin uses `Alignment.topCenter`.

**The key is the legend.** The old legend under the map ("Report pin",
"Pinned building") is gone. A key floats in the map's top-right corner:
- a row per priority, plus Building, each with a checkbox that shows or
  hides those pins at once
- what a hollow pin means
- how many reports are outside the campus map, which the camera cannot
  reach; they stay in the list beside the map

The checkboxes filter the map's pins only, not the Damage Reports filters
or the list. The choice lasts until the console is reloaded
(`mapPinFilterProvider`). The key is opaque to the pointer, so a click,
drag or wheel turn on it never reaches the map. It starts closed on a map
shorter than 400 px, and the camera fits the campus clear of it. The zoom
controls moved to the top-left.

**A pin's popup.** Pressing a pin still selects its report (the list and
details panel, as before) and also opens a small card above the pin. It
flips below the pin, or shifts sideways, where the map's edge would cut
it off. The card shows the report's number and title, the priority (with
"(unconfirmed)"), the coordinates to six decimals, and **Open report**.
It closes with ✕, Esc, or a tap on the map; closing it keeps the
selection. It is built from the map's own marker layers, not a new
package. It fades in over 120 ms, or not at all under reduced motion.

No database change. Tests: `test/unit/core/dorsu_campus_test.dart`,
`test/widget/map_pin_picker_test.dart`,
`test/widget/campus_map_priority_test.dart`, and additions to
`submit_report_screen_test.dart` (the urgency and coordinates saved
exactly as chosen; the pin the same for every urgency).
Screenshots: `tool/screenshots/campus_map_shots_test.dart`, which draws
the maps with OpenStreetMap tiles from a folder on disk.

## 53. The faculty app's header and tabs: bell and avatar; Home · Feed · + · History · Settings (2026-12-08)

Arranged after SmartMati, the city's reporting app, at Chris's request.

**Header.** The bell (unread count on it) opens Notifications; the avatar
(the person's initials, a 48 px button named "Profile") opens the
profile. Both are pushed over the current tab, so Back returns to it.
The question mark is gone from the header; Help is in Settings.

**Bar.** Home · Feed · (+ Report) · History · Settings.
- **Feed** is the old My Reports at the same address, `/staff/reports`,
  so a notification's link to a report still lands under it. It shows
  every report still under way, including a completed one waiting for
  its rating.
- **History** (`/staff/history`) is the finished ones: closed (rated),
  merged, rejected, archived (`finishedReportStatuses`). A report is on
  exactly one of the two. Newest finish first, grouped by month.
- **Settings** (`/staff/settings`): Help & FAQ; Appearance (the theme,
  moved from Profile); About (the Terms, read-only with Close and no
  I Agree, and the app version); Logout at the foot, asking first.

**Profile** in the faculty app is the account only now: no theme, no
Logout. The Utility app's Profile tab keeps both, unchanged.

Notifications' Back pops to the page beneath when there is one (both
phone apps), and goes home when opened directly.

**Feed cards** (the same day, after SmartMati's feed). Each card shows:
- the report number and filing date, with the status on the right
- the title, the place (with a pin icon) and the damage type
- the first photo, full width; it opens full size, and the rest of the
  card opens the report
- a note from GSU when there is one: the new date and reason for
  rescheduled work; "The work is done" while GSU waits for the
  requestor's answer; "Rate the repair" once they confirmed it fixed

**Feed filters** (the same day). The four chips became two dropdowns side
by side, as in SmartMati: **Status** (All, Pending, In Progress,
Completed) and **Damage type** (All and the seven types, each with its
icon). The damage type matched is the one the card shows: GSU's once it
has decided, the requestor's suggestion before. The two apply together,
and with the search. A dropdown that narrows the list is outlined in
gold. When nothing matches, **Clear filters** puts both back to All. The
menus are indexed, because a null "All" would read as a dismissed menu.

The theme picker lost
its palette tile, on Settings and the Utility Profile alike: beside it the
three choices did not fit a 390 phone, and "System" wrapped.

A campus-wide feed, of other
people's reports, was not built: the rules let a requestor read only
their own reports, so it would need a database change and the
adviser's agreement. No database change here.

Tests: `requestor_app_test.dart` (bar order, Settings rows, Terms,
History, Feed/History split), `alerts_test.dart` (the bell),
`profile_test.dart` (the avatar), `nav_reselect_test.dart`,
`responsive_phone_test.dart`, `unit/presentation/my_reports_test.dart`.

## 54. The report in three steps, starting at the camera (2026-12-08)

At Chris's request, after GCash's QR reader. The + now opens the camera,
not the long form. The report is one page at the same address
(`/staff/submit`), in three steps:

1. **Photo.** The live camera fills the screen. The white shutter is in
   the middle, **Upload** (the gallery) on the left, and a gold check
   (**Next**) pops in on the right with the first photo. Several photos
   can be taken in a row, up to the report's five; each shows above the
   buttons with a badge to remove it. A light button switches the
   phone's flash on as a torch, for dark rooms.
2. **Details.** The title, damage type, urgency, description and date
   needed, as before, under a small strip of the photos with **Change**
   (back to the camera). **Next** checks only these fields.
3. **Location.** Building and room, the QR scan button (moved here, as
   it fills them in), the geo-tag switch and its map pin, and **Submit
   Report**.

A step bar ("Step 2 of 3 · Details") sits under the title. The arrow and
the phone's Back step back a step, keeping everything entered; on the
camera, ✕ leaves, asking first when there is a photo. A step marks only
its own missing fields (`checkStep`, `checkedFields`). Submit still
checks everything, and goes back to the first step with something
missing.

**The camera** is the `camera` package (CameraX on Android), the one new
dependency, behind `CameraService` so tests use a still. Photos are 1080p
JPEGs, a few hundred kilobytes. The camera is closed when the step is
left and while the app is in the background (the gallery sends it
there), and opened again on return. When it cannot open (refused, no
camera, a browser without one) the step says so and offers **Allow
camera** and **Open settings** when refused, or **Try again** otherwise;
the gallery still works. Listing the cameras gives up after 10 seconds,
so a camera that never answers cannot leave the step spinning.

**Not done as first recommended.** The geo-tag does not start on the
first step. It is optional and off until switched on (§2.2), so starting
it would switch it on without asking; it stays a switch on the Location
step.

The old photo box (`photo_evidence_card.dart`) is gone; the camera step
replaces it. No database change.

Tests: `submit_report_screen_test.dart` (the camera step, the steps,
Back, the whole flow), `report_form_controller_test.dart` (`checkStep`,
`addPicked`), and `reportToPlace` in `fake_requestor_app.dart` for the
tests that need the last step.

## 55. Date columns read as days; the Details step in plain fields (2026-12-08)

**The error.** "Something went wrong" on the console's Damage Reports
table, and on the faculty app's lists, from the first live report with a
date needed. Postgres sends a `date` column as text (`"2026-12-14"`),
not a timestamp. `RowRecord` converted only timestamp columns, so the
report's `dateNeeded` arrived as a String. The model's converter refused
it, and one bad row fails the whole list it is in. It had been so since
the date needed came in (2026-12-05); nothing filed before had one.

**The fix.** `RowRecord.isDateColumn` names the `date` columns
(`date_needed`, `day`) and reads them as the calendar day at UTC
midnight. UTC because the converters call `toUtc()`: a local midnight
would turn into the day before in the Philippines. A test reads the
migrations and fails when a `date` column is added without being listed.
No database change; the live row was left as it is.

**The Details step** has plain fields, at Chris's ask: the navy panel,
the gold-tinted title and description boxes and their white text are
gone. The title and description use the app's default input look
(white, grey outline, primary-colour focus ring), like the selects and
the date button. Labels are dark and errors red. `TintedTextBox`,
`AppColors.formFieldTint`, `AppColors.formPlaceholder` and the
`formTitleInput` / `formTitlePlaceholder` text styles went with them. The
Location step keeps its gold panel.

## 56. Facilities without equipment or QR stickers; the Work Order Form export (2026-12-09)

At Chris's ask, after a plan he approved.

**Facilities.** The sidebar item is **Facilities** (it was Facilities &
Equipment): buildings and rooms only. The Equipment card, its two key
numbers, its dialog, and the rooms' Sticker code and Equipment columns
are gone. So are the rooms' QR labels and Print all labels, and the room
dialog no longer asks for a sticker code: a new room's code is still made
from its record, as the database needs one, and an edited room keeps its
code. The equipment records stay in the database, so a report that names
one still reads. Deleting a room now deletes any equipment still recorded
in it first; otherwise the database's "still has equipment" refusal would
keep the room for good, with no way left to remove the equipment. (The
live database had one such row on 2026-12-09, in one room.)

**The faculty app's QR scan** is gone with the stickers: no scan button on
the report's Location step, no `applyQrCode`, no scanned `asset` on the
form, and no "Scanning a QR code" in Help (whose report steps now follow
the three steps of §54). Tool and material QR codes, and the personnel
scanner, are unchanged.

**Export.** Export data left the console's top bar. The Analytics period
export (CSV, Excel, PDF) moved onto the Analytics page's header, beside
the period; the command palette keeps it too. Each report now has
**Export work order**, on its row's menu on Damage Reports and on its
page: the report on GSU's paper **Work Order Form, FM-DOrSU-GENSRVC-04**
(Issue 01, Rev 00, effective 07.22.2022), as a PDF.

- **The form is not changed** (Chris: "that's the admin papers"). The PDF
  draws it box for box: the heading, the document code block, the title,
  and the table with GSU's rows, labels and column widths. Printed text
  is in Times as on the paper; what GSUhub fills in is in Public Sans. The
  seal's place is left empty until the university's seal is supplied.
  The motto's quotation marks are straight: the built-in Times has no
  curly ones.
- **Every status exports.** One not Completed or Closed asks first ("This
  report is not completed yet ... Export it anyway?").
- **Only what is done.** A box stays blank until its step happened:

| Box | From |
|---|---|
| Department | the reporter's account |
| Date Requested | filed |
| Classroom/Office | the report's place |
| Date/Time Started | the work order started |
| Time finished, Date Completed | the approved accomplishment report's filing |
| Date Needed | the report (a calendar day) |
| Problem | title and description |
| Work Description | the technician's diagnosis |
| Work Details | the accomplishment report, once filed for sign-off |
| General Remarks | the sign-off note (audit trail), once signed off |
| Materials and Tools: QTY IN / USED / OUT | issued / used / returned (`material_balances`) |
| Requested by / Assigned to / Inspected by / Conformed by | the reporter / the crew / who signed it off / the reporter, once they said it is fixed (not the automatic confirmation) |
| Workmanship Rating | the reporter's Service quality stars: 5 Outstanding ... 1 Poor |

  The rating uses Service quality ("how well the repair itself was done")
  rather than an average of the three rows, as workmanship is the quality
  of the repair. QTY IN and OUT are filled after all: the material
  balances (2026-12-05) hold what was issued and returned.

No database change. Files: `lib/features/work_orders/presentation/work_order_form/`.
Tests: `work_order_form_data_test.dart`, `work_order_form_export_test.dart`,
`facilities_screen_test.dart`, `console_delete_test.dart`.

## 57. One lit row on the dashboard (2026-12-09)

Hovering a row in **Needs attention** seemed to light two. Three causes,
all fixed in the rows themselves:

- **Rows that looked the same.** Two work orders titled "Test only" in
  the IT Building sat one under the other. Every row's second line now
  starts with the report's number (`#DR-F1QKCF · IT Building · due Nov
  28`).
- **A fade between rows.** The fill and the chevron faded over 160 ms, so
  the row just left stayed half lit while the next lit up. Both now change
  at once (`DashboardRow`, also used by Recently filed).
- **A ring left from the keyboard.** Flutter's focus highlight mode stays
  "keyboard" while a mouse is used on a computer, so a row reached with
  Tab kept its ring and chevron while the mouse lit another. The ring now
  also needs `KeyboardMode.active` (`lib/shells/admin/shell/keyboard_mode.dart`):
  true after a key press, false after a click or a mouse move, like a
  browser's focus-visible. Only `DashboardRow` reads it; the console's
  other rings are unchanged.

Open (not changed, rules to decide): a For Review work order still counts
as overdue; an Approved report with no work order is never flagged.

No database change. Tests: `dashboard_row_test.dart`,
`attention_lists_test.dart`.

## 58. Scan room QR in the report's camera step; room stickers back (2026-12-10)

The manuscript has faculty and staff scan QR codes when they report
(§3.4 functional requirements: "Scan QR codes to auto-fill facility or
asset information during report submission"; also §1.4, §1.5, §1.7), and
the administrator manages "QR code generation". §56 had removed the room
stickers and the faculty scan, so the app no longer matched. Chris chose to
bring the scan back, inside the camera step that starts the report:

- **Photo | Scan room QR**, a switch under the camera step's title. Scan
  closes the photo camera first (a phone opens one camera at a time) and
  shows `QrScanView` (`mobile_scanner`, already a dependency, ML Kit on
  Android) in the same screen. A room's code shows "Room 203 · Engineering
  Building" with a check, then the step turns back to Photo by itself
  (`CameraStep.foundPause`, 1.2 s). A code that is not a GSUhub room says
  why and the reader stays open; the same code is not tried again for 3 s.
- **The scanned room shows** as a chip above the shutter, and on the
  Location step as "From QR scan" under the selects. The mark follows
  `ReportFormState.scannedRoomId`: choosing another room or building takes
  it away. The building and room can always be changed by hand.
- **Forgot to scan:** Scan room QR on the Location step opens the
  full-screen scanner (`qrScanLauncherProvider`).
- **Scanning is optional.** Rooms without a sticker are chosen as before.
- **Facilities:** each room row has its QR code (show, download one
  label); **Print QR labels** on the Rooms card makes an A4 sheet of the
  active rooms listed (choose a building first for its rooms only); each
  building row has a print button for its rooms. Labels: the room, its
  building, and the code (`QrLabel.facility`).
- Equipment stays gone (§56); `QrLookup` still accepts an equipment code
  and fills in its room, but none are printed.

No database change: every room already has its `qr_code`. Not tried on a
real phone yet; the reader is replaced by a fake in tests
(`qrScanViewProvider`). No torch in scan mode.

Tests: `submit_report_screen_test.dart` (Scan room QR group),
`report_form_controller_test.dart`, `facilities_screen_test.dart`,
`requestor_app_test.dart` (Help).

## 59. Torch in Scan room QR; new reports first; dashboard periods and the Report log (2026-12-10)

**Torch.** Scan mode in the report's camera step has a torch in the
top bar, where the photo camera's light sits. `QrScanView` now owns a
`MobileScannerController` (QR only), so it stops and starts the reader
itself as the app leaves and returns, follows the step's `torchOn`, and
reports through `onHasTorch` whether the camera has one: no torch, no
button. The torch is off each time the reader opens.

**New reports first (the GSU Administrator's request).** In Damage
Reports' default order a report not yet reviewed (still Pending, before
anyone pressed Start review) comes before every reviewed one, whatever
its priority, the newest on top (`newBeforeReviewed`). Once its review
starts it takes its place by priority, Critical first and the oldest
first within one (`byPriorityThenOldest`, unchanged). "Reviewed" is the
status, not "opened by me", so every administrator sees the same order
and it survives a refresh. A column the administrator sorts by orders
everything by that column. The layout is unchanged.

**Dashboard periods (the GSU Administrator's request).** The period
control is Daily, Weekly (Monday to Sunday), Monthly, Quarterly, Yearly
or Custom (it was Today, 7 days, 30 days, Custom). Each is a calendar
period: the current one, or any before it with ‹ under the title (› comes
forward again; nothing past the current one), or the one holding a day
picked from the calendar. Every number, chart and card counts the chosen
period, and the trends compare with the one before ("compared with the
month before"). `DashboardPeriod.anchor` is a day inside the period
shown; it is not remembered, so the dashboard opens on the current
period. Old saved choices open as their nearest (Today → Daily, 7 days →
Weekly, 30 days → Monthly), and the default is this month. Because a
current period now runs to its end, a report stamped a little ahead of a
slow computer clock is no longer missed.

**The Report log**, a new dashboard widget beside Recently filed (it can
be hidden or moved like the others): for the period, how many reports
were submitted, how many reviews began and how many work orders were
completed (and for how many reports), then every audit entry on a report
or a work order, newest first, filterable to Damage reports or Work
orders, each opening its record. 15 at a time with Show more; up to
1,000 entries a period, said when there are more.

No database change. Tests: `submit_report_screen_test.dart` (torch),
`reports_screen_test.dart` (new first), `dashboard_period_test.dart`,
`dashboard_controls_test.dart` (past periods, Report log),
`dashboard_extras_test.dart`.

## 60. Dashboard on a phone; the review in three steps that can be undone (2026-12-10)

**Dashboard polish.** On a phone the Report log stacks each entry (time
and kind on one line, then what was done) and its three numbers share a
row; on every period longer than a day its entries sit under day
headings (Today, Yesterday, then the weekday). Recent activity, which
repeated the log's latest entries, ends with "See all in the Report log",
which scrolls there. Recently filed, too narrow for even its Report,
Priority and Status columns, shows each report as a short card instead
of a cut-off table. The six period buttons, unreadable at phone size,
are one button that lists them.

**The review in three steps (Chris's request).** The report page's four
steps were Start review, Confirm type and priority, Approve or reject,
Assign or reschedule; but Approve waited for the confirmed priority and
did nothing else, so steps 2 and 3 were one decision pressed twice. They
are now Start review → Confirm and approve → Assign or schedule.

- Confirm and approve, in the classification panel, saves what changed
  (if anything) and approves, in one press. It can be pressed with
  nothing changed: there may be nothing left to change, and it then
  approves with what is shown (before, Confirm was disabled once saved,
  and approving was a separate button at the top). Reject stays at step
  2. At the top, Check type and priority scrolls to the panel.
- Once approved the panel only shows what was approved; Assign or
  schedule, at the top, scrolls to the assignment.
- Back on steps 2 and 3, after a confirmation: Under Review back to
  Pending (a review started by mistake), and Approved back to Under
  Review (the approval undone, to change the type or priority). What was
  saved stays; who decided and when is cleared. Not once a work order
  exists: Assigned never moves back.
- The requestor is not told of a step back to Pending (they were told it
  was received, which still holds); an approval undone tells them "Report
  being reviewed again", since they were told it was approved.

Migration `20261210120000_review_step_back` adds the two moves to
`app.report_can_move`, lets `app.transition_report` take Pending as a
target (refusing a step back on a report with a work order, and
auditing "Approval undone" / "Review undone"), and adds the two cases to
`app.report_notice`. It must reach the database before the console that
offers Back. Tests: `review_step_back.test.sql`,
`admin_report_detail_test.dart`, `report_flow_test.dart`,
`report_status_test.dart`, `report_notice_test.dart`,
`lifecycle_transitions_test.dart`, `report_notices_test.dart`,
`dashboard_controls_test.dart`, `dashboard_populated_test.dart`.

## 61. No Photo Evidence on the Utility completion form (2026-12-10)

The GSU administrator asked for the Photo Evidence section to go from
the Utility app's work order page: each task already takes proof photos
(Upload Proof, camera or gallery), so the completion form asked for the
same pictures twice.

- The completion form keeps Completion Notes, materials and Mark
  Complete. Photo Evidence and its picker are gone.
- At Mark Complete, the proof photos on the worker's tasks for that work
  order go into the accomplishment report, up to its 5. The Completion
  Notes card shows them under PROOF PHOTOS, as thumbnails, with a line
  saying how many go; above 5 it says the first 5 go and all of them stay
  on their tasks. The confirm dialog repeats it.
- With no proof on any task, a warning in that same place says to use
  Upload Proof on a task above, and Mark Complete stays off. GSU still
  gets at least one photo of the finished work, as §3.4 asks.
- Upload Proof now shows on a task already ticked done as well, so proof
  can be added after the tick. `app.add_proof_photos` already allowed it
  while the work order is open.
- Polish on the same page: Pre-assigned Materials and Materials Used say
  "nothing yet" in one line, like Tools With You, instead of a large
  empty state that was taller than their lists (`AsyncValueView` takes an
  `empty` widget for it). The page is about 330 px shorter.

No database change: `app.submit_accomplishment` takes any 1 to 5 photo
URLs, and the task proof URLs are those. Tests: `personnel_app_test.dart`,
`workflow_steps_test.dart`.

## 62. A dashboard header that stays put; GSU holds work from the board (2026-12-10)

Two things Chris found on the console.

**The period bar jumped.** The header put "Dashboard" with the period's
dates under it on one side and the period bar on the other, in one row
only while they fitted (an `OverflowBar`). "Today · compared with
yesterday" fitted; "Dec 7 – 13, 2026 · compared with last week" did not,
so pressing Weekly dropped the bar to a new line. It moved out from under
the pointer, and whichever segment landed there lit up, which looked
like a broken hover. Now the header is two rows that never trade places:
the title with freshness, Refresh and Edit dashboard; then the period bar
first, with ‹ dates › and "compared with" after it. Only the text after
the bar changes length. A hovered segment is a shade darker than the
track (`DashColors.segmentHover`), no longer a faded copy of the chosen
white one. The tooltip says "Pick another day / week / …". The test
sweeps widths from 1100 to 2400 px; the old header failed it at 1200.

**On hold from the board was a dead end.** A card dropped on On hold was
refused with "Put work on hold … from its work order", but only the
Utility app had Put on hold. Now:

- Dropping an In progress card on On hold opens "Put the work on hold":
  the Utility app's reasons (Parts not available, Equipment not
  available, Waiting for access, Other) and details, shared as
  `HoldReasonFields` in `hold_form.dart`. Cancel leaves the card where it
  was.
- Pending, or any other status, is refused at once with why: only work in
  progress goes on hold.
- A card on hold dropped on In progress asks "Resume the work?", showing
  the reason. Dropped anywhere else, it says to resume it first.
- The card's ⋮ offers Put on hold or Resume work; the work order page
  has a Put on hold button (Resume was already on its hold notice).

Migration `20261210150000_gsu_hold`, Chris's choice: GSU may hold work
before the technician has recorded a diagnosis (waiting for access before
anyone has looked); a technician still records one first. When someone
other than the technician on the work holds or resumes it, each assigned
technician is told: "… on hold. Stop the work until it is resumed.
Reason: …", and "… You can carry on with the work." Without the
migration the console still works, but the database refuses GSU's hold
on undiagnosed work and the technician is not told. Tests:
`gsu_hold.test.sql`, `work_orders_screen_test.dart`,
`work_order_detail_test.dart`, `dashboard_controls_test.dart`.

## 63. The phone apps use the Work Order Form's words (2026-12-13)

Chris asked for the phone apps to be easier to use and to follow GSU's
paper Work Order Form, FM-DOrSU-GENSRVC-04. He picked four of the ideas
offered; the form itself and its PDF export are unchanged.

- **Problem (faculty app).** The Details step's "Damage description" is
  now **Problem**, the form box it fills, with a line under it ("What's
  wrong? Say what you see and since when.") and an example as the hint.
  The empty-field message says "Describe the problem." The report page's
  DESCRIPTION and the Utility work order's DAMAGE DESCRIPTION say PROBLEM
  too, so the same text has one name everywhere.
- **Work Description and Work Details (Utility app).** The Diagnosis card
  is now **Work Description** ("What you found"), and Completion Notes is
  **Work Details** ("What you did to fix it"). These are the boxes they
  fill on the form. Only the words changed: the database still calls
  them `diagnosis` and `completion_notes`, and the server's refusal still
  says "Record the diagnosis first", which the app's own check now shows
  before the server is asked. The console keeps "Diagnosis" for now.
- **THINK SAFETY!!! (Utility app).** Start work opens a sheet with the
  form's heading and a short checklist: one line for the job's damage
  type (power off at the breaker for Electrical, water valve for
  Plumbing, and so on; none for General Maintenance), then gear, ladders,
  keeping people out, and stopping to tell GSU. The work starts only on
  "I'm ready, start work"; "Not yet" leaves it pending. Nothing is
  recorded. The sheet opens on the root navigator: from the page's own,
  the tab bar's raised Scan button covered "Not yet".
- **Started and Finished (Utility app).** The status card shows the two
  times the form prints in Date/Time Started and Time Finished. Started
  is `started_at`; Finished is when the latest accomplishment report was
  filed, shown while the work waits for sign-off or is signed off, and
  gone again if GSU sends it back. "Not yet" until then. The In progress
  line under the title no longer repeats "Started …"; it shows the due
  date when there is one.

Department on the Details step (shown from the profile, and kept on the
report) was offered too and held back for now. No database change; the
phones need a new APK. Tests: `submit_report_screen_test.dart`,
`personnel_app_test.dart`, `workflow_steps_test.dart`,
`nav_reselect_test.dart`.

## 64. The report form's Problem step follows the Work Order Form (2026-12-13)

Chris asked for the faculty app's Details step to look like the Work
Order Form's process while keeping the app's design. The paper's
requester boxes come in this order: Department, Date Requested,
Classroom/Office, Date Needed, Problem, Requested by. The step now follows
it, with the same fields, labels, step bar and buttons as before.

- **Work Order Request card** at the top, read-only, in the gold-edged
  card of the report page (now shared as `GoldEdgeCard`): Requested by
  (the signed-in name, as the report stores it) and Date requested
  (today). On paper the requester writes these by hand. Department will
  join them when the report keeps it; that was held back.
- **Problem** holds both parts the printed form joins in its Problem
  box: "In a few words" (the report's title) and "What's wrong? Say what
  you see and since when." (its description). FACILITY / ISSUE TITLE is
  gone. The empty-title message is "Say the problem in a few words."
- **Date needed** follows the Problem.
- **Helps GSU sort it**: damage type and urgency, which the paper does
  not ask, come last under that heading, with "Your best guess is fine:
  GSU confirms both."
- **Step names** come from the form: step 2 is "Problem" (was Details),
  step 3 is "Classroom / Office" (was Location). The steps keep their
  order: a room QR scan in step 1 still fills step 3.
- **After you submit**, under Next: "GSU assigns it → Utility fixes it →
  GSU inspects it → you confirm and rate it", the form's Assigned to,
  the work, Inspected by and Conformed by in plain words. Screen readers
  hear it as a sentence.
- The faculty Help page's report steps describe the new order.

No database change, and what a report stores is unchanged. The phones need
a new APK. Tests: `submit_report_screen_test.dart` (the labels and their
order), `requestor_app_test.dart`.

## 65. The Utility work order follows the Work Order Form (2026-12-13)

The same idea as §64, on the Utility app's work order page, where most of
the form is filled in. Chris approved five changes; the app's cards and
look stay.

- **Work Order card** in place of the place card, gold-edged
  (`PersonnelCard(edge:)`) like the faculty request card: Requested by,
  Date requested, Classroom/Office (the report's location, else the
  facility, as the printed form fills it) and Date needed when set; then
  the damage type and priority, PROBLEM and the report's photos. The
  "Reported by … · time" line went into the first two rows. The rows are
  `FormBoxLine`, shared with the faculty card.
- **The form's order**: Work Order, Work Description, Tasks, the materials
  and tools, Work Details. Work Details stays last, not before the
  materials as on paper, because Mark Complete is in it and takes the
  materials off stock.
- **MATERIALS AND TOOLS RECONCILIATION** heads the four material and tool
  cards, with what the form's columns mean here: IN is what GSU issued
  you, USED is what the job used, OUT is what you returned. The cards are
  unchanged; one IN/USED/OUT table was left for later.
- **Sign-off** card at the bottom, the form's signature row: Requested by
  (the requester), Assigned to (You, and how many others), Inspected by
  (GSU: after you mark it complete, checking your work, or signed off on
  a date) and Conformed by (the requester: after GSU signs off, waiting
  for them, confirmed fixed or automatically, or says it is not fixed).
  Words carry the state; a tick, clock or empty circle repeats it. Only
  what the page already loads is used: no other account is looked up.
- Under Mark Complete: "After you mark it complete: GSU inspects it → the
  requester confirms and rates it".

No database change. The phones need a new APK. Tests:
`personnel_app_test.dart`.

## 66. GSU confirms every tool hand-over after the technician scans (2026-12-13)

The GSU Administrator's feedback (Part 5): in the demo a technician's scan
returned a tool by itself, and the custodian never saw it come back. The
Nov 16 rule stays (no administrator action alone moves a tool: the
technician still scans), and a second step is added after it: the
custodian confirms. Both are needed.

- **Scan, then confirm.** A technician's scan (a checkout GSU asked for,
  a tool borrowed by scanning it, a return GSU asked for, or a return
  nobody asked for) now marks the request `scanned`. Nothing else moves:
  a tool being collected stays `reserved`, a tool being returned stays
  `borrowed` with its loan open. The administrators get "Confirm the
  checkout/return of X".
- **Confirm or turn down.** Inventory → Tools shows a "Waiting for your
  confirmation" card (and Confirm on the tool's row): Confirm checkout
  creates the loan; Confirm return closes it, with the condition the
  technician gave, which the custodian can correct (Poor sends it to
  repair). "Not handed over" undoes the scan: a request GSU made goes back
  to waiting for the technician; one the technician started is cancelled
  (a checkout frees the tool). The technician is told either way.
- **Database:** migration `20261213120000_custodian_confirms_tools.sql`.
  `tool_requests.status` gains `scanned`, with `scanned_at`,
  `return_condition`, `return_notes` and `confirmed_by`; the
  one-open-request-per-tool index covers `pending` and `scanned`; a
  return the technician starts has no due date. `confirm_tool_checkout`,
  `borrow_tool_by_scan` and `confirm_tool_return` now record the scan;
  new `confirm_tool_handover` and `reject_tool_handover` (administrators
  only); cancelling or asking back a scanned request is refused. The
  audit log says who scanned and who confirmed.
- **Phone:** the messages say GSU confirms next; Materials & Tools lists
  "Waiting for GSU"; a scanned tool's page shows the scan and offers
  nothing more, and reads the tool again once GSU confirms.

Deploy order: the migration first, then the console, then a new APK. The
current APK does not know `scanned` and must be replaced. Tests:
`custodian_confirms_tools.test.sql` (25), `tool_functions.test.sql`,
`tool_requests.test.sql`, `inventory_management_test.dart`,
`personnel_work_test.dart`, `inventory_screen_test.dart`,
`materials_and_tools_test.dart`, `personnel_app_test.dart`.

## 67. One "View report" window for every report (2026-12-13)

*Since 2026-12-16 the buttons say Export Report, and the window has an
Export report menu in place of Print report and Close: see §71.*

The GSU Administrator asked for one way to read reports (Parts 1, 2 and
4): press View report, choose the period, read the table, then print.
Monthly is the one used most.

- **The window** (`lib/features/reports/presentation/report_window.dart`):
  the dashboard's own period control (Daily, Weekly, Monthly, Quarterly,
  Yearly, Custom from the calendar, ‹ › to step back), the report's
  figures and tables, and Print report, which opens the same as a PDF in a
  new tab. A report is a `PrintableReport` (figures, counts, tables);
  `PrintableReportPdf` prints any of them in the work order PDF's look,
  with Inter drawing the peso sign Public Sans lacks.
- **Dashboard:** Export report is now View report, in the same place. It
  opens on the period the dashboard shows; every period is offered, not
  only a week, month or year. `WorkOrderReportPdf` and its controller
  were folded into the shared window and PDF.
- **Inventory:** View report beside Scan QR, with two reports. Tool usage:
  how many times each tool was checked out in the period (every tool
  listed, the unused with 0), who used it, the time out, then each
  checkout. Tool usage offers Daily, Weekly, Monthly and Custom only, no
  Quarterly or Yearly (Chris, 2026-12-13); a window on one of those opens
  it on this month. Materials usage: what was used on work orders and its value,
  the material requests filed, and the stock on hand with its value (as
  it stands now; the store keeps no past balances).
- **Reads:** `getLoansBetween`, `getTransactionsBetween` and
  `MaterialRequestRepository.getBetween`, each read once for the period.
- **Not acted on, by type** (Part 3): the dashboard's Reports by category
  says, per category, how many reports are Pending or Under Review, the
  Needs review tile's meaning, so they add up to it. The words open those
  reports on Damage Reports.

- **On screen, a column is never narrower than its longest word**, measured
  in the style the cell is drawn in (the theme's letter spacing included),
  so "Completed" is not broken in two; a table wider than the window
  scrolls sideways.

The page layouts, the shell and the sidebar are unchanged. No database
change. Tests: `inventory_reports_test.dart`, `work_order_report_test.dart`,
`dashboard_work_order_report_test.dart`, `inventory_screen_test.dart`,
`dashboard_scope_test.dart`, `dashboard_populated_test.dart`,
`printable_report_view_test.dart`.

## 68. Fixes from a bug scan of the web console and phone apps (2026-12-13)

Chris asked for a scan for bugs on the web and the phones. The console and
both phone apps were driven in a browser against the local stack; these
were found and fixed.

- **An address that names no page** (a typo, an old bookmark) showed
  go_router's bare red "Page Not Found". It now opens the home of the app
  it was meant for (`/staff/…` the faculty home, `/personnel/…` the
  Utility home, anything else the dashboard), and the guard asks to sign
  in if needed: `fallbackLocationFor` in `app_router.dart`.
- **Scrollbars without a controller.** The dashboard's Needs attention
  list, the inventory tables and the Work Order board each had a
  Scrollbar given no ScrollController. It then looks for the page's
  primary controller, which those lists are not attached to: scrolling
  them threw, and their scrollbar could not be dragged. Each list and its
  scrollbar now share one controller; the sideways ones use the new
  `SidewaysScroll`. Nothing looks different.
- **The live connection kept rejoining.** `LiveSync` started its wait over
  the moment a channel joined, and reads everything again on each join.
  A server that accepts the join and then refuses the changes had the
  console joining, and reading every view, every two seconds. The wait
  now starts over only once a channel has stayed joined
  `stableAfter` (30 seconds); until then each retry waits twice as long,
  up to 30 seconds.

The refusal itself came from the local Docker stack (Realtime's own
`realtime.subscription` index out of step with its version, error 42P10),
not from the app; restarting the local stack is the remedy there. Tests:
`app_router_test.dart`, `dashboard_populated_test.dart`,
`sideways_scroll_test.dart`, `live_sync_test.dart`.

## 69. On Hold counts as open; a merged report names where it is tracked (2026-12-13)

Chris asked whether merging duplicate reports was sound. Two faults were
found and fixed.

- **On Hold was not open to the database.** `app.report_is_open` was
  written before On Hold existed (20261205120000) and never learned it.
  So GSU could not merge a new report into one whose work is on hold
  (the database refused: "… so no report can be merged into it"), though
  it is the same damage and the work will resume; deleting a piece of
  equipment let one with an On Hold report go; and the weekly summary's
  buildings with the most open reports left those reports out. Migration
  `20261213150000_on_hold_is_open.sql` adds On Hold to the check, and the
  weekly summary now uses the check rather than its own list. The phone
  apps and the console already counted On Hold as open
  (`ReportStatus.isOpen`).
- **"Filed earlier" was not always true.** The faculty page of a merged
  report said "GSU is tracking this damage under report …, filed earlier."
  GSU keeps the report whose work is already under way, which may be the
  later one, and can merge either way from the review page. It now reads
  "GSU is tracking this damage under report …".

Tests: `on_hold_is_open.test.sql`, `report_detail_test.dart`.

## 70. Work Order Form numbers: WOF-<building code>-<year>-<number> (2026-12-13)

The GSU Administrator's feedback, Part 6: every work order needs a
reference number for the ISO documents, made by a pattern, not at
random. Suggested: `WOF-<building code>-<year>-<number>`, as in
`WOF-A-2026-1001`, with building codes set by the administrator (A for
the Administration building, AB, FACET, Engineering, Nursing, Gym).
Migration `20261213160000_work_order_form_numbers.sql`.

- **Building codes.** `buildings.code`: letters and digits, at most 10,
  one building to a code, set in the Add/Edit building window on the
  Facilities page (a new Code field, with the number it gives shown under
  it) and shown in a new Code column of the Buildings table. The console
  asks every building for one; the database still takes a building
  without a code, so an older console keeps working, and an edit that
  sends none keeps the code the building has.
- **The number** is given when the work order is raised (the insert
  trigger of `20261211120000`) and never changes: the code of the room's
  building at that moment, the year in the Philippines, and one count a
  year across all buildings from 1001, as in the example. The number
  alone orders the year's work orders; WOF-A-2026-1001 and
  WOF-FACET-2026-1002 never share one.
- **No building, or no code yet:** `GEN` (general), which no building may
  take. Setting the codes before new work orders are raised avoids these.
- **Before this:** work orders keep their WO-2026-0017 numbers (a number
  never changes). Damage reports keep DR-2026-0042.

Not done, as the feedback left them open: the year/month/day in the
number (the Administrator mentioned it, the order unclear; the example
has the year only), and the number on the printed Work Order Form, which
copies the paper form FM-DOrSU-GENSRVC-04 exactly and has no box for it.

Deploy the migration before the console: the new console sends the code,
which the old database does not take. Tests:
`work_order_form_numbers.test.sql`, `reference_numbers.test.sql`,
`report_flow_rules_test.dart`, `facilities_screen_test.dart`,
`supabase_contract_test.dart`.

## 71. Export Report: one menu, PDF first (2026-12-16)

Chris asked for View report, on the dashboard and on Inventory, to be
called Export Report, for the window's Print report and Close buttons to
go, and for one Export report button under the X with a menu of files,
the PDF being the main one.

- **The window is otherwise the same:** it opens on the report, the
  period is chosen, the figures and tables are read. The X (or Escape, or
  a press outside) closes it.
- **The menu** (`report_export_menu.dart`, `report_format.dart`): PDF,
  first and in bold, opens in a new tab as Print report did; Excel, Word
  and CSV are saved. All four hold the figures and tables on screen, and
  share the PDF's file name.
- **Excel:** a Summary sheet (figures, counts, notes), then a sheet for
  each table with its header in row 1, frozen, with filter arrows. Dates
  and peso amounts are written as dates and numbers, so they sort and add
  up. What people typed is always text, so a title beginning with "=" is
  not a formula.
- **Word:** the PDF's pages (the seal, the heading, the same columns,
  page numbers), for a report whose words must change before it is sent.
  Written with the `archive` package the Excel file already used; no new
  package.
- **The table** no longer looks cut off: the window is wider, and a table
  that still does not fit shows its sideways scroll bar.
- **The PDF's work order number column** was made for the old short
  numbers and broke "#WOF-GEN-2026-1001" in two; it is wider.

The Analytics page's Export data keeps its three formats. Tests:
`report_export_files_test.dart`, `dashboard_work_order_report_test.dart`,
`inventory_screen_test.dart`. The Word and Excel files were also opened
in Microsoft Office.

## 72. Fewer things to type or find out late (2026-12-16)

Five changes to how the system works, not how it looks, chosen by Chris
from a list of twelve. No database change.

- **Rooms by floor, with a search** (faculty; `room_picker_sheet.dart`,
  `room_floor.dart`). The Room box opens a list under floor headings, the
  lowest first, with a search by room or floor from eight rooms up. GSU
  writes floors by hand ("1ST FLOOR", "2ND"), so the spellings of one
  floor are read as one; the records are not changed. Rooms with no floor
  come last, under Other rooms.
- **Titles that say the problem** (faculty; `common_problems.dart`). Nine
  common problems to tap over the title box; eight are keywords of Table
  3.3, so a tap also helps the classification ("Light not working" is
  not, and GSU may add it in Settings). A typed title needs at least four
  letters, with a vowel: "Hh" and "Gf" had been filed. The app checks
  this, the database does not.
- **Next step** (Utility; `next_step.dart`). One button at the top of a
  work order: Start work, Record what you found, Add a proof photo, then
  Write what you did and Mark Complete. The cards below still do the same
  things; THINK SAFETY still comes before Start work. With several tasks,
  Add a proof photo goes to the tasks, to choose which one it is for.
- **What is missing, before Mark Complete** (Utility). A checklist over
  the button: what you found, a proof photo, what you did, and the tasks
  ticked off. Each line goes to what it asks for. The first three are
  required, as the database requires them, and the button waits for them;
  tasks not ticked are only said, as before.
- **Reasons to pick when rejecting** (console; `reject_dialog.dart`):
  Duplicate report, Not part of GSU's work, Not enough details, Other,
  with details after it. Other needs the words. It is stored as one text,
  as before, so the requestor's page and the history need no change.

**Fixed on the way:** the Utility work order page was a lazy list, so
notes typed at its foot were thrown away when the technician scrolled up
to add a proof photo. The page is now built whole, and the notes are kept
by the page. And a message still showing no longer covers the camera or
gallery choice.

Tests: `room_floor_test.dart`, `room_picker_test.dart`,
`common_problems_test.dart`, `submit_report_screen_test.dart`,
`personnel_app_test.dart`, `workflow_steps_test.dart`,
`admin_report_detail_test.dart`.

## 73. What the GSU Administrator asked for on 2026-12-14 (2026-12-16)

Eight changes from the recorded meeting with the GSU Administrator,
checked against the code first and chosen by Chris. The meeting also asked
for requests that are not damage (moving or borrowing chairs and fans);
those wait for the adviser, because the manuscript's scope is damage
reporting and maintenance.

**The work order report** (`work_order_report.dart`)

- **By service.** The window has a row of All, Electrical, Aircon
  maintenance, Plumbing and General services (`service_groups.dart`).
  General services is Structural, Carpentry, Cleaning and Sanitation, and
  General Maintenance. The seven categories of the manuscript stay as they
  are in the database and on every form; a service is only a way to read
  them. A table, By category, gives pending, in progress, on hold and the
  rest for each one.
- **Carried over from earlier.** A work order is now in a period's report
  when it was open at any time in it. Before, one raised in October and
  still unfinished was missing from December's report. Raised + Carried
  over = Completed + Not yet completed, always.
- **A period that has ended is reported as it stood when it ended**, from
  the times the work was raised, started and completed; a period still
  running uses the status now. So November's report printed in December
  counts work finished in December as not yet completed. On Hold and For
  Review are the exception, because a work order keeps no dates for every
  time it entered them: in a past period, work finished since shows as in
  progress, and work still open shows the status it has now.
- **Requested by** is a column, read from the damage reports behind each
  work order. The printed Work Order Form is not changed.
- The window opens from the dashboard's Export Report. (A second button,
  Work Order Reports on Work Order Management, was removed the same day:
  §74.)

**Tools** (`tools_section.dart`, `tool_usage_report.dart`,
`tool_work_order_field.dart`)

- **Not yet returned** is a filter on the Tools tab, the longest out
  first, with since when and for which work order under the name. The
  cards Active tool loans and Tools in repair open these filters. The tool
  report has the same list, with tools borrowed before the period and
  still out at its end.
- **Broken** is a new condition, and the same day it took the place of
  Poor (§75). Before, a tool returned as Poor went to repair. Broken goes
  to repair, and a broken tool is never on the shelf: marking one broken
  sends it to repair, and bringing it back from repair makes it Good. The
  database keeps the rule (`20261216100000_broken_tool_condition.sql`).
- **The work order is asked, not skipped.** Borrow and Check out open on
  nothing, and need a work order or "Not for a work order". A technician
  with no open work order has only the second, chosen already. The app
  asks this; the database still accepts a checkout with no work order.
- The report's "Times used" is **Times borrowed**, which is what is
  counted, and **Last time out** says when each tool was last borrowed.

**Deploying:** the migration first, then the console, then the APK on
every phone, and only then may anyone choose Broken: an older APK cannot
read that condition, and its tool list would fail to open.

Tests: `work_order_report_test.dart`, `inventory_reports_test.dart`,
`dashboard_work_order_report_test.dart`, `inventory_screen_test.dart`,
`personnel_app_test.dart`, `personnel_work_test.dart`,
`broken_tool_condition.test.sql`, `custodian_confirms_tools.test.sql`,
`tool_functions.test.sql`.

## 74. Tools confirmed or declined on their own line, and the page renamed Work Order Reports (2026-12-16)

Chris's corrections to §73, and his idea for the Tools tab.

**One list on the Tools tab** (`tools_section.dart`)

- The cards Waiting for your confirmation and Waiting for a technician
  are gone. They repeated the table below them: the same tool had two
  Confirm buttons.
- **What GSU has to act on is first.** A tool a technician has scanned
  goes to the first line, the latest at the top, with *To confirm* as its
  status, a gold bar at its start, and what the cards showed under the
  name: "wants to borrow · Dec 16, 3:14 AM" and the work order, or
  "returning" and the condition the technician gave. Tools waiting for a
  technician's scan follow, then the rest by tool ID. The All filter has
  a gold dot while something is to confirm, whichever filter is chosen.
- **Confirm and ×, side by side.** While a request is open the × takes
  Delete's place. What it does depends on what is open:

  | The line | × |
  |---|---|
  | a technician wants to borrow it | Decline, with a reason |
  | a technician scanned it back | Not received yet |
  | GSU's own request, not scanned yet | Cancels the request |

- **Back from repair** is on the line of a tool in repair, in place of
  the word Locked. It was only in the tool's details.

**Declining says why** (`decline_tool_dialog.dart`,
`20261216110000_decline_tool_requests.sql`)

- "Not handed over" read as if the tool were already changing hands. A
  technician's scan is a *request*: GSU confirms it, and then they take
  the tool. The console, the app and the notifications now say so.
- A reason is picked: Needed for another job, Tool is not available, Tool
  has a problem, Asked by mistake, or Other in the administrator's words.
  It is kept on the request (`tool_requests.close_reason`), in the audit
  log and in the tool's history, and the technician reads it in the
  notification.
- A declined checkout always ends. Before, one GSU had started went back
  to waiting for the scan, which left the tool reserved for someone just
  told no.
- A return has nothing to decline. Not received yet leaves the tool on
  loan, as before, and asks the technician to bring it in and scan again.
- The reason is optional in the database, so the console already deployed
  keeps working between the migration and its update. The new console
  always asks for it.
- The technician is still not notified when GSU *confirms*; their app
  updates by itself. Chris left that until after the dry run.

**Work Order Reports** is the new name of the Damage Reports page, its
sidebar item and the places that name it: the administrator said it is
not only about damage. Only the page is renamed. A record is still a
damage report, as in the manuscript, in the database, the faculty app and
the printed form. Searching the console for "damage reports" still finds
the page.

**The button Work Order Reports on Work Order Management** (§73) is
removed: "build now" had meant the new name. The report by service opens
from the dashboard's Export Report.

**Tooltips in dark mode** were white on a light box. Each page coloured
its own text and left the box to the theme, which is light in dark mode.
The theme now sets both (`DashColors.tooltipBox`, `tooltipInk`), and the
pages set neither.

**Deploying:** both migrations first (§73's and this one), then the
console, then the APK on every phone.

Tests: `decline_tool_requests.test.sql`,
`custodian_confirms_tools.test.sql`, `tool_requests.test.sql`,
`inventory_screen_test.dart`, `personnel_app_test.dart`,
`inventory_management_test.dart`, `tool_request_test.dart`,
`command_palette_test.dart`, `dark_theme_test.dart`.

## 75. Poor is no longer a tool's condition (2026-12-16)

Broken (§73) says what Poor had been used for, so Chris had Poor removed.
A tool is now **Excellent, Good, Fair or Broken**: Fair is worn but still
works and stays on the shelf, Broken goes to repair.

- **It cannot be chosen** anywhere: adding or editing a tool, confirming a
  return, and the technician's return sheet list
  `ItemCondition.choices`.
- **It can still be read.** `ItemCondition.poor` stays in the enum and in
  the database, because past loans and the audit log say it, and because
  a phone not yet updated still sends it: refusing it would lose the
  return. No migration is needed.
- **Where a record still says Poor, a person decides.** It could mean Fair
  or Broken, so neither is guessed. Editing such a tool asks for another
  condition, and a return an older app sent as Poor cannot be confirmed
  until GSU has chosen one.
- The service rating's "Poor" is not this one. It is a box on GSU's Work
  Order Form (FM-DOrSU-GENSRVC-04) and stays.

Tests: `inventory_screen_test.dart`, `personnel_app_test.dart`,
`personnel_work_test.dart`.

## 76. The system check: wrong, cut and repeated things fixed (2026-12-16)

A check of the console and both phone apps, page by page, before the dry
run. No database change.

**Wrong, now right**

- **"Is it fixed?" on the faculty Home** showed while GSU was still
  checking the work, and its View opened a report with no question. It now
  shows only for a repair waiting for that faculty's answer
  (`DamageReport.awaitsConfirmation`). *For Confirmation* counts the same
  reports, and work in For Review counts as In Progress
  (`MobileReportGroup.of`).
- **Someone on leave could be assigned** from Task Assignment. Assign is
  off for them and says why, as on the report page. The screens enforce
  this; since §77 the database does too.
- **Finished work stood above open work** when sorted by priority: an old
  closed High report came before an open Medium one. Open comes first now,
  on Work Order Reports and Work Order Management
  (`openBeforeFinished`). New reports still come first of all (§59).
- **The ⋮ was outside the table on a laptop.** Below their full width the
  columns narrow together, the report's own column last, and the headings
  shorten (`Submitted`, and none over the ⋮). Checked from 1280 to 1536.
- **Work order numbers were cut** on the board beside Overdue. The tag now
  goes under the number when both do not fit.
- **Recent activity** on the Dashboard listed tool requests, which the
  Report log it links to does not have. It lists reports and work orders.
- **The chosen rating** on an approved report was dark on dark.
- **Words:** a repair confirmed because nobody answered says *Confirmed
  automatically* on the timeline, not "by requestor"; the faculty Help
  says Feed, then History; a finished job says *No work description was
  recorded*, not "Record the cause before you…"; the Audit Log and the
  logs made from it show numbers (`#WO-0002`) and plain names instead of
  raw ids and codes (`audit_words.dart`).

**Shown twice, now once**

- Task Assignment had two Assign buttons. The report's is **Choose**, and a
  person's Assign appears once a report is chosen.
- The report's and work order's number is in the top bar and once on the
  page. `BackLink` ("← Work Order Reports") replaces `Breadcrumbs`, which
  repeated the top bar.
- The rating form of an approved report is folded behind *Show the
  ratings*; the result is in the Classification card.
- A reason given in the card at the top of a faculty report (not accepted,
  on hold, rescheduled, not fixed) is not repeated on the timeline.
- A code GSUhub does not know offers *Scan again* only. *Try again* stays
  for a failed connection, where it can help.
- My Profile lists email, role and status once, in all three apps.
- *Busy* everywhere (Personnel said "On task"), and *Add personnel*
  everywhere (User Accounts said "Create utility account").

**Clearer (asked for on 2026-12-18)**

- **A scanned room** in the Utility app lists under *Your work here* only
  the technician's work that GSU has not signed off yet, so they can tell
  whether they were sent there. For Review stays in it, as on their home
  page: it can still come back for rework. Completed work is listed below,
  under *Done here before*. Work is matched by room, so scanning a piece
  of equipment shows all of their work in its room.

Tests: `mobile_report_overview_test.dart`, `audit_words_test.dart`,
`reports_table_test.dart`, `task_assignment_test.dart`,
`work_orders_screen_test.dart`, `report_timeline_test.dart`,
`report_detail_test.dart`, `admin_report_detail_test.dart`,
`dashboard_controls_test.dart`, `profile_test.dart`,
`personnel_app_test.dart`, `personnel_screen_test.dart`,
`requestor_app_test.dart`, `report_flow_rules_test.dart`,
`scheduling_rules_test.dart`.

## 77. A second check before the dry run (2026-12-19)

Chris asked for the whole system to be checked again for bugs and
duplicates before the dry run of Monday 2026-12-21, and for what could be
done to be done.

**Wrong, now right**

- **The number in "Report submitted"** was made up: until a report's row
  had been read, `DisplayId` showed the first letters of its id
  (#DR-FKCKDP) while Feed and the console said DR-2026-0047. The faculty
  app now reads the report back once after filing and names it by the
  database's number. If that read fails, the message has no number.
- **Carpenters and structural workers looked alike.** Table 3.3 gives both
  the label *Structural Maintenance Personnel*, so Approve account offered
  it twice as a trade, and Task Assignment (its list, trade filter and
  Assign dialog), the Dashboard's Team and Personnel performance named a
  carpenter that way. A person's trade is
  now its name (*Carpentry*, *Structural*), as on the Personnel page and
  in Edit account. Matching a report to people still follows Table 3.3.
- **The mouse wheel over the campus map** on Work Order Reports zoomed the
  map instead of scrolling the page. In the page the wheel scrolls. Zoom
  in and Zoom out, a drag and a double click still work, and the
  fullscreen map still zooms by the wheel.
- **Discard changes** in Settings looked pressable with nothing to
  discard. Toolbar buttons are grey when they cannot be pressed.
- **Someone on leave** can no longer be given work by the database either
  (`20261219100000_no_work_for_someone_on_leave.sql`), not just by the
  screens (§76). One trigger on `work_orders` checks only the people a
  change adds. Work they already held stays theirs and can still be
  handed to someone else. Test: `no_work_on_leave.test.sql`.
- **Made-up work order numbers.** In the practice run the console's
  "Work order … was raised" card and the report's Work order field said
  #WO-KHY34J, the first letters of the id, while the work order was
  WOF-GEN-2026-1001. Both now read the work order and show its number once
  it has loaded; until then the card says "A work order was raised for
  this report". The faculty app cannot read work orders (they are for GSU
  and the people assigned), so its report page and Ratings show the
  report's own number instead of a made-up one.
- **A borrowed tool waiting for GSU's confirmation** was hidden on the
  Tools tab when the filter left it out (Available, say, while the tool is
  reserved). A tool to confirm now leads under any filter.
- **Mark complete** told the technician the report went to the requestor.
  It goes to GSU for sign-off first; the message now says so.
- **The rating words** on a faculty report page ("Very Satisfactory",
  "Outstanding") broke in the middle of the word on a phone. The word now
  sits under its stars.
- **Status history in two styles.** The database writes a report's
  statuses in capitals and a work order's in words, so one history read
  "from PENDING to UNDER REVIEW" above "from Pending to In Progress". The
  console now shows a report's in words too (`auditDescription`). The log
  itself is not rewritten, so old entries read the same way.
- **A notice read out with two full stops.** A screen reader said "…as
  completed.. 22 minutes ago" on the phone's Notifications. A sentence
  gets one full stop.

**Shown twice, now once**

- **The submission** was in a report's Status history twice: the page's
  own first row and the database's "Submitted …" entry. That entry is
  left out there and stays in the Audit Log.
- **The building** was named twice in a report's place: the form saves
  the room as "Science Building, BIOLOGY LAB", which was put after the
  building ("Science Building · Science Building, BIOLOGY LAB"). The
  report's header, the map and its list now show "Science Building ·
  BIOLOGY LAB" (`placeOf`, `roomOf`), and the console's Location card
  shows the room under Facility, not the building again.
- **Recent activity** on the Dashboard said "Status updated" above each
  change and never which record. It is worded as the Report log below it:
  what changed, then the record's number and who.
- **The Classification card** of a report not yet reviewed said "Awaiting
  administrative review" three times. The note at the top says it; the
  two fields say *Not reviewed yet*.

**Removed**

- **CSV in Export Report** (§71). Excel gives the same rows, with the
  title and sheets. Export data on the Analytics page (§13, §56) keeps
  CSV.

**Seen in the practice run, not changed**

A whole job was run on the local copy (DR-2026-0047, WOF-GEN-2026-1001).
These were seen and left, because they change how a page works:

- The console's report page does not show the rating's stars; the
  history says "Rated the service", and the stars are on the Work Order
  Form and in Analytics.
- A task stays *In progress* on a work order GSU has signed off.
- The note to the technician can still be edited on a completed work
  order.
- The materials a technician used show on the work order only when they
  press **Record Material**; an approved request alone is not "used".

**Left for Chris**

- The GSU contact on live is a placeholder (0900 000 0000, no email),
  set on 2026-12-19 at Chris's request until GSU gives theirs. Change it
  under Settings → Support contact.
- *light not working* as an Electrical keyword is a Settings change on
  live, for the GSU Administrator or Chris to make.

Tests: `submit_report_screen_test.dart`, `scheduling_rules_test.dart`,
`report_map_data_test.dart`, `dashboard_controls_test.dart`,
`console_delete_test.dart`, `admin_report_detail_test.dart`,
`reports_table_test.dart`, `settings_screen_test.dart`,
`dashboard_work_order_report_test.dart`, `report_export_files_test.dart`,
`inventory_screen_test.dart`, `rate_service_test.dart`,
`report_detail_test.dart`, `personnel_app_test.dart`,
`audit_words_test.dart`, `alerts_test.dart`, and
`no_work_on_leave.test.sql` for the database.

## 78. Notifications close to real time, and a session that has ended goes straight to sign-in (2026-12-20)

Chris found notifications a little late, and an app opened again after a
long idle showed the page it was left on for a moment before moving to the
sign-in page.

**Notifications**

There is no server push: each app shows notices from its own live view of
the `notifications` table, kept up to date by the one Realtime channel
(`LiveSync`, §45). A notice was late when that channel was down: a phone
asleep or a tab out of sight can lose it without a word, the heartbeat
notices up to a minute later, and meanwhile the screens were read again
only every 20 seconds.

- Back after 10 seconds or more out of sight, the app puts in a new
  channel at once and reads everything again (`LiveSync.reconnect`). A
  channel that kept failing is not waited out.
- While the channel is down, the views on `notifications` are read every
  5 seconds; the rest stays at 20. The reads are small, and only while it
  is down.

On localhost the channel never joins: the local Realtime service is an
older image (v2.143.4) that refuses every subscription with 42P10, and the
CLI now expects v2.191.0. Restarting the local stack fixes it. Live
Realtime has no such error.

**Session**

The app's clock was kept in memory only, so an app opened again started
counting from then, and learned the session had ended only when the
database refused it. And signing out waited for the phone's push token to
be retired, over the network, before leaving the page.

- The device keeps when the person last did anything
  (`session.last_activity`: the account and the time; at most every 10
  seconds while in use, at once when the app goes out of sight, emptied
  at sign-out). An app opened with a session already signed in, past the
  limit since then, ends it there, without showing the page or asking the
  database. Kept for someone else, or not kept, counts for nothing.
- From the moment a session ends, the router takes the person as signed
  out (`InactivityMonitor.ended`) and the sign-in page shows with its
  line. The push token is retired and Firebase signed out behind it, in
  that order; a sign-in pressed meanwhile waits for them. The page is
  drawn light from the start, as once signed out.
- A phone app is checked when it is shown again, not only when it is back
  in use.
- A chosen sign-out ("Sign out now", Logout) is as before.

The database's own limit, per account, is unchanged. The device's is per
device, as the app's clock always was.

Tests: `live_sync_test.dart`, `inactivity_monitor_test.dart`,
`auth_controller_test.dart`, `session_expiry_test.dart`.

## 79. The console's sign-in page is for the Administrator only (2026-12-20)

A faculty or Utility account could sign in on the console's page. The
router then opened that account's own home, which was right, but the
page's welcome pop-up showed over it anyway: "Login successful, Welcome
to the GSUhub admin console", with the account named "Administrator".
Nothing was exposed, since the guard and the database's rules kept the
admin pages shut, but the words were wrong. Chris chose to turn such
accounts away rather than let them in without the pop-up.

- `AuthService.signInWithEmailAndPassword` takes `onlyRoles`. The console
  page passes `{UserRole.admin}`, and the phone apps' page passes nothing,
  so any role can sign in there as before.
- An account outside `onlyRoles` is signed straight back out, with
  `WrongSignInPageFailure`: "This page is for the GSU Administrator.
  Faculty and Utility staff, please sign in on the GSUhub mobile app." The
  console shows every other failure as "Invalid email or password", so it
  tells a stranger nothing. This one is shown as it is, because it comes
  only after the password checked out.
- The auth-state stream turns the account away too. It reads the profile
  on its own and can finish after the sign-in has already returned, so
  the roles of the latest sign-in are kept rather than cleared. The app
  never takes the account as signed in, even for a moment. If it did, the
  router would open that account's home and then send it to the phone
  apps' sign-in page when the sign-out came.
- Someone already signed in to the faculty or Utility app in the same
  browser who opens the console's address goes to their own home, as
  before, with no pop-up.

No database change. Tests: `firebase_auth_service_test.dart` (new, with
the late auth-state event), `admin_login_screen_test.dart`.

## 80. Small leftovers from the practice run and the running list (2026-12-22)

Chris asked for whatever could be done without his word or anyone
else's. These are the items from §77's "seen, not changed" list and the
running list that needed no rule decided and no change to live data.

- **The rating on the console's report page.** The history said only
  "Rated the service"; the stars were on the Work Order Form and in
  Analytics. A *Requestor's rating* card now shows the three ratings with
  their words and the comment, under the "Is it fixed?" card, once the
  rating is given. Before that there is no card.
- **A task left unticked on finished work.** Mark Complete lets a
  technician submit with tasks not ticked ("you can still submit",
  2026-12-16), so after GSU signs off, a task could read *In progress*,
  or *Overdue*, forever. Once the work order has left the technician (For
  Review or Completed), such a task reads **Not ticked off**, on the
  console and on the phone, with no gold "going" mark and no Overdue
  line. The record is not changed: nobody ticked it, and the database
  says so. The technician's Today and Coming up lists already left out
  closed work.
- **The note to the technician on completed work.** It could still be
  edited and saved. On a Completed work order it is now shown as text,
  "This work order is Completed; the note no longer changes." It stays
  editable while the work is open or For Review, where a send-back
  writes it.
- **Another administrator's review arriving.** When someone else saved a
  review of the report while this administrator had ratings not saved,
  the form switched to theirs without a word. The version check already
  kept the database safe (§42). Now the fresh form says so at the top,
  with a close button: "Another administrator saved a review of this
  report just now. The form shows their review; the changes you had not
  saved were not kept." The panel asks the outgoing form, while it is
  still there, whether the saved review throws away what was picked
  there. The administrator's own save never counts: not while it is
  saving, nor once that form has saved.
- **Recent activity on the dashboard is live.** It was read once, so new
  work only showed after a refresh. It now watches the audit trail
  through LiveSync, as the Audit Log page has since 2026-12-01
  (`AuditLogRepository.watchRecent`). It left the page refresh's "read
  once" list, since LiveSync reads it again on a refresh.
- **The session warning on a narrow screen.** It sits above the phone's
  scaled 390-wide layout, so it gets the screen's own width, and its two
  rows ran 137 px off a narrow one. The countdown line and the buttons
  wrap now.
- **The technician is told when GSU confirms a tool hand-over.** A
  decline already sent a notice; a confirmation sent none. Chris held
  this until after the dry run (2026-12-14). Migration `20261222100000`
  redefines `app.confirm_tool_handover`, the body checked to be the same
  as live's before it was written, with one notice per branch: *Confirmed:
  Claw Hammer is checked out to you* (and the return date when there is
  one) and *Confirmed: Multimeter is back with GSU* (with the condition
  it came back in). They reuse `toolCheckoutConfirmed` and `toolReturned`,
  which the phones already know, so no new APK is needed. Both open
  Materials & Tools. Pushed to live on 2026-12-22 with Chris's OK; the
  function on live was checked to be the local one afterwards.

**Found while running the end-to-end tests** (Chris agreed to wipe the
local database for them, 2026-12-22; they had not run since Objective 1
for want of Docker):

- **The demo data no longer loaded.** `supabase db reset` (and
  `run_local -Reseed`) stopped at "Pedro Reyes is on leave and cannot
  take work". The demo shows Pedro on leave now, with jobs he finished
  before, and the rule from 20261219100000 refuses any work order naming
  him. `tool/seed.dart` now writes the history with that trigger off
  inside the seed's transaction, and turns it back on before the commit.
  The rule is about giving new work, and the seed only records old work.
  `supabase/seed.sql` got the same four lines by hand rather than being
  regenerated: regenerating changes every row's millisecond offsets.
- **`weekly_summary.test.sql` failed on a seeded database.** It counted
  the demo data, which is recent, along with the fixtures. It now sets
  the demo rows aside first (`tests.pre_existing`), as
  `on_hold_is_open.test.sql` does: moved out of every week the summary
  reads, and archived, inside the test's own transaction.
- **End-to-end flow 3 had fallen behind the workflow.** It submitted the
  work with no diagnosis and rated the service with no "Is it fixed?"
  answer. The database has asked for both since 2026-12-05. The flow now
  records both, as the apps do. All nine end-to-end tests pass on the
  local stack.

**Checked and already done** (the running list was out of date): Record
Material picks the work order when only one is open (Objective 7.B); the
Borrowed message no longer covers the Return sheet; low-stock alerts are
sent as notices (`admin_notifications`); the Audit Log page is live. The
materials a technician used still show only once they press **Record
Material**. That is how it is meant to work: an approved request is not
material used.

Tests: `admin_report_detail_test.dart` (the rating card; another
administrator's review, with nothing picked, and one's own save),
`work_order_detail_test.dart` and `personnel_app_test.dart` (signed-off
work), `session_expiry_test.dart` (a 260-wide screen; it fails on the old
layout), `page_refresh_test.dart` (recent activity live, and read again
on a refresh); `tool_handover_notice.test.sql`, `weekly_summary.test.sql`;
`e2e/supabase_flows_test.dart`. On 2026-12-22, 1,993 Flutter tests, all
1,196 database tests on a freshly seeded database, and the 9 end-to-end
tests passed.

## 81. The requestor's report page says more about the work (2026-12-22)

Chris asked whether faculty should see a detailed status for everything
GSU and the Utility personnel do on their report. Five things were
recommended and he said to do all of them. The rule throughout: say what
is happening and who is doing it, and keep GSU's internal working off
the page (the task checklist, material amounts and tools, the note to the
technician, priority scores, and administrators' own names).

- **Five stages along the top.** Received → Reviewed → Assigned → Being
  fixed → Done, in place of the design's three (Submitted, Active,
  Finished: everything from approval to sign-off read "Active"). A stage
  still under way (GSU reviewing, a technician being chosen, the work
  being done) is ringed; a finished one is filled with a tick. Approved
  is "Assigned, under way"; On Hold and For Review are "Being fixed".
  Merged, not accepted and archived reports have no stages: the page
  says why instead, as before (`StageProgress.of`). The admin console and
  the Feed's filters keep the three `ReportProgress` stages.
- **Who made each step.** Each timeline entry has a small "By …" line:
  "By you", "By GSU" for any administrator (never their name), the
  technician by name, and "By GSUhub" for what it did itself (the
  automatic "is it fixed?" confirmation). The database fills two new
  columns, `changed_by_role` and `changed_by_name`, from the account of
  whoever made the entry (a trigger, so no function can say otherwise).
  A name is kept for technicians only. A requestor cannot read other
  accounts, which is why the name is copied, as `personnel_name` already
  was on an assignment. Entries from before today were filled in once by
  the migration: the history is insert-only, so the migration switches
  that guard off for the one update and back on.
- **The planned day.** While the report is Assigned or In Progress, a
  card says "GSU plans to do the work on Thu, Dec 24." (or "planned the
  work for", once the day has passed). It is the work order's scheduled
  day, which the requestor cannot read for themselves.
- **What was done.** Once the work is sent in (For Review, Completed,
  Rated), a card above "Is it fixed?" shows the technician's work
  description, their name, when they sent it, and their photos. It is
  read from their latest accomplishment report, so a send-back and a
  second report show the second. The photo links are the signed links
  stored with the report (ten years), so no storage rule changed.
- **Material steps.** "Waiting for materials" goes on the timeline when a
  technician asks GSU for materials, once per batch (a second request
  while one is waiting adds nothing). "Materials ready" goes on once
  nothing is waiting and GSU approved at least one of them since. A
  declined request adds nothing: the technician hears why, and either
  carries on or asks again. What was asked for, and how much, is never
  on the requestor's page. A trigger on `material_requests` writes them,
  at the request's own time (filed, or decided).

The planned day and what was done come from one new function,
`report_work_details(report_id)`, which only someone who may read the
report can call (`app.can_read_report`): its requestor while their
account is active, GSU, its technicians. It returns only those two
things. The page reads it again whenever the report or its timeline
changes, and every change it shows (assigned, rescheduled, sent in)
writes the timeline too. While it loads, or if it cannot be read, the
page is as it was without it.

**Older apps.** The phones already in use read each timeline entry's
`status` as a report status, and an unknown one would stop them reading
the whole timeline. So the material steps keep the report's own status in
`status` and are marked in a new `step` column, with a plain sentence in
`note` ("Waiting for materials: the technician asked GSU for what the
work needs."). An older app shows that sentence under the report's
status; this app shows the step's name and hides the sentence. One small
oddity on an older app until it is updated: if the technician asks for
materials before starting the work (report Assigned), that app's
"Assigned Utility Personnel" card may show "GSU utility personnel" and
the request's date. The new app never takes a step for the assignment.

**Deploy order.** Either order works: without the migration the new app
simply shows no planned day and no work done, and the timeline reads as
before. Push the migration first all the same, then hand out the new
APK. The console needs no change.

**Demo data.** After a local reset the seed's two pending material
requests put "Waiting for materials" on their reports. The pgTAP
fixtures switch the trigger off for their two requests, so each report's
history there is only the rows the fixtures write.

Tests: `report_timeline_details.test.sql` (who, forged values ignored,
the material steps, the planned day and the work done, who may read
them); `report_timeline_test.dart` (the five stages, "You"/"GSU"/name/
"GSUhub", a material step never the assignment); `row_record_test.dart`
(the new columns, an unknown step, the function's answer);
`report_detail_test.dart` (the page: stages, planned day, by-lines,
material steps, what was done above "Is it fixed?"); 
(the app calls the new function). On 2026-12-22, 2,007 Flutter tests and
all 1,222 database tests passed. The end-to-end tests were not run again:
none of them files a material request or reads the timeline.
