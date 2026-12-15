# GSUhub Code Guide

Where each part of GSUhub is implemented. Use it to find the code behind
any feature, screen or rule. Every path is a link: in VS Code, Ctrl+click
opens the file.

GSUhub is one Flutter codebase that builds three apps:

| App | Used by | Runs on | Its pages start with | Its frame (layout) |
|---|---|---|---|---|
| Admin console | GSU administrators | Web browser | `/admin/` | [`lib/shells/admin/`](lib/shells/admin/) |
| Faculty and staff app | Faculty and staff who report damage | Android | `/staff/` | [`lib/shells/requestor/`](lib/shells/requestor/) |
| Maintenance app | GSU maintenance personnel | Android | `/personnel/` | [`lib/shells/personnel/`](lib/shells/personnel/) |

The two phone apps are one APK. The account's role decides which app
opens after sign-in.

---

## How every feature is built

Each feature folder in [`lib/features/`](lib/features/) follows the same
path from screen to database:

```
Screen                lib/features/<feature>/presentation/      what the user sees and taps
  │ calls
Controller/provider   lib/features/<feature>/presentation/      holds the state, checks the input
  │ calls
Repository            lib/features/<feature>/data/repositories/<name>_repository_impl.dart
  │ calls a database function, or reads a table
Database              supabase/migrations/                      tables, access rules, one function per write
  ✓ checked by        supabase/tests/                           a test file per group of functions
```

- **Screens never talk to the database directly.** They go through a
  repository, so the database could be swapped without touching a screen.
  The rule is stated in
  [`docs/architecture_decisions.md`](docs/architecture_decisions.md)
  ("Shared Backend Contract").
- **Every change to the data is a database function.** It checks who is
  asking and whether the change is allowed, so the same rules hold for the
  web and both phone apps.
- Inside a feature: `data/models/` holds the record types (one per table),
  `data/repositories/` holds the contract (`*_repository.dart`) and its
  Supabase implementation (`*_repository_impl.dart`), `domain/` holds pure
  logic with no screen and no database (for example the keyword
  classifier), and `presentation/` holds screens, dialogs and their
  controllers.

---

## Quick reference

| System feature | Folder | Start here |
|---|---|---|
| Login, sign-up and access control | [`lib/features/auth/`](lib/features/auth/) | [`admin_login_screen.dart`](lib/features/auth/presentation/admin_login_screen.dart), [`mobile_login_screen.dart`](lib/features/auth/presentation/mobile_login_screen.dart) |
| Dashboard | [`lib/features/dashboard/`](lib/features/dashboard/) | [`dashboard_screen.dart`](lib/features/dashboard/presentation/dashboard_screen.dart) |
| Analytics and data export | [`lib/features/analytics/`](lib/features/analytics/) | [`analytics_screen.dart`](lib/features/analytics/presentation/analytics_screen.dart) |
| User management | [`lib/features/user_management/`](lib/features/user_management/) | [`user_accounts_screen.dart`](lib/features/user_management/presentation/user_accounts_screen.dart) |
| Facility and asset (equipment) management | [`lib/features/facilities/`](lib/features/facilities/) | [`facilities_screen.dart`](lib/features/facilities/presentation/facilities_screen.dart) |
| Damage reporting | [`lib/features/damage_reports/`](lib/features/damage_reports/) | [`submit_report_screen.dart`](lib/features/damage_reports/presentation/submission/submit_report_screen.dart), [`reports_screen.dart`](lib/features/damage_reports/presentation/reports_screen.dart) |
| Classification, priority and duplicates | [`lib/features/classification/`](lib/features/classification/) | [`keyword_classifier.dart`](lib/features/classification/domain/keyword_classifier.dart), [`priority_scorer.dart`](lib/features/classification/domain/priority_scorer.dart) |
| Maintenance management (work orders) | [`lib/features/work_orders/`](lib/features/work_orders/) | [`work_orders_screen.dart`](lib/features/work_orders/presentation/work_orders_screen.dart) |
| Daily tasks | [`lib/features/tasks/`](lib/features/tasks/) | [`personnel_tasks_screen.dart`](lib/features/tasks/presentation/personnel_tasks_screen.dart) |
| Accomplishment reports and materials used | [`lib/features/accomplishment/`](lib/features/accomplishment/) | [`material_sheets.dart`](lib/features/accomplishment/presentation/material_sheets.dart) |
| Inventory (materials and stock) | [`lib/features/inventory/`](lib/features/inventory/) | [`inventory_screen.dart`](lib/features/inventory/presentation/inventory_screen.dart) |
| Tools management | [`lib/features/tools/`](lib/features/tools/) | [`tools_section.dart`](lib/features/tools/presentation/tools_section.dart) |
| QR codes (generating and scanning) | [`lib/features/qr_codes/`](lib/features/qr_codes/) | [`qr_label_actions.dart`](lib/features/qr_codes/presentation/qr_label_actions.dart), [`qr_scanner_screen.dart`](lib/features/qr_codes/presentation/qr_scanner_screen.dart) |
| Campus map (on Work Order Reports) and geo-tagging | [`lib/features/map_view/`](lib/features/map_view/) | [`report_map_panel.dart`](lib/features/map_view/presentation/report_map_panel.dart) |
| Notifications | [`lib/features/notifications/`](lib/features/notifications/) | [`admin_notifications_screen.dart`](lib/features/notifications/presentation/admin_notifications_screen.dart), [`mobile_alerts_screen.dart`](lib/features/notifications/presentation/mobile_alerts_screen.dart) |
| Feedback and ratings | [`lib/features/feedback/`](lib/features/feedback/) | [`rate_service_screen.dart`](lib/features/feedback/presentation/rate_service_screen.dart) |
| Help for faculty and staff | [`lib/features/help/`](lib/features/help/) | [`requestor_help_screen.dart`](lib/features/help/presentation/requestor_help_screen.dart) |
| Settings | [`lib/features/settings/`](lib/features/settings/) | [`settings_screen.dart`](lib/features/settings/presentation/settings_screen.dart) (console), [`requestor_settings_screen.dart`](lib/features/settings/presentation/requestor_settings_screen.dart) (faculty app tab) |
| Audit trail | [`lib/features/audit/`](lib/features/audit/) | [`audit_log_repository_impl.dart`](lib/features/audit/data/repositories/audit_log_repository_impl.dart) |
| Shared components | [`lib/core/widgets/`](lib/core/widgets/) | see [Shared code](#shared-code) |
| Layouts (sidebar, header, bottom bars) | [`lib/shells/`](lib/shells/) | [`admin_shell.dart`](lib/shells/admin/admin_shell.dart) |
| Every page's URL | [`lib/core/routing/`](lib/core/routing/) | [`app_router.dart`](lib/core/routing/app_router.dart) |
| Database and API | [`supabase/`](supabase/), [`lib/core/data/`](lib/core/data/), [`lib/core/services/`](lib/core/services/) | see [Database and API](#database-and-api) |

---

## Feature by feature

### Login, sign-up and access control

| What | Where |
|---|---|
| Admin login page | [`lib/features/auth/presentation/admin_login_screen.dart`](lib/features/auth/presentation/admin_login_screen.dart) |
| Phone sign-in (faculty, staff and maintenance personnel) | [`lib/features/auth/presentation/mobile_login_screen.dart`](lib/features/auth/presentation/mobile_login_screen.dart) |
| Faculty and staff sign-up (waits for approval) | [`requestor_sign_up_screen.dart`](lib/features/auth/presentation/requestor_sign_up_screen.dart), [`sign_up_controller.dart`](lib/features/auth/presentation/sign_up_controller.dart) |
| Sign-in logic and form state | [`lib/features/auth/presentation/auth_controller.dart`](lib/features/auth/presentation/auth_controller.dart) |
| Firebase Authentication (email and password) | [`lib/core/services/firebase/firebase_auth_service.dart`](lib/core/services/firebase/firebase_auth_service.dart), contract [`auth_service.dart`](lib/core/services/auth_service.dart) |
| Trading the Firebase sign-in for a database token | [`supabase/functions/firebase-token-exchange/handler.ts`](supabase/functions/firebase-token-exchange/handler.ts), [`lib/core/services/supabase/supabase_session.dart`](lib/core/services/supabase/supabase_session.dart) |
| Who may open which page (role-based access) | [`lib/core/routing/route_guards.dart`](lib/core/routing/route_guards.dart) |
| Who may read and change what in the database | [`20261016130001_access_helpers.sql`](supabase/migrations/20261016130001_access_helpers.sql), [`20261016130005_row_level_security.sql`](supabase/migrations/20261016130005_row_level_security.sql); tested in [`permission_matrix.test.sql`](supabase/tests/permission_matrix.test.sql) |
| Administrator creates accounts for others | [`firebase_account_provisioning_service.dart`](lib/core/services/firebase/firebase_account_provisioning_service.dart), database `create_account` in [`20261016145429_account_functions.sql`](supabase/migrations/20261016145429_account_functions.sql) |
| Logout (asks first) | [`lib/core/widgets/sign_out_dialog.dart`](lib/core/widgets/sign_out_dialog.dart); console menu [`admin_profile_menu.dart`](lib/shells/admin/widgets/admin_profile_menu.dart); phones [`phone_sign_out.dart`](lib/features/auth/presentation/phone_sign_out.dart), from the faculty app's Settings and the Utility app's Profile |
| Session timeout: 15 minutes without activity, warned at 13 with a countdown, then signed out (web and mobile) | [`lib/core/session/`](lib/core/session/): [`session_watch.dart`](lib/core/session/session_watch.dart), [`inactivity_monitor.dart`](lib/core/session/inactivity_monitor.dart), [`session_warning_overlay.dart`](lib/core/session/session_warning_overlay.dart); the numbers in [`session_policy.dart`](lib/core/config/session_policy.dart) |
| The database ending an idle session (what makes the timeout real) | [`20261114140451_session_inactivity.sql`](supabase/migrations/20261114140451_session_inactivity.sql) (`app.user_activity`, `touch_session`, `PT401`); the sign-in time in the token, [`handler.ts`](supabase/functions/firebase-token-exchange/handler.ts); tested in [`session_inactivity.test.sql`](supabase/tests/session_inactivity.test.sql) |

### Dashboards and analytics

| What | Where |
|---|---|
| Admin dashboard (Total card, a count for every status, closed out, recent reports, overdue, workload, category and priority charts, activity); which reports every count reads: `DashboardScope` | [`dashboard_screen.dart`](lib/features/dashboard/presentation/dashboard_screen.dart), [`dashboard_providers.dart`](lib/features/dashboard/presentation/dashboard_providers.dart), [`widgets/`](lib/features/dashboard/presentation/widgets/) |
| Edit dashboard (hide, show, reorder, reset; saved per administrator) and open reports by building | [`dashboard_layout.dart`](lib/features/dashboard/presentation/dashboard_layout.dart), [`dashboard_edit_panel.dart`](lib/features/dashboard/presentation/dashboard_edit_panel.dart); `buildingLoadsProvider` in [`dashboard_providers.dart`](lib/features/dashboard/presentation/dashboard_providers.dart) |
| Faculty and staff home | [`requestor_home_screen.dart`](lib/features/dashboard/presentation/requestor_home_screen.dart) |
| Maintenance personnel home | [`personnel_home_screen.dart`](lib/features/dashboard/presentation/personnel_home_screen.dart) |
| Analytics page | [`analytics_screen.dart`](lib/features/analytics/presentation/analytics_screen.dart), charts in [`widgets/`](lib/features/analytics/presentation/widgets/) |
| Export Report (dashboard and Inventory): the window, its export menu, and the PDF, Excel, Word and CSV files | [`report_window.dart`](lib/features/reports/presentation/report_window.dart), [`report_export_menu.dart`](lib/features/reports/presentation/report_export_menu.dart), [`report_format.dart`](lib/features/reports/presentation/report_format.dart), [`printable_report_sheets.dart`](lib/features/reports/presentation/printable_report_sheets.dart), [`printable_report_docx.dart`](lib/features/reports/presentation/printable_report_docx.dart) |
| What each report says: work orders (by service and category, carried over), tool usage, materials | [`work_order_report.dart`](lib/features/dashboard/presentation/work_order_report.dart), [`service_groups.dart`](lib/core/constants/service_groups.dart), [`tool_usage_report.dart`](lib/features/reports/presentation/tool_usage_report.dart), [`materials_usage_report.dart`](lib/features/reports/presentation/materials_usage_report.dart), [`report_providers.dart`](lib/features/reports/presentation/report_providers.dart) |
| Export Data (CSV) | [`analytics_export.dart`](lib/features/analytics/presentation/analytics_export.dart) |
| Most used materials | [`inventory_usage.dart`](lib/features/analytics/presentation/inventory_usage.dart), [`widgets/inventory_section.dart`](lib/features/analytics/presentation/widgets/inventory_section.dart) |

### User management and profiles

| What | Where |
|---|---|
| User Accounts page (approve sign-ups as Faculty or Utility, roles, activate, deactivate; no delete since 2026-11-26) | [`user_accounts_screen.dart`](lib/features/user_management/presentation/user_accounts_screen.dart), [`widgets/account_dialogs.dart`](lib/features/user_management/presentation/widgets/account_dialogs.dart), [`account_controller.dart`](lib/features/user_management/presentation/account_controller.dart) |
| Maintenance Personnel directory | [`personnel_screen.dart`](lib/features/user_management/presentation/personnel_screen.dart) |
| My Profile (console), Profile from the faculty header's avatar, Profile tab (Utility) | [`admin_profile_screen.dart`](lib/features/user_management/presentation/admin_profile_screen.dart), [`mobile_profile_screen.dart`](lib/features/user_management/presentation/mobile_profile_screen.dart), [`widgets/profile_cards.dart`](lib/features/user_management/presentation/widgets/profile_cards.dart) |
| The account record | [`data/models/app_user.dart`](lib/features/user_management/data/models/app_user.dart), [`data/repositories/user_repository_impl.dart`](lib/features/user_management/data/repositories/user_repository_impl.dart) |
| Departments and faculties: the list, and Settings → Departments | [`data/models/department.dart`](lib/features/user_management/data/models/department.dart), [`data/repositories/department_repository_impl.dart`](lib/features/user_management/data/repositories/department_repository_impl.dart), [`department_providers.dart`](lib/features/user_management/presentation/department_providers.dart), [`departments_settings_section.dart`](lib/features/user_management/presentation/departments_settings_section.dart) |
| Signing out a deactivated account or one whose role changed, with the notice | [`lib/core/session/session_watch.dart`](lib/core/session/session_watch.dart) (`checkAccount`), [`lib/core/config/session_policy.dart`](lib/core/config/session_policy.dart) (`SessionEndReason`, the messages) |
| Account field checks and the password policy | [`lib/core/utils/account_validation.dart`](lib/core/utils/account_validation.dart) |
| Database | `create_account`, `register_self`, `set_account_status`, `update_account` in [`20261016145429_account_functions.sql`](supabase/migrations/20261016145429_account_functions.sql); the role chosen at sign-up and the trade on approval in [`20261126101500_report_flow_buildings_and_roles.sql`](supabase/migrations/20261126101500_report_flow_buildings_and_roles.sql) (which also drops `delete_account`) |

### Facilities and equipment (assets)

Rooms are facilities; equipment installed in a room is an asset. Both
live in one feature.

| What | Where |
|---|---|
| Facilities & Equipment page (buildings with their pins, rooms on a floor, equipment, labels, delete) | [`lib/features/facilities/presentation/facilities_screen.dart`](lib/features/facilities/presentation/facilities_screen.dart) |
| Building and room lists for the report form; the buildings for the map; where the pin picker opens | [`facility_directory.dart`](lib/features/facilities/presentation/facility_directory.dart) |
| The records | [`building.dart`](lib/features/facilities/data/models/building.dart), [`facility.dart`](lib/features/facilities/data/models/facility.dart), [`asset.dart`](lib/features/facilities/data/models/asset.dart), [`facility_repository_impl.dart`](lib/features/facilities/data/repositories/facility_repository_impl.dart) |
| Database | [`20261016145439_facility_functions.sql`](supabase/migrations/20261016145439_facility_functions.sql); buildings, and a room's building and floor, in [`20261126101500_report_flow_buildings_and_roles.sql`](supabase/migrations/20261126101500_report_flow_buildings_and_roles.sql); `delete_facility`, `delete_asset` in [`20261108141827_console_delete_and_archive.sql`](supabase/migrations/20261108141827_console_delete_and_archive.sql) |

### Damage reporting

| What | Where |
|---|---|
| Report form (faculty and staff app), in three steps: photo, details, location | [`submission/submit_report_screen.dart`](lib/features/damage_reports/presentation/submission/submit_report_screen.dart), [`submission/report_form_controller.dart`](lib/features/damage_reports/presentation/submission/report_form_controller.dart) |
| Building, room and GPS on the form | [`submission/widgets/location_card.dart`](lib/features/damage_reports/presentation/submission/widgets/location_card.dart), the rooms by floor with a search [`room_picker_sheet.dart`](lib/features/damage_reports/presentation/submission/widgets/room_picker_sheet.dart), [`room_floor.dart`](lib/features/facilities/presentation/room_floor.dart) |
| Common problems to tap, and the check that a title says the problem | [`common_problems.dart`](lib/features/damage_reports/presentation/submission/common_problems.dart), [`common_problem_chips.dart`](lib/features/damage_reports/presentation/submission/widgets/common_problem_chips.dart) |
| Photo evidence: the in-app camera step (shutter, gallery, Next) | [`submission/widgets/camera_step.dart`](lib/features/damage_reports/presentation/submission/widgets/camera_step.dart), [`lib/core/services/camera_service.dart`](lib/core/services/camera_service.dart) and [`device/camera_plugin_service.dart`](lib/core/services/device/camera_plugin_service.dart); upload in [`supabase_storage_service.dart`](lib/core/services/supabase/supabase_storage_service.dart) |
| Feed (reports under way), History (finished ones) and live tracking (faculty and staff) | [`my_reports/my_reports_screen.dart`](lib/features/damage_reports/presentation/my_reports/my_reports_screen.dart), [`my_reports/report_history_screen.dart`](lib/features/damage_reports/presentation/my_reports/report_history_screen.dart), `isFinishedReport` in [`my_reports/my_reports_providers.dart`](lib/features/damage_reports/presentation/my_reports/my_reports_providers.dart), [`my_reports/my_report_detail_screen.dart`](lib/features/damage_reports/presentation/my_reports/my_report_detail_screen.dart), [`my_reports/report_timeline.dart`](lib/features/damage_reports/presentation/my_reports/report_timeline.dart) |
| Work Order Reports page, Damage Reports until 2026-12-16 (admin list by priority, filters, archive, the campus map) — the same order as Work Order Management: [`core/utils/priority_order.dart`](lib/core/utils/priority_order.dart) | [`reports_screen.dart`](lib/features/damage_reports/presentation/reports_screen.dart), [`widgets/report_filter_bar.dart`](lib/features/damage_reports/presentation/widgets/report_filter_bar.dart), [`widgets/report_archive.dart`](lib/features/damage_reports/presentation/widgets/report_archive.dart) |
| The table's photo column, saved filters and chosen columns, kept per administrator in the database | [`widgets/report_table_tools.dart`](lib/features/damage_reports/presentation/widgets/report_table_tools.dart), [`report_columns.dart`](lib/features/damage_reports/presentation/report_columns.dart); preferences in [`lib/features/preferences/`](lib/features/preferences/) and [`20261202110000_admin_preferences_and_saved_filters.sql`](supabase/migrations/20261202110000_admin_preferences_and_saved_filters.sql) |
| One report in the console, start to finish (review, approve, reject, then assign or reschedule) | [`report_detail_screen.dart`](lib/features/damage_reports/presentation/report_detail_screen.dart), [`report_review_controller.dart`](lib/features/damage_reports/presentation/report_review_controller.dart), [`widgets/report_assignment_section.dart`](lib/features/damage_reports/presentation/widgets/report_assignment_section.dart), the reject reasons [`reject_dialog.dart`](lib/features/damage_reports/presentation/widgets/reject_dialog.dart) |
| The report record and its status steps | [`damage_report.dart`](lib/features/damage_reports/data/models/damage_report.dart), [`status_change.dart`](lib/features/damage_reports/data/models/status_change.dart), [`damage_report_repository_impl.dart`](lib/features/damage_reports/data/repositories/damage_report_repository_impl.dart) |
| The report lifecycle (Pending → Closed) | [`lib/core/enums/report_status.dart`](lib/core/enums/report_status.dart) |
| Database | `submit_report`, `transition_report`, `record_assessment`, `merge_duplicates`, `keep_separate` in [`20261016145448_report_functions.sql`](supabase/migrations/20261016145448_report_functions.sql); `set_report_archived` in [`20261108141827_console_delete_and_archive.sql`](supabase/migrations/20261108141827_console_delete_and_archive.sql) |

### Classification, priority and duplicates (rule-based)

| What | Where |
|---|---|
| Keyword classification (runs as a report is filed) | [`domain/keyword_classifier.dart`](lib/features/classification/domain/keyword_classifier.dart), called from [`report_form_controller.dart`](lib/features/damage_reports/presentation/submission/report_form_controller.dart) |
| Weighted priority score and its levels | [`domain/priority_scorer.dart`](lib/features/classification/domain/priority_scorer.dart) |
| Duplicate detection | [`domain/duplicate_detector.dart`](lib/features/classification/domain/duplicate_detector.dart), shown in [`possible_duplicates_card.dart`](lib/features/classification/presentation/possible_duplicates_card.dart) |
| Admin confirms the type, rates the four criteria, sets the official priority | [`report_assessment_panel.dart`](lib/features/classification/presentation/report_assessment_panel.dart) |
| The rules' saved settings | [`config_repository_impl.dart`](lib/features/classification/data/repositories/config_repository_impl.dart); database `update_config` in [`20261016145508_feedback_notification_config_functions.sql`](supabase/migrations/20261016145508_feedback_notification_config_functions.sql) and its checks in [`20261020111849_config_validation.sql`](supabase/migrations/20261020111849_config_validation.sql) |

### Maintenance management: assignment, work orders, tasks, accomplishment reports

| What | Where |
|---|---|
| Assigning a report to a technician of its trade (Table 3.3): shared by the report page and Task Assignment | [`widgets/personnel_assignment.dart`](lib/features/work_orders/presentation/widgets/personnel_assignment.dart) |
| Task Assignment (the queue of approved reports; optional since 2026-11-26) | [`task_assignment_screen.dart`](lib/features/work_orders/presentation/task_assignment_screen.dart), [`assignment_controller.dart`](lib/features/work_orders/presentation/assignment_controller.dart) |
| Work Order Management (table and Kanban board) | [`work_orders_screen.dart`](lib/features/work_orders/presentation/work_orders_screen.dart), [`widgets/kanban_board.dart`](lib/features/work_orders/presentation/widgets/kanban_board.dart), [`work_order_controller.dart`](lib/features/work_orders/presentation/work_order_controller.dart) |
| One work order in the console (tasks, Reschedule and Reassign staff with a reason, history, sign-off) | [`work_order_detail_screen.dart`](lib/features/work_orders/presentation/work_order_detail_screen.dart), [`work_order_detail_controller.dart`](lib/features/work_orders/presentation/work_order_detail_controller.dart) |
| The technician's work orders and one work order (start, tasks, accomplishment report) | [`personnel/my_work_orders_screen.dart`](lib/features/work_orders/presentation/personnel/my_work_orders_screen.dart), [`personnel/personnel_work_order_screen.dart`](lib/features/work_orders/presentation/personnel/personnel_work_order_screen.dart), [`personnel/personnel_work_controller.dart`](lib/features/work_orders/presentation/personnel/personnel_work_controller.dart), the next-step button and the completion checklist [`next_step.dart`](lib/features/work_orders/presentation/personnel/widgets/next_step.dart) |
| Daily tasks (Tasks tab, ticking a task with proof) | [`lib/features/tasks/presentation/personnel_tasks_screen.dart`](lib/features/tasks/presentation/personnel_tasks_screen.dart), [`widgets/task_tiles.dart`](lib/features/tasks/presentation/widgets/task_tiles.dart), [`domain/task_day.dart`](lib/features/tasks/domain/task_day.dart) |
| Accomplishment reports and materials used on a job | [`lib/features/accomplishment/`](lib/features/accomplishment/): [`material_sheets.dart`](lib/features/accomplishment/presentation/material_sheets.dart), [`personnel_materials_screen.dart`](lib/features/accomplishment/presentation/personnel_materials_screen.dart), [`accomplishment_report_repository_impl.dart`](lib/features/accomplishment/data/repositories/accomplishment_report_repository_impl.dart) |
| The work order lifecycle (Pending → Completed) | [`lib/core/enums/work_order_status.dart`](lib/core/enums/work_order_status.dart) |
| Database | `assign_work_order`, `set_work_order_status` in [`20261016145458_work_order_functions.sql`](supabase/migrations/20261016145458_work_order_functions.sql); [`20261020111843_reassign_work_order.sql`](supabase/migrations/20261020111843_reassign_work_order.sql); the sign-off rule in [`20261020111846_work_order_signoff.sql`](supabase/migrations/20261020111846_work_order_signoff.sql); tasks in [`20261017065945_task_functions.sql`](supabase/migrations/20261017065945_task_functions.sql); `submit_accomplishment`, `review_accomplishment` in [`20261017065951_accomplishment_functions.sql`](supabase/migrations/20261017065951_accomplishment_functions.sql) |

### Inventory (materials and stock)

| What | Where |
|---|---|
| Inventory Management page (stock cards, then the Materials, Requests and Tools tabs; `?tab=` opens one) | [`lib/features/inventory/presentation/inventory_screen.dart`](lib/features/inventory/presentation/inventory_screen.dart) |
| Material dialogs (add, edit, delivery, stock count, history, delete) | [`widgets/material_dialogs.dart`](lib/features/inventory/presentation/widgets/material_dialogs.dart) |
| Technicians' material requests and GSU's answers | [`personnel/material_request_screen.dart`](lib/features/inventory/presentation/personnel/material_request_screen.dart), [`widgets/request_review.dart`](lib/features/inventory/presentation/widgets/request_review.dart) |
| Low-stock alert | `lowStockCountProvider` in [`inventory_providers.dart`](lib/features/inventory/presentation/inventory_providers.dart); the administrator's notice in [`20261020111840_admin_notifications.sql`](supabase/migrations/20261020111840_admin_notifications.sql) |
| Database | [`20261017065959_inventory_functions.sql`](supabase/migrations/20261017065959_inventory_functions.sql), [`20261017065955_material_functions.sql`](supabase/migrations/20261017065955_material_functions.sql); the stock ledger that moves stock in [`20261016130009_stock_ledger.sql`](supabase/migrations/20261016130009_stock_ledger.sql); [`20261105104825_delete_material.sql`](supabase/migrations/20261105104825_delete_material.sql) |

### Tools

| What | Where |
|---|---|
| Tool Assets & Tracking table (the Tools tab of the Inventory page), what is to confirm first, and Scan QR | [`lib/features/tools/presentation/tools_section.dart`](lib/features/tools/presentation/tools_section.dart) |
| Tool dialogs (add, edit, check out, check in, cancel a request, repair, retire, details, delete) | [`widgets/tool_dialogs.dart`](lib/features/tools/presentation/widgets/tool_dialogs.dart) |
| The × on a tool's line: declining a request with a reason, or a return not received yet | [`widgets/decline_tool_dialog.dart`](lib/features/tools/presentation/widgets/decline_tool_dialog.dart), [`20261216110000_decline_tool_requests.sql`](supabase/migrations/20261216110000_decline_tool_requests.sql), tested in [`decline_tool_requests.test.sql`](supabase/tests/decline_tool_requests.test.sql) |
| A tool request's status chip and its row in the tool's history | [`widgets/tool_request_widgets.dart`](lib/features/tools/presentation/widgets/tool_request_widgets.dart) |
| What the tool screens read | [`tool_providers.dart`](lib/features/tools/presentation/tool_providers.dart) |
| Scanning to borrow, return, or confirm GSU's checkout, from the maintenance app | [`tool_sheets.dart`](lib/features/tools/presentation/tool_sheets.dart) |
| Which work order a tool goes out for, asked by the app and the console | [`tool_work_order_field.dart`](lib/features/tools/presentation/widgets/tool_work_order_field.dart) |
| Tool conditions, and why Broken goes to repair | [`item_condition.dart`](lib/core/enums/item_condition.dart), [`20261216100000_broken_tool_condition.sql`](supabase/migrations/20261216100000_broken_tool_condition.sql), tested in [`broken_tool_condition.test.sql`](supabase/tests/broken_tool_condition.test.sql) |
| The records | [`tool.dart`](lib/features/tools/data/models/tool.dart), [`tool_loan.dart`](lib/features/tools/data/models/tool_loan.dart), [`tool_request.dart`](lib/features/tools/data/models/tool_request.dart) (Check-Out / Check-In and the statuses people read), [`tool_repository_impl.dart`](lib/features/tools/data/repositories/tool_repository_impl.dart) |
| Database | `create_tool`, `update_tool`, `set_tool_status` in [`20261017070003_tool_functions.sql`](supabase/migrations/20261017070003_tool_functions.sql); `delete_tool` in [`20261108141827_console_delete_and_archive.sql`](supabase/migrations/20261108141827_console_delete_and_archive.sql); the requests, scanning to borrow and return, and the sweep in [`20261116015224_tool_requests.sql`](supabase/migrations/20261116015224_tool_requests.sql) (`borrow_tool` and `return_tool` now refuse) |

### QR codes: generating and scanning

| What | Where |
|---|---|
| A label's contents (code and two lines of text) | [`presentation/qr_label.dart`](lib/features/qr_codes/presentation/qr_label.dart) |
| Printable A4 sheet of labels (PDF) | [`presentation/qr_label_sheet.dart`](lib/features/qr_codes/presentation/qr_label_sheet.dart) |
| QR label dialog and Download | [`presentation/qr_label_actions.dart`](lib/features/qr_codes/presentation/qr_label_actions.dart) |
| The camera scanner and the three ways it opens (report form, maintenance app, console) | [`presentation/qr_scanner_screen.dart`](lib/features/qr_codes/presentation/qr_scanner_screen.dart) |
| What a scanned code is: material, tool, room or equipment | [`domain/personnel_scan_resolver.dart`](lib/features/qr_codes/domain/personnel_scan_resolver.dart) |
| A room's or equipment's code, for the report form | [`domain/qr_lookup.dart`](lib/features/qr_codes/domain/qr_lookup.dart) |
| The maintenance app's scan result (record use, borrow, return) | [`presentation/scan_result_screen.dart`](lib/features/qr_codes/presentation/scan_result_screen.dart) |

Each record's code is stored with it (`qr_code` on materials, tools,
rooms and equipment) and is unique; see
[`20261016125957_tables.sql`](supabase/migrations/20261016125957_tables.sql).

### Map View and geo-tagging

| What | Where |
|---|---|
| The campus map on the Work Order Reports page (`/admin/map` redirects there) | [`report_map_panel.dart`](lib/features/map_view/presentation/report_map_panel.dart) |
| The map, its report pins and building pins | [`report_map.dart`](lib/features/map_view/presentation/report_map.dart) |
| Which reports are on the map | [`report_map_providers.dart`](lib/features/map_view/presentation/report_map_providers.dart) |
| Map tiles, the form's geo-tag preview and the pin picker | [`widgets/geo_tag_map.dart`](lib/features/map_view/presentation/widgets/geo_tag_map.dart) |
| Reading the phone's GPS | [`lib/core/services/device/geolocator_location_service.dart`](lib/core/services/device/geolocator_location_service.dart) |
| The DOrSU campus outline every map draws (traced from OpenStreetMap; adjust a corner here) | [`lib/core/geo/dorsu_campus.dart`](lib/core/geo/dorsu_campus.dart) |
| Drawing the outline, and keeping a map on the campus | [`widgets/campus_boundary_layer.dart`](lib/features/map_view/presentation/widgets/campus_boundary_layer.dart) |
| Report pins coloured by priority (C/H/M/L, hollow while unconfirmed) | [`widgets/priority_pin.dart`](lib/features/map_view/presentation/widgets/priority_pin.dart) |
| The map's key: priority and building checkboxes, the outside-the-campus count | [`widgets/map_key_card.dart`](lib/features/map_view/presentation/widgets/map_key_card.dart) |
| A pin's popup (Open report) | [`widgets/report_pin_popup.dart`](lib/features/map_view/presentation/widgets/report_pin_popup.dart) |
| The campus map at desktop widths | [`reports_desktop_map.dart`](lib/features/damage_reports/presentation/desktop/reports_desktop_map.dart) |

### Notifications

| What | Where |
|---|---|
| Notifications page (admin), opened from the header's bell | [`admin_notifications_screen.dart`](lib/features/notifications/presentation/admin_notifications_screen.dart) |
| Numbered badges on every navigation item, cleared as the section opens (the faculty app: all unread on the header's bell, read on Notifications) | [`nav_badges.dart`](lib/features/notifications/presentation/nav_badges.dart), [`requestor_shell.dart`](lib/shells/requestor/requestor_shell.dart) |
| Notifications (both phone apps): the faculty app's Notifications tab, the maintenance app's bell | [`mobile_alerts_screen.dart`](lib/features/notifications/presentation/mobile_alerts_screen.dart) |
| Push notifications on the phone | [`push_coordinator.dart`](lib/features/notifications/presentation/push_coordinator.dart), [`fcm_notification_service.dart`](lib/core/services/firebase/fcm_notification_service.dart) |
| The wording of each notice | [`report_notice.dart`](lib/features/notifications/data/models/report_notice.dart) (faculty and staff), [`personnel_notice.dart`](lib/features/notifications/data/models/personnel_notice.dart) (maintenance) |
| Database (notices are written by the database as records change) | `app.notify` in [`20261016145419_server_helpers.sql`](supabase/migrations/20261016145419_server_helpers.sql); the administrator's notices in [`20261020111840_admin_notifications.sql`](supabase/migrations/20261020111840_admin_notifications.sql) |

### Help

| What | Where |
|---|---|
| Help for faculty and staff (sending a report, the statuses, scanning a QR code, contacting GSU), opened from Settings' Help & FAQ at `/staff/help` | [`requestor_help_screen.dart`](lib/features/help/presentation/requestor_help_screen.dart) |
| Help for administrators (review, assign, reschedule, inventory, buildings, export), from the account menu at `/admin/help` | [`admin_help_screen.dart`](lib/features/help/presentation/admin_help_screen.dart); both pages' cards and steps in [`widgets/help_parts.dart`](lib/features/help/presentation/widgets/help_parts.dart) |
| Weekly summary email (per administrator, in Settings; the figures in the database, the email built by an Edge Function; sending waits for an email service) | [`weekly_summary_settings_section.dart`](lib/features/settings/presentation/weekly_summary_settings_section.dart), [`supabase/functions/weekly-summary/`](supabase/functions/weekly-summary/), [`20261202120000_weekly_summary.sql`](supabase/migrations/20261202120000_weekly_summary.sql), setup in [`docs/weekly_summary.md`](docs/weekly_summary.md) |
| Support contact (office, phone, email), set in Settings and shown in the footer and both Help pages | [`support_settings_section.dart`](lib/features/settings/presentation/support_settings_section.dart), [`support_providers.dart`](lib/features/settings/presentation/support_providers.dart), [`20261202100000_support_contact.sql`](supabase/migrations/20261202100000_support_contact.sql) |

### Feedback and ratings

| What | Where |
|---|---|
| Rating a finished job (three ratings; closes the report) | [`rate_service_screen.dart`](lib/features/feedback/presentation/rate_service_screen.dart), [`rating_controller.dart`](lib/features/feedback/presentation/rating_controller.dart), [`widgets/star_rating.dart`](lib/features/feedback/presentation/widgets/star_rating.dart) |
| Database | `rate_service` in [`20261016145508_feedback_notification_config_functions.sql`](supabase/migrations/20261016145508_feedback_notification_config_functions.sql) |

### Settings

| What | Where |
|---|---|
| The page and its tabs | [`lib/features/settings/presentation/settings_screen.dart`](lib/features/settings/presentation/settings_screen.dart), [`widgets/settings_parts.dart`](lib/features/settings/presentation/widgets/settings_parts.dart) |
| Holidays tab, and the one way a scheduling date is picked (no Saturday, Sunday or holiday) | [`holidays_settings_section.dart`](lib/features/settings/presentation/holidays_settings_section.dart), [`holiday_providers.dart`](lib/features/settings/presentation/holiday_providers.dart) (`pickSchedulingDay`), [`lib/core/widgets/working_day_picker.dart`](lib/core/widgets/working_day_picker.dart) |
| Keywords tab | [`keyword_settings_section.dart`](lib/features/classification/presentation/keyword_settings_section.dart) |
| Priority scoring and Duplicate detection tabs | [`scoring_settings_section.dart`](lib/features/classification/presentation/scoring_settings_section.dart) |

### Audit trail

Every change made through a database function is recorded by `app.audit`
in [`20261016145419_server_helpers.sql`](supabase/migrations/20261016145419_server_helpers.sql).
The records can only be added to, never changed or deleted. The app's
side: [`lib/features/audit/`](lib/features/audit/). The console's Audit Log
([`audit_log_screen.dart`](lib/features/audit/presentation/audit_log_screen.dart))
reads one page at a time from the database, filters included
([`audit_page.dart`](lib/features/audit/data/models/audit_page.dart),
`watchPage`; architecture decision 50).

---

## Following one damage report through the code

The flow to walk through during a demonstration, with the code at each
step.

1. **Faculty member files a report** on the phone:
   [`submit_report_screen.dart`](lib/features/damage_reports/presentation/submission/submit_report_screen.dart).
   The controller
   ([`report_form_controller.dart`](lib/features/damage_reports/presentation/submission/report_form_controller.dart))
   uploads the photos, reads the GPS, runs the keyword classifier
   ([`keyword_classifier.dart`](lib/features/classification/domain/keyword_classifier.dart)),
   and saves through
   [`damage_report_repository_impl.dart`](lib/features/damage_reports/data/repositories/damage_report_repository_impl.dart)
   to the database function `submit_report`.
2. **The administrator is notified** by the database
   ([`20261020111840_admin_notifications.sql`](supabase/migrations/20261020111840_admin_notifications.sql))
   and opens the report:
   [`report_detail_screen.dart`](lib/features/damage_reports/presentation/report_detail_screen.dart).
3. **The administrator reviews it**: confirms the damage type, rates the
   four criteria, sees the computed score
   ([`priority_scorer.dart`](lib/features/classification/domain/priority_scorer.dart)),
   sets the official priority
   ([`report_assessment_panel.dart`](lib/features/classification/presentation/report_assessment_panel.dart)),
   handles any possible duplicate, and approves or rejects.
4. **The administrator assigns it** on the same page, once approved, to
   a technician of its trade (Table 3.3), or reschedules it with a reason
   and a date when nobody is free:
   [`report_assignment_section.dart`](lib/features/damage_reports/presentation/widgets/report_assignment_section.dart),
   database `assign_work_order` (or `reschedule_report`). Task Assignment
   ([`task_assignment_screen.dart`](lib/features/work_orders/presentation/task_assignment_screen.dart))
   does the same from its queue.
5. **The technician does the work** in the maintenance app:
   [`personnel_work_order_screen.dart`](lib/features/work_orders/presentation/personnel/personnel_work_order_screen.dart).
   Starts it, ticks tasks with proof photos, borrows tools
   ([`tool_sheets.dart`](lib/features/tools/presentation/tool_sheets.dart)),
   records materials
   ([`material_sheets.dart`](lib/features/accomplishment/presentation/material_sheets.dart)),
   and sends the accomplishment report.
6. **The administrator signs off**:
   [`work_order_detail_screen.dart`](lib/features/work_orders/presentation/work_order_detail_screen.dart),
   database `review_accomplishment`. The materials used are taken out of
   stock by the stock ledger
   ([`20261016130009_stock_ledger.sql`](supabase/migrations/20261016130009_stock_ledger.sql)).
7. **The faculty member follows it and rates it**:
   [`my_report_detail_screen.dart`](lib/features/damage_reports/presentation/my_reports/my_report_detail_screen.dart)
   updates live; rating it in
   [`rate_service_screen.dart`](lib/features/feedback/presentation/rate_service_screen.dart)
   closes the report.

A report with a geo-tag also appears on the campus map of the Damage
Reports page
([`report_map_panel.dart`](lib/features/map_view/presentation/report_map_panel.dart)).

---

## Shared code

### Layouts (the frame around each app)

| What | Where |
|---|---|
| Admin console frame: sidebar, header, gold rule | [`lib/shells/admin/admin_shell.dart`](lib/shells/admin/admin_shell.dart), [`widgets/admin_sidebar.dart`](lib/shells/admin/widgets/admin_sidebar.dart), [`widgets/admin_top_bar.dart`](lib/shells/admin/widgets/admin_top_bar.dart), [`widgets/admin_nav_items.dart`](lib/shells/admin/widgets/admin_nav_items.dart) (the sidebar's items) |
| Header account menu (My Profile, Change password, Settings, Help, Logout) | [`widgets/admin_profile_menu.dart`](lib/shells/admin/widgets/admin_profile_menu.dart) |
| First-time tour (six steps, shown once per administrator, saved as `tourSeenAt`; Replay tour on Help) | [`onboarding_tour.dart`](lib/shells/admin/onboarding_tour.dart) |
| Command palette (Ctrl+K / ⌘K: pages, actions, records) and keyboard shortcuts (/, g d, g r, g w, ?) | [`command_palette.dart`](lib/shells/admin/command_palette.dart), [`console_shortcuts.dart`](lib/shells/admin/console_shortcuts.dart) |
| Footer (version, university, support contact) and the browser tab's title per page (`AdminShell.tabTitleFor`) | [`widgets/admin_footer.dart`](lib/shells/admin/widgets/admin_footer.dart), [`admin_shell.dart`](lib/shells/admin/admin_shell.dart) |
| Faculty and staff app frame and its four tabs (Home, Reports, Notifications, Profile) | [`lib/shells/requestor/`](lib/shells/requestor/) |
| Maintenance app frame and its four tabs | [`lib/shells/personnel/personnel_shell.dart`](lib/shells/personnel/personnel_shell.dart) |
| Pieces both phone apps share: header (bell, or Help in the faculty app), bottom bar, title row | [`lib/shells/mobile/`](lib/shells/mobile/) |
| A navigation button pressed: goes to its page, from a pushed page too, or reads it again (§45, §48) | [`lib/shells/page_refresh.dart`](lib/shells/page_refresh.dart) (`navigateFromNav`, `currentRoutePath`) |
| Screen size: the console at 90%, the phone apps fitted to small phones | [`lib/shells/app_viewport.dart`](lib/shells/app_viewport.dart) |

### Shared widgets ([`lib/core/widgets/`](lib/core/widgets/))

| Widget | File |
|---|---|
| Tables, paging, sideways scroll on narrow screens | [`app_data_table.dart`](lib/core/widgets/app_data_table.dart), [`table_pagination.dart`](lib/core/widgets/table_pagination.dart), [`scroll_when_narrow.dart`](lib/core/widgets/scroll_when_narrow.dart) |
| Cards | [`section_card.dart`](lib/core/widgets/section_card.dart), [`stat_card.dart`](lib/core/widgets/stat_card.dart) |
| Status, priority and category chips; one colour and icon per status, read everywhere a status shows (`StatusLook`) | [`status_chip.dart`](lib/core/widgets/status_chip.dart), [`priority_chip.dart`](lib/core/widgets/priority_chip.dart), [`category_chip.dart`](lib/core/widgets/category_chip.dart) |
| Dialogs: confirm delete, confirm logout | [`confirm_delete_dialog.dart`](lib/core/widgets/confirm_delete_dialog.dart), [`sign_out_dialog.dart`](lib/core/widgets/sign_out_dialog.dart) |
| Dropdowns used in filters and forms | [`filter_select.dart`](lib/core/widgets/filter_select.dart) |
| Loading, empty and error states | [`async_value_view.dart`](lib/core/widgets/async_value_view.dart) |
| Page header (name, purpose line, primary action) and its button | [`page_header.dart`](lib/core/widgets/page_header.dart) |
| Tabs on a page (Settings, Inventory Management) | [`console_tabs.dart`](lib/core/widgets/console_tabs.dart) |
| A table row's View button and ⋮ menu (Work Order Reports, Work Orders) | [`row_menu.dart`](lib/core/widgets/row_menu.dart) |
| The logo while the app starts | [`launch_splash.dart`](lib/core/widgets/launch_splash.dart) |
| Skeletons in place of spinners while content loads | [`skeleton.dart`](lib/core/widgets/skeleton.dart), the `loading:` of [`async_value_view.dart`](lib/core/widgets/async_value_view.dart) |
| Press feedback on the phone's buttons | [`press_scale.dart`](lib/core/widgets/press_scale.dart) |
| Page transitions that step aside under reduced motion | [`reduced_motion_transitions.dart`](lib/core/widgets/reduced_motion_transitions.dart) |
| Motion: `motionDuration` (none under reduced motion), the thin `LoadingBar`, and `QuickFadePages` (every console page, and the phone apps' tabs, fade in under 200 ms) | [`motion.dart`](lib/core/widgets/motion.dart) |
| Category donut chart | [`category_donut.dart`](lib/core/widgets/category_donut.dart) |
| Initials avatar | [`person_avatar.dart`](lib/core/widgets/person_avatar.dart) |
| A photo shown small (decoded at its drawn size) and opened large | [`photo_thumbnail.dart`](lib/core/widgets/photo_thumbnail.dart) |
| Offline banner (on the console also when live updates are down a while), startup error page | [`offline_banner.dart`](lib/core/widgets/offline_banner.dart), [`startup_error_screen.dart`](lib/core/widgets/startup_error_screen.dart) |
| The console's thin bar while a page's first data loads (`LiveSync.firstReads`) | [`lib/shells/admin/widgets/first_load_bar.dart`](lib/shells/admin/widgets/first_load_bar.dart) |

### Colors, text styles and screen sizes

[`app_colors.dart`](lib/core/constants/app_colors.dart) (light and dark: a
token the console uses answers for `AppColors.brightness`; brand colours
and the phone apps' tokens are fixed),
[`lib/core/theme/theme_choice.dart`](lib/core/theme/theme_choice.dart)
(Light / Dark / System from the account menu, remembered per browser),
[`themed_svg.dart`](lib/core/widgets/themed_svg.dart) (icons' baked colours
in the dark),
[`app_text_styles.dart`](lib/core/constants/app_text_styles.dart),
[`app_spacing.dart`](lib/core/constants/app_spacing.dart) (the spacing,
radius and shadow steps),
[`breakpoints.dart`](lib/core/constants/breakpoints.dart) (when the console
switches between phone, tablet and full layouts).

### Every page's URL

[`route_paths.dart`](lib/core/routing/route_paths.dart) names every URL;
[`app_router.dart`](lib/core/routing/app_router.dart) says which screen
each one opens; [`route_guards.dart`](lib/core/routing/route_guards.dart)
decides who may open it.

| Admin console | Faculty and staff app | Maintenance app |
|---|---|---|
| `/admin/login`, `/admin/dashboard`, `/admin/reports`, `/admin/reports/:id`, `/admin/task-assignment`, `/admin/work-orders`, `/admin/work-orders/:id`, `/admin/map` (redirects to `/admin/reports`), `/admin/inventory`, `/admin/facilities`, `/admin/personnel`, `/admin/analytics`, `/admin/users`, `/admin/notifications`, `/admin/settings`, `/admin/profile` | `/staff/login`, `/staff/signup`, `/staff/home`, `/staff/submit`, `/staff/reports`, `/staff/reports/:id`, `/staff/reports/:id/rate`, `/staff/alerts`, `/staff/profile`, `/staff/help` | `/personnel/dashboard`, `/personnel/tasks`, `/personnel/work-orders`, `/personnel/work-orders/:id`, `/personnel/work-orders/:id/materials`, `/personnel/materials`, `/personnel/scan`, `/personnel/alerts`, `/personnel/profile` |

### Starting the app

[`lib/main.dart`](lib/main.dart) starts Firebase and the database
connection, then [`lib/app.dart`](lib/app.dart) builds the app and its
router.

---

## Database and API

GSUhub has no custom server. The backend is a **Supabase** project
(Postgres database, file storage, live updates) plus **Firebase
Authentication** for sign-in and **Firebase Cloud Messaging** for push.

| What | Where |
|---|---|
| The database, built step by step | [`supabase/migrations/`](supabase/migrations/), in date order (below) |
| Database tests (pgTAP) | [`supabase/tests/`](supabase/tests/), one file per group of functions |
| Demo data for local runs | [`supabase/seed.sql`](supabase/seed.sql), generated by [`tool/seed.dart`](tool/seed.dart) |
| Sign-in bridge (Firebase token → database token) | [`supabase/functions/firebase-token-exchange/`](supabase/functions/firebase-token-exchange/) |
| Local stack settings | [`supabase/config.toml`](supabase/config.toml); guide [`supabase/README.md`](supabase/README.md) |
| App's database connection and session | [`lib/core/services/supabase/supabase_session.dart`](lib/core/services/supabase/supabase_session.dart) |
| Base class every repository uses (calls functions, reads tables, live views) | [`lib/core/data/supabase_repository.dart`](lib/core/data/supabase_repository.dart), rows into records: [`row_record.dart`](lib/core/data/row_record.dart) |
| What keeps the screens in step with the database: every live view read again after a save, on a change heard over Realtime, and when the connection or the sign-in changes | [`lib/core/data/live_sync.dart`](lib/core/data/live_sync.dart), the one Realtime channel: [`supabase_change_channel.dart`](lib/core/services/supabase/supabase_change_channel.dart), wired in [`service_providers.dart`](lib/core/di/service_providers.dart) (`liveSyncProvider`, `sessionScopeProvider`) |
| Which repository and service the app uses (dependency injection) | [`lib/core/di/repository_providers.dart`](lib/core/di/repository_providers.dart), [`service_providers.dart`](lib/core/di/service_providers.dart) |
| Database errors in plain words (a missing table or function: "needs a database update") | [`lib/core/errors/supabase_error_mapper.dart`](lib/core/errors/supabase_error_mapper.dart), [`failures.dart`](lib/core/errors/failures.dart); every call returns a [`Result`](lib/core/utils/result.dart) |
| Connection settings (URL, key, live or local) | [`lib/core/config/env.dart`](lib/core/config/env.dart), [`app_config.dart`](lib/core/config/app_config.dart) |
| Table names used in code | [`lib/core/constants/table_names.dart`](lib/core/constants/table_names.dart) |
| Photo storage | [`lib/core/services/supabase/supabase_storage_service.dart`](lib/core/services/supabase/supabase_storage_service.dart); its rules in [`20261016130014_storage_policies.sql`](supabase/migrations/20261016130014_storage_policies.sql) |
| Every table, field and permission, described | [`docs/data_dictionary.md`](docs/data_dictionary.md) |
| Backups and error monitoring for the live system (instructions, not set up) | [`docs/operations.md`](docs/operations.md) |

### The migrations

| Migration | What it adds |
|---|---|
| [`20261016125957_tables.sql`](supabase/migrations/20261016125957_tables.sql) | The 19 tables |
| [`20261016130001_access_helpers.sql`](supabase/migrations/20261016130001_access_helpers.sql) | Who is asking: role and account checks |
| [`20261016130005_row_level_security.sql`](supabase/migrations/20261016130005_row_level_security.sql) | Who may read each table |
| [`20261016130009_stock_ledger.sql`](supabase/migrations/20261016130009_stock_ledger.sql) | Stock moves only through the ledger |
| [`20261016130014_storage_policies.sql`](supabase/migrations/20261016130014_storage_policies.sql) | Who may upload and read photos |
| [`20261016130018_realtime.sql`](supabase/migrations/20261016130018_realtime.sql) | Live updates |
| [`20261016145419_server_helpers.sql`](supabase/migrations/20261016145419_server_helpers.sql) | Shared pieces: status rules, audit, notices |
| [`20261016145429_account_functions.sql`](supabase/migrations/20261016145429_account_functions.sql) | Accounts |
| [`20261016145439_facility_functions.sql`](supabase/migrations/20261016145439_facility_functions.sql) | Rooms and equipment |
| [`20261016145448_report_functions.sql`](supabase/migrations/20261016145448_report_functions.sql) | Damage reports, review, duplicates |
| [`20261016145458_work_order_functions.sql`](supabase/migrations/20261016145458_work_order_functions.sql) | Work orders |
| [`20261016145508_feedback_notification_config_functions.sql`](supabase/migrations/20261016145508_feedback_notification_config_functions.sql) | Ratings, notifications, settings |
| [`20261017065945_task_functions.sql`](supabase/migrations/20261017065945_task_functions.sql) | Tasks and proof photos |
| [`20261017065951_accomplishment_functions.sql`](supabase/migrations/20261017065951_accomplishment_functions.sql) | Accomplishment reports and sign-off |
| [`20261017065955_material_functions.sql`](supabase/migrations/20261017065955_material_functions.sql) | Materials used, requested and pre-assigned |
| [`20261017065959_inventory_functions.sql`](supabase/migrations/20261017065959_inventory_functions.sql) | Materials, deliveries, stock counts |
| [`20261017070003_tool_functions.sql`](supabase/migrations/20261017070003_tool_functions.sql) | Tools and loans |
| [`20261020111840_admin_notifications.sql`](supabase/migrations/20261020111840_admin_notifications.sql) | The administrator's notices |
| [`20261020111843_reassign_work_order.sql`](supabase/migrations/20261020111843_reassign_work_order.sql) | Reassigning a work order |
| [`20261020111846_work_order_signoff.sql`](supabase/migrations/20261020111846_work_order_signoff.sql) | Completion only through the sign-off |
| [`20261020111849_config_validation.sql`](supabase/migrations/20261020111849_config_validation.sql) | Checks on the saved settings |
| [`20261020112150_task_start_audit.sql`](supabase/migrations/20261020112150_task_start_audit.sql) | Audit entry when a task starts |
| [`20261105104825_delete_material.sql`](supabase/migrations/20261105104825_delete_material.sql) | Deleting a material, keeping its history |
| [`20261108141827_console_delete_and_archive.sql`](supabase/migrations/20261108141827_console_delete_and_archive.sql) | Deleting rooms, equipment, tools and accounts; archiving reports and work orders |
| [`20261114140451_session_inactivity.sql`](supabase/migrations/20261114140451_session_inactivity.sql), [`20261115093218_session_inactivity_15_minutes.sql`](supabase/migrations/20261115093218_session_inactivity_15_minutes.sql) | Ending an idle session |
| [`20261116015224_tool_requests.sql`](supabase/migrations/20261116015224_tool_requests.sql) | Tool Check-Out and Check-In that wait for the technician's scan |
| [`20261116115436_report_review_trail.sql`](supabase/migrations/20261116115436_report_review_trail.sql) | A review keeps what the requestor chose, records its reason, and is not saved over a newer one |
| [`20261117102846_account_sessions_and_departments.sql`](supabase/migrations/20261117102846_account_sessions_and_departments.sql) | Deactivation and role changes end every session; the departments list; account field checks |
| [`20261126101500_report_flow_buildings_and_roles.sql`](supabase/migrations/20261126101500_report_flow_buildings_and_roles.sql) | Buildings and a room's floor; scheduling a report; signing up as Faculty or Utility; a section's notices read; no more deleting accounts |
| [`20261126180000_scheduling_holidays_and_labels.sql`](supabase/migrations/20261126180000_scheduling_holidays_and_labels.sql) | Holidays and working days; rescheduling and reassigning a work order with a reason; the reporter's type in a review's history; Utility in the database's words |

---

## Tests

| What | Where | Run with |
|---|---|---|
| Unit tests (logic, repositories, models) | [`test/unit/`](test/unit/) | `flutter test` |
| Screen tests (every page, every screen size) | [`test/widget/`](test/widget/) | `flutter test` |
| Fakes and test harnesses | [`test/support/`](test/support/) | |
| End-to-end flows against the local database | [`test/e2e/`](test/e2e/) | `SUPABASE_E2E=1 flutter test test/e2e` |
| Database tests (pgTAP) | [`supabase/tests/`](supabase/tests/) | `npx supabase test db` (Docker), or without Docker: `cd tool/sql_tests; node run.mjs` |
| Sign-in bridge tests | [`supabase/functions/tests/`](supabase/functions/tests/) | see [`supabase/README.md`](supabase/README.md) (Deno) |
| Old Firestore rules (until Firestore is locked) | [`test/rules/`](test/rules/) | `npm run test:rules` |

Each manuscript requirement and the tests that prove it:
[`docs/testing.md`](docs/testing.md).

---

## Naming conventions

- **Folders** are named for the feature, in plain words:
  `damage_reports`, `work_orders`, `qr_codes`, `map_view`.
- **Screens end in `_screen.dart`**, dialogs in `_dialogs.dart`, bottom
  sheets in `_sheets.dart`, controllers in `_controller.dart`, providers
  in `_providers.dart`.
- **Which app a screen belongs to** shows in its name or folder:
  - no prefix: the admin console (`reports_screen.dart`);
  - `admin_`: the admin console, where a phone version also exists
    (`admin_login_screen.dart`, `admin_profile_screen.dart`);
  - `requestor_` or a `my_reports/` and `submission/` folder: the
    faculty and staff app;
  - `personnel_` or a `personnel/` folder: the maintenance app;
  - `mobile_`: shared by both phone apps (`mobile_login_screen.dart`,
    `mobile_alerts_screen.dart`, `mobile_profile_screen.dart`).
- **Repositories**: `<name>_repository.dart` is the contract,
  `<name>_repository_impl.dart` the Supabase implementation.
- **Migrations** are named `<date and time>_<what it adds>.sql`, and run
  in that order.

## Other folders

| Folder | Contents |
|---|---|
| [`assets/`](assets/) | Fonts, icons and images |
| [`docs/`](docs/) | Architecture decisions, data dictionary, setup, deployment, testing, demo script |
| [`docs/diagrams/`](docs/diagrams/) | System diagrams |
| [`scripts/`](scripts/) | Release builds: [`deploy_web.ps1`](scripts/deploy_web.ps1) (website), [`build_apk.ps1`](scripts/build_apk.ps1) (Android); the app icons from the logo: [`generate_app_icons.ps1`](scripts/generate_app_icons.ps1) |
| [`tool/`](tool/) | Developer tools: run everything locally, demo data, database tests without Docker, the Firestore → Supabase migration |
| [`deploy/`](deploy/) | The website's hosting settings (Vercel) |
| [`firebase/`](firebase/) | The old Firestore rules, kept until Firestore is locked |
| [`android/`](android/), [`web/`](web/) | Platform projects Flutter builds from |
