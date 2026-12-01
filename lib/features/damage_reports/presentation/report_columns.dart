import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../preferences/data/models/admin_preferences.dart';
import '../../preferences/presentation/preferences_providers.dart';

/// The Damage Reports table's columns an administrator may hide
/// (2026-12-02). The report's number and the row's actions always show:
/// without them a row cannot be told apart or opened.
enum ReportColumn {
  photo('Photo'),
  reporter('Reporter'),
  damageType('Damage type'),
  location('Location'),
  assignedTo('Assigned to'),
  priority('Priority'),
  status('Status'),
  submitted('Date submitted');

  const ReportColumn(this.label);

  final String label;

  static ReportColumn? fromName(String name) {
    for (final column in values) {
      if (column.name == name) return column;
    }
    return null;
  }
}

/// The columns this administrator has hidden; none by default.
final hiddenReportColumnsProvider = Provider<Set<ReportColumn>>((ref) {
  final names = ref.watch(adminPreferencesProvider).hiddenReportColumns;
  return {for (final name in names) ?ReportColumn.fromName(name)};
});

/// What [AdminPreferences.reportColumnsKey] stores for [hidden]: null, the
/// default, when nothing is hidden.
Map<String, Object>? reportColumnsPreference(Set<ReportColumn> hidden) =>
    hidden.isEmpty
    ? null
    : {
        'hidden': [
          for (final column in ReportColumn.values)
            if (hidden.contains(column)) column.name,
        ],
      };
