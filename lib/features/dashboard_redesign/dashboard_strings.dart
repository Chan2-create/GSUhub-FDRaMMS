import 'models.dart';

/// Every word the dashboard shows that is not data, and how it writes
/// dates, ages and counts. Widgets take their text from here.
abstract final class DashboardStrings {
  static const String pageTitle = 'Dashboard';
  static const String pageSubtitle = 'General Services Unit · facility reports';
  static const String asOfPrefix = 'As of';

  // Needs attention.
  static const String needsAttentionTitle = 'Needs attention';
  static const String needsAttentionEmpty = 'Nothing needs attention here.';
  static const String filterAll = 'All';

  // Recently filed.
  static const String recentlyFiledTitle = 'Recently filed';
  static const String recentlyFiledEmpty = 'No reports filed yet.';

  // Team.
  static const String teamTitle = 'Team';
  static const String teamEmpty = 'No one on the team yet.';

  // Recent activity.
  static const String activityTitle = 'Recent activity';
  static const String activityEmpty = 'Nothing has happened yet.';
  static const String today = 'Today';

  // Insights.
  static const String insightsTitle = 'Insights';
  static const String insightsPeriod = 'This month';
  static const String insightsTotalSuffix = 'reports counted';
  static const String insightsEmpty = 'No reports this month.';
  static const String excluded = 'Excluded';
  static const String excludedNote =
      'Rejected and duplicate reports are left out of these counts: '
      '2 rejected, 1 duplicate.';

  // Table columns.
  static const String columnId = 'ID';
  static const String columnReport = 'Report';
  static const String columnAssignee = 'Assigned to';
  static const String columnAge = 'Age';
  static const String columnStatus = 'Status';
  static const String columnLocation = 'Location';
  static const String columnFiled = 'Filed';
  static const String columnMember = 'Member';
  static const String columnRole = 'Role';
  static const String columnOpen = 'Open';
  static const String columnAvailability = 'Status';
  static const String columnCount = 'Count';
  static const String columnShare = 'Share';
  static const String columnBreakdown = 'Breakdown';

  static const String unassigned = 'Unassigned';
  static const String metaSeparator = ' · ';
  static const String openTasksSuffix = 'open';

  static String filter(AttentionReason? reason) => switch (reason) {
    null => filterAll,
    AttentionReason.overdue => 'Overdue',
    AttentionReason.stuck => 'Stuck',
    AttentionReason.unassigned => 'Unassigned',
  };

  /// A segment's label, its count as plain text: "Overdue 3".
  static String filterWithCount(AttentionReason? reason, int count) =>
      '${filter(reason)} $count';

  static String attention(AttentionReason reason) => filter(reason);

  static String status(ReportStatus status) => switch (status) {
    ReportStatus.pending => 'Pending',
    ReportStatus.assigned => 'Assigned',
    ReportStatus.inProgress => 'In progress',
    ReportStatus.onHold => 'On hold',
    ReportStatus.completed => 'Completed',
  };

  static String availability(Availability availability) =>
      switch (availability) {
        Availability.available => 'Available',
        Availability.busy => 'Busy',
        Availability.offDuty => 'Off duty',
      };

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// "Dec 11".
  static String shortDate(DateTime date) =>
      '${_months[date.month - 1]} ${date.day}';

  /// "Dec 12, 2026".
  static String longDate(DateTime date) => '${shortDate(date)}, ${date.year}';

  /// "09:12".
  static String clock(DateTime time) =>
      '${_two(time.hour)}:${_two(time.minute)}';

  /// "09:12" today, "Dec 11" before.
  static String when(DateTime at, DateTime now) =>
      at.year == now.year && at.month == now.month && at.day == now.day
      ? clock(at)
      : shortDate(at);

  /// "As of Dec 12, 2026 09:30".
  static String asOf(DateTime now) =>
      '$asOfPrefix ${longDate(now)} ${clock(now)}';

  /// "12 d".
  static String age(int days) => '$days d';

  /// "38%".
  static String share(int count, int total) =>
      total == 0 ? '0%' : '${(count * 100 / total).round()}%';

  /// "Excluded 3".
  static String excludedCount(int count) => '$excluded $count';

  /// "5 open".
  static String openTasks(int count) => '$count $openTasksSuffix';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
