import '../../../../core/data/data_record.dart';

/// How many working days a report may wait in one status before the
/// console calls it stuck (2026-12-01; `app_config` id `stuck_reports`).
///
/// Pending: since it was filed. Under Review: since its last change.
/// Assigned: since the work order was made, with the work not started.
/// Work In Progress is stuck once its schedule date has passed, which
/// needs no limit. Working days skip Saturdays, Sundays and the holidays
/// in Settings.
class StuckReportLimits {
  const StuckReportLimits({
    this.pendingDays = 2,
    this.underReviewDays = 2,
    this.assignedDays = 3,
  });

  factory StuckReportLimits.fromRecord(DataRecord record) {
    final data = record.fields;
    int read(String key, int fallback) =>
        (data[key] as num?)?.toInt() ?? fallback;
    return StuckReportLimits(
      pendingDays: read('pendingDays', defaults.pendingDays),
      underReviewDays: read('underReviewDays', defaults.underReviewDays),
      assignedDays: read('assignedDays', defaults.assignedDays),
    );
  }

  /// What the console uses when nothing is saved yet.
  static const StuckReportLimits defaults = StuckReportLimits();

  static const int minDays = 1;
  static const int maxDays = 60;

  final int pendingDays;
  final int underReviewDays;
  final int assignedDays;

  Map<String, dynamic> toFields() => {
    'pendingDays': pendingDays,
    'underReviewDays': underReviewDays,
    'assignedDays': assignedDays,
  };

  /// What is wrong with a limit typed as [text], or null.
  static String? problemWith(String text) {
    final days = int.tryParse(text.trim());
    if (days == null || days < minDays || days > maxDays) {
      return 'A whole number of working days from $minDays to $maxDays.';
    }
    return null;
  }

  StuckReportLimits copyWith({
    int? pendingDays,
    int? underReviewDays,
    int? assignedDays,
  }) => StuckReportLimits(
    pendingDays: pendingDays ?? this.pendingDays,
    underReviewDays: underReviewDays ?? this.underReviewDays,
    assignedDays: assignedDays ?? this.assignedDays,
  );

  @override
  bool operator ==(Object other) =>
      other is StuckReportLimits &&
      other.pendingDays == pendingDays &&
      other.underReviewDays == underReviewDays &&
      other.assignedDays == assignedDays;

  @override
  int get hashCode => Object.hash(pendingDays, underReviewDays, assignedDays);
}
