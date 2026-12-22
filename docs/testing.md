# Testing GSUhub

Objective 7.B: *conduct functionality and usability testing; identify and
fix bugs.* This document says what is tested, how, and where each
requirement of the manuscript (§1.5 and §3.4, "Requirements
Specification") is proven. The manuscript evaluates the system against
the ISO/IEC 25010 characteristics (functional suitability, performance
efficiency, usability, reliability, security, compatibility,
maintainability, portability); the automated tests cover what a machine
can check, and the usability checklist at the end is for the team's
sessions with real users.

## The test sets

| Set | Where | How to run | Last run |
|---|---|---|---|
| App: unit and widget | `test/unit`, `test/widget` | `flutter test --exclude-tags e2e` | 1243 passed (2026-11-18) |
| App: end to end | `test/e2e` | local stack running, then `$env:SUPABASE_E2E='1'; flutter test test/e2e` | 6 passed (2026-11-17) |
| Database (pgTAP) | `supabase/tests` | `npx supabase test db` (Docker), or `cd tool/sql_tests; node run.mjs` and `node run.mjs --seed` (PGlite, no Docker) | 899 passed in PGlite, empty and seeded (2026-11-17); 716 on Postgres 17 (2026-11-05) |
| Photos (real uploads) | `tool/storage_api_test.mjs` | local stack running, `node tool/storage_api_test.mjs` | 14 checks passed |
| Token exchange | `supabase/functions/tests` | see `supabase/README.md` (Deno) | 27 passed (2026-11-14) |
| Data move | `tool/migrate/migrate.test.mjs` | `cd tool/migrate; npm test` | 8 passed |
| Release builds | `scripts/check_release_output.ps1` | after a release build: `-WebDir build\web` or `-Apk <file>` | passes |
| Static checks | the whole project | `flutter analyze`, `dart format --set-exit-if-changed lib test tool` | clean |

**The end-to-end flows** file a report with photos and a geo-tag, have an
administrator approve it while the requestor's screen watches it change,
then assign it, have the technician work it and submit the
accomplishment report, sign it off, and rate it — checking the audit
trail, the stock ledger and the technician's open-work count on the way.
Run them on a warm, idle machine. Flow 2 waits up to 30 seconds for
Realtime to bring the approval to the requestor's open stream, and it
has timed out in two situations: straight after `npx supabase db reset`,
while Realtime restarts, and while a release build was compiling beside
the Docker stack (2 of 9 runs on 2026-10-21). On an idle machine it
passed 5 runs out of 5. A screen opened in the same moment that its
report changes could miss that one update the same way, so it is worth
watching for in the usability sessions.

**Two backends in the tests.** The widget tests run the real screens
against an in-memory backend (`test/support/firestore_backend`, the
Firestore repositories the app used before Objective 1). What the
database itself does — who may read and change what, every function's
checks, the ledger, the notices — is proven by the pgTAP tests, and
`test/unit/repositories/supabase_contract_test.dart` checks that every
call the app makes names a database function that exists, with the
parameters it takes. The e2e flows join the two: the app's real
repositories against the real stack.

## Requirements and the tests that prove them

### Faculty and staff (mobile)

| Requirement (manuscript §3.4) | Tests |
|---|---|
| Register and log in | `widget/requestor_auth_test.dart`, `unit/presentation/sign_up_controller_test.dart`; `account_functions.test.sql` (signing up files a pending profile under the signed-in email); the token exchange's tests |
| Submit a report with description, photos, location and geo-tag | `widget/submit_report_screen_test.dart`, `unit/presentation/report_form_controller_test.dart`, `unit/repositories/report_submission_test.dart`; `report_functions.test.sql`; `storage_policies.test.sql`, `tool/storage_api_test.mjs`; e2e flow 1 |
| Scan a QR code to fill in the facility or asset | `unit/qr_codes/qr_lookup_test.dart`, `widget/submit_report_screen_test.dart` |
| See the classified damage type and the priority | `widget/report_detail_test.dart`, `unit/presentation/report_pills_test.dart` |
| Track the status in real time | `widget/report_detail_test.dart`, `unit/presentation/report_timeline_test.dart`; e2e flow 2 (the approval reaches the requestor's open stream) |
| Notifications for acknowledgment, assignment, status and completion | `widget/alerts_test.dart`, `widget/push_test.dart`, `unit/notifications/report_notice_test.dart`; `report_functions.test.sql`, `work_order_functions.test.sql`. A phone with the app fully closed: **blocked**, see below |
| See earlier reports and their history | `widget/requestor_app_test.dart`, `unit/presentation/my_reports_test.dart`, `unit/repositories/my_reports_query_test.dart` |
| Rate the service | `widget/rate_service_test.dart`, `unit/repositories/rating_test.dart`; `feedback_notification_config.test.sql`; e2e flow 3 |

### GSU administrator (web)

| Requirement | Tests |
|---|---|
| Log in with an administrator account | `widget/admin_login_screen_test.dart`, `unit/routing/route_guard_test.dart`, `unit/core/app_router_test.dart` |
| View and manage every report | `widget/reports_screen_test.dart`, `widget/admin_report_detail_test.dart`, `widget/dashboard_screen_test.dart`, `widget/dashboard_links_test.dart` |
| Locate a report by its geo-tag, read with the facility, location description and photos (the campus map on Work Order Reports, with the buildings pinned, since 2026-11-26) | `widget/map_view_test.dart`, `unit/map_view/report_map_data_test.dart` |
| See the classification and the system's priority | `unit/classification/keyword_classifier_test.dart`, `unit/classification/priority_scorer_test.dart`, `widget/admin_report_detail_test.dart` |
| Change priorities and assignments | `widget/admin_report_detail_test.dart` (the official priority); `reassign_work_order.test.sql`, `widget/work_order_detail_test.dart` (reassigning, 7.A) |
| Detect, review, merge or dismiss duplicates | `unit/classification/duplicate_detector_test.dart`, `unit/repositories/classification_review_test.dart`; `report_functions.test.sql` |
| Assign by specialization and workload | `widget/task_assignment_test.dart`; `work_order_functions.test.sql` |
| Monitor progress and update work-order statuses | `widget/work_orders_screen_test.dart`, `widget/work_order_detail_test.dart` (the board cannot skip the sign-off, 7.B); `work_order_functions.test.sql`, `accomplishment_functions.test.sql` |
| Accomplishment reports and maintenance summaries | `widget/analytics_screen_test.dart`, `unit/presentation/analytics_export_test.dart`, `unit/presentation/analytics_summary_test.dart`, `widget/analytics_inventory_test.dart` |
| Accounts, roles, permissions, notifications, inventory, QR codes | `widget/user_accounts_screen_test.dart`, `unit/repositories/user_accounts_test.dart`; `account_functions.test.sql`; `widget/admin_notifications_test.dart`, `admin_notifications.test.sql` (7.A); `widget/inventory_screen_test.dart`, `inventory_functions.test.sql`; `widget/facilities_screen_test.dart`, `facility_functions.test.sql` |
| Delete or archive from every console list, administrators only, refusing what something open depends on, audited (2026-11-08) | `console_delete_archive.test.sql`, `function_privileges.test.sql`; `widget/console_delete_test.dart`; `unit/repositories/supabase_contract_test.dart` |
| The console fits a phone, a tablet, a laptop and the design's width (2026-11-08) | `widget/responsive_console_test.dart` (every page at 360, 768, 1024 and 1440 px, no overflow); checked in Chrome at the same widths |
| Delete a material, keeping its history (2026-11-05) | `material_delete.test.sql` (refused while open work counts on it; nothing new happens to it; its code is free), `unit/repositories/inventory_deleted_test.dart`, `widget/inventory_screen_test.dart` |
| Priority weights and duplicate rules (configurable, flagged) | `widget/settings_screen_test.dart`; `feedback_notification_config.test.sql` (the database refuses what the console would) |

### Maintenance personnel (mobile)

| Requirement | Tests |
|---|---|
| Log in | `unit/routing/route_guard_test.dart` (one sign-in page for the phone; a technician's role opens the personnel app), `widget/personnel_app_test.dart` |
| Notified of work and tasks assigned | `work_order_functions.test.sql`, `task_functions.test.sql`, `reassign_work_order.test.sql`; `widget/work_order_detail_test.dart` |
| See assigned work orders and the day's tasks | `widget/personnel_app_test.dart`, `unit/personnel/task_day_test.dart` |
| Scan a QR code to reach a room or asset and its work | `unit/qr_codes/scan_resolver_test.dart`, `widget/personnel_app_test.dart` |
| Update task and work-order status | `unit/repositories/personnel_work_test.dart`; `task_functions.test.sql`, `work_order_functions.test.sql` |
| Completion notes and photos | `widget/personnel_app_test.dart`; `accomplishment_functions.test.sql`; e2e flow 3 |
| Request and monitor materials | `widget/material_requests_test.dart`; `material_functions.test.sql` |
| See accomplishment reports | `widget/personnel_app_test.dart` (the filed report and where its review stands, 7.B) |
| Scan materials to record their use | `widget/personnel_app_test.dart`; `material_functions.test.sql` |

### Across the system (§1.5 core functionalities, non-functional requirements)

| Requirement | Tests |
|---|---|
| Stock deducted only after the accomplishment report, and only through the ledger | `stock_ledger.test.sql`, `accomplishment_functions.test.sql`, `unit/repositories/inventory_management_test.dart`; e2e flow 3 |
| Tool borrowing, return, condition and accountability | `tool_functions.test.sql`, `widget/personnel_app_test.dart`, `widget/inventory_screen_test.dart` |
| Tool Check-Out and Check-In wait for the technician's scan (2026-11-16, §41): the brief's eight scenarios (checkout confirmed; return confirmed; wrong QR refused; another technician refused; unconfirmed stays pending; overdue; cancel releases the tool; history kept), validation, notices, the sweep | `tool_requests.test.sql` (43), `tool_functions.test.sql`; `unit/models/tool_request_test.dart`, `unit/repositories/inventory_management_test.dart` (requests), `unit/repositories/personnel_work_test.dart`, `unit/repositories/supabase_contract_test.dart`; `widget/inventory_screen_test.dart` (check out and check in), `widget/personnel_app_test.dart` (tool requests from GSU) |
| A saved change shows without a reload, and a review keeps what the requestor chose (2026-11-16, §42): the brief's ten scenarios (a status change shows at once; a classification is saved; the official priority changes and the requestor's stays; a requestor files with a type and an urgency; an administrator changes both; both stay in the page and the audit trail; two administrators do not overwrite each other; a network failure is reported and the page keeps its data; saved changes survive a reload; the console and the phone agree), the live channel closed and reopened, sign-out and sign-in | `unit/core/live_sync_test.dart`, `unit/core/live_wiring_test.dart`, `unit/repositories/live_views_test.dart`, `unit/repositories/classification_review_test.dart`, `unit/models/model_validation_test.dart`, `unit/repositories/supabase_contract_test.dart`; `widget/admin_report_detail_test.dart`, `widget/report_detail_test.dart`; `report_review_trail.test.sql` (29); against the local stack, `e2e/live_views_e2e_test.dart` |
| Deactivating an account or changing its role signs it out everywhere; Create Account checked; departments from a list (2026-11-17, §43): the brief's twelve scenarios (a faculty, staff or maintenance account deactivated while signed in is signed out, with the notice; a role change ends every session; a deactivated account cannot sign in; a new sign-in after a role change has the new role; invalid email, mobile number and password refused; the password requirements tick off as typed; the eye on the sign-in and Create Account password fields; the department list is the database's, active ones only; the chosen department is saved and shown; the console and the phone apps behave alike, one code base) | `account_sessions.test.sql` (45), `account_functions.test.sql`; `unit/core/account_validation_test.dart`, `unit/core/inactivity_monitor_test.dart`, `unit/core/supabase_error_mapper_test.dart`, `unit/presentation/sign_up_controller_test.dart`, `unit/repositories/supabase_contract_test.dart`; `widget/account_session_end_test.dart`, `widget/requestor_auth_test.dart`, `widget/user_accounts_screen_test.dart`, `widget/departments_settings_test.dart`, `widget/auth_fit_test.dart`; against the local stack, `e2e/account_sessions_e2e_test.dart` (written, not yet run: Docker was unavailable) |
| Create Account password rules and terms (2026-11-25, §44): shorter than 8, longer than 12, no uppercase, no lowercase, no number, no special character, a space, a valid password; Confirm Password mismatch; the eye; the counter; the requirements live on entering the field; terms required; a valid form creates the account | `unit/core/account_validation_test.dart`, `unit/core/starter_password_test.dart`, `unit/presentation/sign_up_controller_test.dart`; `widget/requestor_auth_test.dart`, `widget/auth_fit_test.dart` |
| A navigation button pressed again reads its page again (2026-11-25, §45): each console module and phone tab pressed on its own page; from a details page back to the module's page; another module without a refresh; repeated presses as one refresh; a failed refresh says so and keeps the page; refreshed data is the database's (every live query read again); unsaved work asks before leaving, Stay keeps it | `widget/nav_reselect_test.dart`, `unit/core/live_sync_test.dart`, `unit/presentation/page_refresh_test.dart` |
| The adviser's consultation (2026-11-26, §46): Start review shows Under Review at once (console and phone); Approve waits for the confirmed type and priority; an approved report is assigned on its own page to its trade only (Table 3.3), with availability and current work, notifying the technician and the requestor, or rescheduled with a required reason and date the requestor sees; Task Assignment filters the same way | `report_flow_buildings_roles.test.sql`; `widget/report_flow_test.dart`, `widget/task_assignment_test.dart`, `widget/admin_report_detail_test.dart`, `widget/my_report_review_and_reschedule_test.dart`, `unit/presentation/report_flow_rules_test.dart` |
| The map on Work Order Reports, zoomed and panned, with the buildings' pins; `/admin/map` redirects; buildings and rooms (name, floor, pin) kept from the Facilities page and read by the report form and the map | `report_flow_buildings_roles.test.sql`, `facility_functions.test.sql`; `widget/map_view_test.dart`, `widget/facilities_screen_test.dart`, `unit/core/app_router_test.dart`, `unit/presentation/report_flow_rules_test.dart` |
| Signing up as Faculty or Utility, no department; the administrator reads it and approves a Utility account with its trade; no Delete account | `report_flow_buildings_roles.test.sql`, `account_sessions.test.sql`, `console_delete_archive.test.sql`; `widget/requestor_auth_test.dart`, `widget/console_delete_test.dart`, `unit/presentation/sign_up_controller_test.dart`, `unit/repositories/supabase_contract_test.dart` |
| The follow-up of 2026-11-26 (§47): the buildings migration verified on the local stack, a database without it said plainly; the damage type starts as the reporter's choice, Approve not held up by it, the change recorded; Possible duplicates compact; Schedule on the report page, Reschedule and Reassign staff (trade only) with required reasons on the work order; no weekend or holiday as a scheduling date, in every picker and on the database; holidays kept in Settings; work orders by priority with live filters and a debounced search; Faculty and Utility labels | `scheduling_holidays.test.sql`, `reassign_work_order.test.sql`, `report_flow_buildings_roles.test.sql`, `facility_functions.test.sql`; `unit/presentation/scheduling_rules_test.dart`, `widget/scheduling_widgets_test.dart`, `widget/report_flow_test.dart`, `widget/admin_report_detail_test.dart`, `widget/work_order_detail_test.dart`, `widget/work_orders_screen_test.dart`, `widget/user_accounts_screen_test.dart`, `unit/repositories/supabase_contract_test.dart` |
| The faculty app's bar and header (2026-11-26, §48): Home, Reports, +, Notifications, Profile, every label whole at 320 to 430 px and on a tablet (both phone apps); the Notifications tab counts every unread notice, live, and opening it reads none; Help in place of the bell, its four sections, Back; the maintenance header keeps its bell; Home without the two tiles and View All, and no gap; from a page opened with `push` (a recent report, a work order, Help, a console page), every tab and sidebar item goes to its page, and a report opened on Home lights Reports | `widget/nav_reselect_test.dart`, `widget/alerts_test.dart`, `widget/requestor_app_test.dart`, `widget/personnel_app_test.dart`, `widget/responsive_phone_test.dart` |
| Numbered badges on every navigation item, cleared as its section opens; the bell keeps the whole list; Work Order Reports by priority then oldest first | `widget/nav_badges_test.dart`, `widget/alerts_test.dart`, `widget/admin_shell_test.dart`, `widget/reports_screen_test.dart`, `unit/presentation/report_flow_rules_test.dart` |
| A technician’s request for a tool on the first line of the Tools tab, confirmed, or declined with a reason they read; a return not received yet; Back from repair on the line (2026-12-16, §74) | `decline_tool_requests.test.sql`, `custodian_confirms_tools.test.sql`; `widget/inventory_screen_test.dart`, `widget/personnel_app_test.dart`, `unit/repositories/inventory_management_test.dart`, `unit/models/tool_request_test.dart` |
| The system check (2026-12-16, §76): "Is it fixed?" only for a repair waiting for that faculty's answer; nobody on leave assigned; open work before finished; the whole row and its ⋮ on a laptop; whole work order numbers on the board; numbers, not raw ids, in the logs; one number, one reason and one profile detail each; a scanned room lists the technician's open work apart from their finished work (2026-12-18) | `widget/reports_table_test.dart`, `widget/task_assignment_test.dart`, `widget/work_orders_screen_test.dart`, `widget/requestor_app_test.dart`, `widget/report_detail_test.dart`, `widget/profile_test.dart`, `features/damage_reports/mobile_report_overview_test.dart`, `unit/presentation/audit_words_test.dart`, `unit/presentation/report_timeline_test.dart`, `widget/personnel_app_test.dart` |
| The second check (2026-12-19, §77): "Report submitted" names the database's number; the submission, the building and "Awaiting administrative review" said once; Recent activity worded as the Report log; trades by name, each once; the wheel scrolls the page over the map; Discard changes greyed when there is nothing to discard; Export Report without CSV; nobody on leave given work, by the database too; work order numbers only once read (the faculty app shows the report's); a tool to confirm shown under any filter; Mark complete says GSU signs off first; rating words whole on a phone; a report's statuses in words in the history; the Location card names the building once; a notice read out with one full stop per sentence | `widget/submit_report_screen_test.dart`, `unit/presentation/scheduling_rules_test.dart`, `unit/map_view/report_map_data_test.dart`, `widget/dashboard_controls_test.dart`, `widget/console_delete_test.dart`, `widget/admin_report_detail_test.dart`, `widget/reports_table_test.dart`, `widget/settings_screen_test.dart`, `widget/dashboard_work_order_report_test.dart`, `unit/presentation/report_export_files_test.dart`, `widget/inventory_screen_test.dart`, `widget/rate_service_test.dart`, `widget/report_detail_test.dart`, `widget/personnel_app_test.dart`, `unit/presentation/audit_words_test.dart`, `widget/alerts_test.dart`; `no_work_on_leave.test.sql` |
| Notifications close to real time and sessions (2026-12-20, §78): a new channel when the app is back after a while away; notices read every 5 seconds while the channel is down; an app opened past the limit goes straight to the sign-in page, never showing the page it was left on; the sign-in page shows the moment a session ends, signing out behind it; a sign-in pressed meanwhile waits | `unit/core/live_sync_test.dart`, `unit/core/inactivity_monitor_test.dart`, `unit/presentation/auth_controller_test.dart`, `widget/session_expiry_test.dart` |
| The console's sign-in page is for the Administrator only (2026-12-20, §79): a faculty or Utility account is signed straight back out with a line saying where to sign in, never taken as signed in (even when the auth-state event comes late), and with no welcome pop-up; the phone apps' page admits any role | `unit/core/firebase_auth_service_test.dart`, `widget/admin_login_screen_test.dart` |
| Leftovers from the practice run (2026-12-22, §80): the requestor's rating on the console's report page; a task left unticked on submitted or signed-off work reads "Not ticked off", not In progress or Overdue; the note to the technician fixed once the work is completed; another administrator's review replacing unsaved ratings says so, one's own save does not; the dashboard's recent activity live; the session warning fits a narrow screen; the technician told when GSU confirms a tool hand-over; the demo data loads again with someone on leave; the weekly summary test holds on a seeded database; end-to-end flow 3 records the diagnosis and the "Is it fixed?" answer | `widget/admin_report_detail_test.dart`, `widget/work_order_detail_test.dart`, `widget/personnel_app_test.dart`, `widget/session_expiry_test.dart`, `unit/presentation/page_refresh_test.dart`; `tool_handover_notice.test.sql`, `weekly_summary.test.sql`; `e2e/supabase_flows_test.dart` |
| The requestor's report page says more about the work (2026-12-22, §81): five stages, the one under way ringed; who made each step (you, GSU never by name, the technician by name, GSUhub), filled from the account whatever the writer says; the planned day while the work is to be done; what the technician did, above "Is it fixed?"; "Waiting for materials" and "Materials ready" on the timeline, never the amounts; only someone who may read the report gets any of it | `report_timeline_details.test.sql`; `unit/presentation/report_timeline_test.dart`, `unit/core/row_record_test.dart`, `widget/report_detail_test.dart`, `unit/repositories/supabase_contract_test.dart` |
| Automatic low-stock alerts | `widget/inventory_screen_test.dart` (on screen); `admin_notifications.test.sql` (the notice) |
| Security: authentication and role-based access | `permission_matrix.test.sql` (every role, every table), `function_privileges.test.sql`, `storage_policies.test.sql`, the token exchange's tests, `unit/routing/route_guard_test.dart` |
| Security: a session ends after 15 minutes of inactivity, warned at 13, enforced by the database (2026-11-14; 15 minutes from 2026-11-15) | `session_inactivity.test.sql`, the token exchange's `auth_time` tests, `unit/core/inactivity_monitor_test.dart`, `unit/core/session_backend_test.dart`, `widget/session_expiry_test.dart` (phone and console) |
| The logo at launch, skeletons while content loads, press feedback on the phone, transitions under reduced motion, the sign-in page's entrance (2026-11-15) | `widget/launch_splash_test.dart`, `widget/skeleton_test.dart`, `widget/press_scale_test.dart`, `widget/reduced_motion_transitions_test.dart`; `widget/admin_login_screen_test.dart`, `widget/app_viewport_test.dart` (the sign-in page still passes through its animated card) |
| Auditability | the audit assertions in every `*_functions.test.sql` |
| Reliability: a refused change leaves nothing half-done | the refusal tests in `report_functions.test.sql` and `accomplishment_functions.test.sql` (a refused call changes nothing; a repeated one deducts nothing twice); `stock_ledger.test.sql` (the ledger and the audit trail cannot be edited) |
| Portability: Android 8.0 and up | `minSdk 26` (`android/app/build.gradle.kts`); a phone test is the team's (below) |

## What cannot be proven here

- **Push to a phone with the app fully closed** needs a server to send it:
  Cloud Functions, on the Blaze plan. Not built, by the brief's rule
  against workarounds for Blaze-only features. The Alerts tab and its
  badge update live, and the app shows a notification itself while it
  is open or recently in the background.
- **A real phone**: the camera, GPS, QR scanning and notifications on an
  Android 8.0+ device. The APK builds (`scripts/build_apk.ps1`); trying
  it on phones is the team's.
- **Real users**: below.

## Usability testing (the team's)

Run each task with two or three people per role, on the deployed console
and an installed APK. Note whether they finish it unaided, how long it
takes, and where they hesitate. Then have them rate the system on the
characteristics the manuscript evaluates (ISO/IEC 25010: functional
suitability, performance efficiency, usability, reliability, security,
compatibility, maintainability, portability). The manuscript names the
characteristics but not a questionnaire; preparing one, and having the
adviser approve it, is the team's.

**Faculty and staff**

1. Sign up, then sign in once an administrator has approved the account.
2. Report a damaged item: a photo, the room by scanning its QR label, a
   description, and the urgency.
3. Find the report again and say what is happening to it now.
4. When the work is done, rate it.

**Maintenance personnel**

1. Sign in and say what today's tasks are.
2. Start a work order, tick off a task with a proof photo.
3. Scan a material's label and record using two of them.
4. Borrow a tool by scanning it, and wait for GSU to confirm before
   taking it; then return it. Collect a tool GSU checked out to you
   (Materials & Tools → the tool’s ⋮ → **Collect by scanning**), then
   return it when asked (**Return by scanning**); scan the wrong tool
   once and read the refusal.
5. Submit the accomplishment report with notes and photos.

**Administrator**

1. Find the newest report, review it (damage type, the four ratings,
   the official priority) and approve it.
2. Assign it to the right technician; later, hand it to another one.
3. From the notifications, open the work waiting for sign-off, and sign
   it off or send it back.
4. Record a delivery for a material that is low, and print its label.
5. On the Tools tab, a technician’s request is on the first line:
   **Confirm checkout** for one, and the **×** for another, with a
   reason. **Check out** a tool to a technician: it shows Reserved and
   waits until they scan it. Later **Check in** asks for it back. Then
   find which tools are **Not yet returned**, and for which work order.
6. Approve a pending sign-up.
7. From the dashboard, open **Export Report** and print this month's
   aircon maintenance.

Findings go to the issue list; the GUI pass (after Objective 7) takes the
look-and-feel ones.
