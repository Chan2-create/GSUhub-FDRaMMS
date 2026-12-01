/// What one administrator has set up for themselves (2026-12-02;
/// `admin_preferences`), kept in the database so it follows them to
/// another computer. One JSON document; each preference is read here with
/// a default, so a document written by an older or newer console still
/// reads.
class AdminPreferences {
  const AdminPreferences([this.data = const {}]);

  /// The document as stored.
  final Map<String, dynamic> data;

  static const AdminPreferences empty = AdminPreferences();

  // The keys the database accepts (app.set_admin_preference).
  static const String reportColumnsKey = 'reportColumns';
  static const String dashboardLayoutKey = 'dashboardLayout';
  static const String tourSeenAtKey = 'tourSeenAt';
  static const String weeklySummaryKey = 'weeklySummary';

  Map<String, dynamic>? _object(String key) => switch (data[key]) {
    final Map<String, dynamic> value => value,
    _ => null,
  };

  List<String> _strings(Map<String, dynamic>? object, String key) =>
      switch (object?[key]) {
        final List<dynamic> list => [
          for (final item in list)
            if (item is String) item,
        ],
        _ => const [],
      };

  /// The Damage Reports table's columns this administrator has hidden, by
  /// their keys (`ReportColumn.name`).
  Set<String> get hiddenReportColumns =>
      _strings(_object(reportColumnsKey), 'hidden').toSet();

  /// The dashboard's widgets in this administrator's order, by their keys,
  /// or null for the default order.
  List<String>? get dashboardOrder {
    final layout = _object(dashboardLayoutKey);
    if (layout == null || layout['order'] is! List) return null;
    return _strings(layout, 'order');
  }

  /// The dashboard's widgets this administrator has hidden, by their keys.
  Set<String> get hiddenDashboardWidgets =>
      _strings(_object(dashboardLayoutKey), 'hidden').toSet();

  /// When this administrator finished or skipped the first-time tour, or
  /// null if they have not.
  DateTime? get tourSeenAt => switch (data[tourSeenAtKey]) {
    final String text => DateTime.tryParse(text),
    _ => null,
  };

  /// The weekly summary email's settings, as stored.
  Map<String, dynamic>? get weeklySummary => _object(weeklySummaryKey);
}

/// A named set of the Damage Reports page's filters, search and sort
/// (2026-12-02; `saved_report_filters`): the page's address parameters,
/// re-applied with one click.
class SavedReportFilter {
  const SavedReportFilter({
    required this.id,
    required this.name,
    required this.query,
    this.createdAt,
  });

  factory SavedReportFilter.fromRow(Map<String, dynamic> row) =>
      SavedReportFilter(
        id: row['id'] as String,
        name: row['name'] as String,
        query: {
          for (final MapEntry(:key, :value)
              in ((row['query'] as Map<String, dynamic>?) ?? const {}).entries)
            if (value is String) key: value,
        },
        createdAt: switch (row['created_at']) {
          final String text => DateTime.tryParse(text),
          _ => null,
        },
      );

  final String id;
  final String name;
  final Map<String, String> query;
  final DateTime? createdAt;

  static const int maxName = 80;
}

/// The days the weekly summary can come on, Monday first.
const List<String> weeklySummaryDays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

/// One administrator's weekly summary email (2026-12-02): whether they
/// want it, and on which day.
class WeeklySummarySettings {
  const WeeklySummarySettings({this.enabled = false, this.day = 'monday'});

  factory WeeklySummarySettings.of(AdminPreferences preferences) {
    final stored = preferences.weeklySummary;
    final day = (stored?['day'] as String?)?.toLowerCase();
    return WeeklySummarySettings(
      enabled: stored?['enabled'] == true,
      day: weeklySummaryDays.contains(day) ? day! : 'monday',
    );
  }

  final bool enabled;
  final String day;

  Map<String, Object> toPreference() => {'enabled': enabled, 'day': day};

  WeeklySummarySettings copyWith({bool? enabled, String? day}) =>
      WeeklySummarySettings(
        enabled: enabled ?? this.enabled,
        day: day ?? this.day,
      );
}

/// What a week's summary says (2026-12-02; public.weekly_summary_preview):
/// the email's figures, for the preview in Settings.
class WeeklySummary {
  const WeeklySummary({
    required this.newReports,
    required this.completed,
    required this.overdue,
    required this.stuck,
    this.lowStock = const [],
    this.topBuildings = const [],
  });

  factory WeeklySummary.fromJson(Map<String, dynamic> json) {
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    List<Map<String, dynamic>> rows(String key) => [
      for (final row in (json[key] as List<dynamic>?) ?? const [])
        if (row is Map<String, dynamic>) row,
    ];
    return WeeklySummary(
      newReports: count('newReports'),
      completed: count('completed'),
      overdue: count('overdue'),
      stuck: count('stuck'),
      lowStock: [
        for (final row in rows('lowStock'))
          '${row['name']}: ${row['quantity']} ${row['unit']} left',
      ],
      topBuildings: [
        for (final row in rows('topBuildings'))
          '${row['building']}: ${row['open']} open',
      ],
    );
  }

  final int newReports;
  final int completed;
  final int overdue;
  final int stuck;

  /// "LED Bulbs: 2 units left", the lowest first.
  final List<String> lowStock;

  /// "Science Building: 4 open", the most first.
  final List<String> topBuildings;
}
