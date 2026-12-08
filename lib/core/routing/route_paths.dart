/// Named path constants for all three shells, path-prefixed in one router
/// (`/admin/*`, `/staff/*`, `/personnel/*` — see docs/architecture_decisions.md
/// "Router structure"). Screens not yet built resolve to a marked
/// placeholder; the owning WBS objective is noted per constant.
abstract final class RoutePaths {
  /// Redirects to the signed-in user's home area.
  static const String root = '/';

  // --- Admin (web) — WBS Objective 2 ---

  static const String adminLogin = '/admin/login';

  /// Admin dashboard — built in 2.A.
  static const String adminDashboard = '/admin/dashboard';

  /// Damage-report management — built in 2.B.
  static const String adminReports = '/admin/reports';

  /// Damage Reports with filters in its address (2026-12-01): see
  /// `ReportsView.toQuery`.
  static String adminReportsWith(Map<String, String> query) => Uri(
    path: adminReports,
    queryParameters: query.isEmpty ? null : query,
  ).toString();

  /// One report, read-only in 2.B: the controls for confirming category
  /// and priority arrive in 4.C.
  static const String adminReportDetail = '/admin/reports/:reportId';

  /// Link to [adminReportDetail] for a given report.
  static String adminReportDetailFor(String reportId) =>
      '/admin/reports/$reportId';

  /// A report's page, opened at its assignment section (2026-12-01): the
  /// reports table's "Assign or schedule".
  static String adminReportAssignmentFor(String reportId) =>
      '/admin/reports/$reportId?section=assignment';

  /// Work-order management and Kanban board — built in 2.B.
  static const String adminWorkOrders = '/admin/work-orders';

  /// One work order: tasks, the note to the technician, materials and
  /// tools, and the accomplishment report to review (Objective 5).
  static const String adminWorkOrderDetail = '/admin/work-orders/:workOrderId';

  /// Link to [adminWorkOrderDetail] for one work order.
  static String adminWorkOrderDetailFor(String workOrderId) =>
      '/admin/work-orders/$workOrderId';

  /// Inventory Management: materials, tools, requests (Objective 6.A–6.B,
  /// Figure 15).
  static const String adminInventory = '/admin/inventory';

  /// The query parameter naming which of the page's tabs to open:
  /// `materials`, `requests` or `tools`.
  static const String inventoryTabParam = 'tab';

  /// Link to [adminInventory] open on one tab, by its name.
  static String adminInventoryTab(String tab) =>
      '$adminInventory?$inventoryTabParam=$tab';

  /// Rooms and equipment, with their QR stickers (Objective 6.C).
  static const String adminFacilities = '/admin/facilities';

  /// Maintenance personnel directory (Objective 2.C).
  static const String adminPersonnel = '/admin/personnel';

  /// Task assignment — built in 2.B.
  static const String adminTaskAssignment = '/admin/task-assignment';

  /// Opens task assignment with one report already selected, from the
  /// assign action on a row of the reports table.
  static String adminTaskAssignmentFor(String reportId) =>
      '$adminTaskAssignment?report=$reportId';

  /// Campus map view of reported issues.
  ///
  /// The old Map View page. Since 2026-11-26 the map is part of Damage
  /// Reports and this path redirects there, so no old link is broken.
  static const String adminMapView = '/admin/map';

  /// Maintenance analytics and the CSV export (Objective 2.C).
  static const String adminAnalytics = '/admin/analytics';

  /// User account management (Objective 2.C).
  static const String adminUsers = '/admin/users';

  /// Notification centre — real UI lands in a later objective.
  static const String adminNotifications = '/admin/notifications';

  /// Settings: the classification keywords (Objective 4.A).
  static const String adminSettings = '/admin/settings';

  /// The Audit Log (2026-12-01): the audit trail, read-only.
  static const String adminAudit = '/admin/audit';

  /// The signed-in administrator's own account, from the header's
  /// account menu (2026-11-13).
  static const String adminProfile = '/admin/profile';

  /// Help for administrators (2026-12-02), from the header's account menu.
  static const String adminHelp = '/admin/help';

  // --- Requestor (Faculty/Staff, mobile) — WBS Objective 3 ---

  /// Faculty and staff sign-in (Objective 3.A, Figma `193:310`).
  static const String staffLogin = '/staff/login';

  /// Self-registration, pending approval (Objective 3.A, Figma `194:455`).
  static const String staffSignUp = '/staff/signup';

  /// The requestor's home: greeting, quick actions, overview, recent
  /// reports (Objective 3.A, Figma `170:2050`).
  static const String staffHome = '/staff/home';

  /// Facility damage report submission (Objective 3.C, Figma `165:137`).
  /// Opened over the tabs from the bottom bar's centre button.
  static const String staffSubmitReport = '/staff/submit';

  /// Feed — the requestor's own reports still under way, as cards,
  /// searchable and filtered (Objective 3.A, Figma `169:1251`; "My
  /// Reports" until 2026-12-08), live since 3.B. The finished ones are in
  /// [staffHistory].
  static const String staffMyReports = '/staff/reports';

  /// History — the requestor's finished reports: closed after rating,
  /// merged, not accepted or archived (2026-12-08).
  static const String staffHistory = '/staff/history';

  /// Settings — Help, the theme, the terms, the app's version and Log out
  /// (2026-12-08). A tab of the bar, where Profile was.
  static const String staffSettings = '/staff/settings';

  /// One of the requestor's reports and how it is progressing, with its
  /// status timeline (Objective 3.B, Figma `169:1355`). Notifications
  /// deep-link here.
  static const String staffReportDetail = '/staff/reports/:reportId';

  /// Link to [staffReportDetail] for a given report.
  static String staffReportDetailFor(String reportId) =>
      '/staff/reports/$reportId';

  /// Notifications (Objective 3.B, Figma `169:1459`): opened from the
  /// header's bell since 2026-12-08, when the bar's tab made way for
  /// History.
  static const String staffAlerts = '/staff/alerts';

  /// The requestor's profile: opened from the avatar in the header since
  /// 2026-12-08 (a tab before).
  static const String staffProfile = '/staff/profile';

  /// Help for faculty and staff (2026-11-26): opened from Settings since
  /// 2026-12-08 (the header's question mark before).
  static const String staffHelp = '/staff/help';

  /// Rating the service on one of the requestor's completed reports
  /// (Objective 3.C, Figma `169:1797`). Rating closes the report.
  static const String staffRateReport = '/staff/reports/:reportId/rate';

  /// Link to [staffRateReport] for a given report.
  static String staffRateReportFor(String reportId) =>
      '/staff/reports/$reportId/rate';

  // --- Maintenance Personnel (mobile) — WBS Objective 5 ---
  //
  // Personnel sign in on the mobile app's one sign-in page, [staffLogin]
  // (Chris, 2026-10-12): the account's role decides where it lands.

  /// Home: today's to-do and the technician's work orders (5.A,
  /// Figure 24).
  static const String personnelDashboard = '/personnel/dashboard';

  /// The Tasks tab: today's progress and every open task (5.A,
  /// Figure 24).
  static const String personnelTasks = '/personnel/tasks';

  /// My Work Orders, as a list or a board (5.A, Figure 25).
  static const String personnelWorkOrders = '/personnel/work-orders';

  /// One work order: its status, tasks, materials and tools, and the
  /// accomplishment report (5.A–5.C, Figure 25).
  static const String personnelWorkOrderDetail =
      '/personnel/work-orders/:workOrderId';

  /// Link to [personnelWorkOrderDetail] for one work order.
  static String personnelWorkOrderFor(String workOrderId) =>
      '/personnel/work-orders/$workOrderId';

  /// A work order's materials: what GSU pre-assigned, and requests for
  /// more (Objective 6.B, Figure Group 43).
  static const String personnelWorkOrderMaterials =
      '/personnel/work-orders/:workOrderId/materials';

  /// Link to [personnelWorkOrderMaterials] for one work order.
  static String personnelWorkOrderMaterialsFor(String workOrderId) =>
      '/personnel/work-orders/$workOrderId/materials';

  /// The Materials tab: tools held, materials recorded (5.C).
  static const String personnelMaterials = '/personnel/materials';

  /// What a scanned code identified (5.C): the gold "+" scans, then
  /// opens this with the code.
  static const String personnelScanning = '/personnel/scan';

  /// Link to [personnelScanning] for a scanned [code].
  static String personnelScanFor(String code) =>
      '/personnel/scan?code=${Uri.encodeQueryComponent(code)}';

  /// Notifications, opened from the header's bell.
  static const String personnelAlerts = '/personnel/alerts';

  /// The Profile tab.
  static const String personnelProfile = '/personnel/profile';
}
