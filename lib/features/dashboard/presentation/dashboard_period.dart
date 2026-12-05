import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;

import '../../../core/enums/date_range_filter.dart';
import '../../../core/services/storage/browser_storage.dart';

/// The dashboard's period choices (2026-12-01): Today, 7 days, 30 days,
/// or a range picked from the calendar.
enum DashboardRange {
  today('Today'),
  last7('7 days'),
  last30('30 days'),
  custom('Custom');

  const DashboardRange(this.label);

  final String label;

  /// The Analytics filter this choice is, for 7 and 30 days.
  DateRangeFilter? get filter => switch (this) {
    last7 => DateRangeFilter.last7,
    last30 => DateRangeFilter.last30,
    _ => null,
  };
}

/// The period the whole dashboard counts: its stat cards, breakdown,
/// charts, trends and cards all read the same one.
///
/// 7 and 30 days are the Analytics page's own [DateRangeFilter] windows,
/// so the two pages mean the same thing by "the last 30 days". Today runs
/// from local midnight, and is compared with yesterday; a custom range
/// runs from the start of its first day to the end of its last, and is
/// compared with the same number of days before it.
class DashboardPeriod {
  const DashboardPeriod(this.range, {this.customDays});

  /// The default, and the fallback when nothing is remembered.
  static const DashboardPeriod fallback = DashboardPeriod(
    DashboardRange.last30,
  );

  final DashboardRange range;

  /// The picked days, for [DashboardRange.custom].
  final DateTimeRange? customDays;

  /// Start of the period ending at [now].
  DateTime startOf(DateTime now) {
    final local = now.toLocal();
    if (range.filter case final filter?) return filter.startOf(local)!;
    if (range == DashboardRange.custom && customDays != null) {
      return _day(customDays!.start);
    }
    return _day(local);
  }

  /// End of the period: [now], or the end of a custom range's last day.
  DateTime endOf(DateTime now) =>
      range == DashboardRange.custom && customDays != null
      ? _day(customDays!.end).add(const Duration(days: 1))
      : now.toLocal();

  /// Start of the equal-length period just before this one.
  DateTime previousStartOf(DateTime now) {
    if (range.filter case final filter?) {
      return filter.previousStartOf(now.toLocal())!;
    }
    final start = startOf(now);
    return start.subtract(endOf(now).difference(start));
  }

  /// Whether [moment] falls within the period.
  bool includes(DateTime moment, DateTime now) {
    final local = moment.toLocal();
    return !local.isBefore(startOf(now)) && local.isBefore(_endBound(now));
  }

  /// Whether [moment] falls within the period just before this one.
  bool includesPrevious(DateTime moment, DateTime now) {
    final local = moment.toLocal();
    return !local.isBefore(previousStartOf(now)) &&
        local.isBefore(startOf(now));
  }

  // Up to now inclusive: a report filed this second is in "today".
  DateTime _endBound(DateTime now) => range == DashboardRange.custom
      ? endOf(now)
      : now.toLocal().add(const Duration(milliseconds: 1));

  /// How a trend names the previous period: "vs last week".
  String get previousLabel => switch (range) {
    DashboardRange.today => 'yesterday',
    DashboardRange.last7 => 'last week',
    DashboardRange.last30 => 'last month',
    DashboardRange.custom =>
      'the previous ${customDays == null ? '' : '${customDays!.duration.inDays + 1} '}days',
  };

  /// The period in words, for the chip on Damage Reports and tooltips.
  String describe(DateTime now) {
    if (range == DashboardRange.custom && customDays != null) {
      final format = DateFormat('MMM d, y');
      return '${format.format(customDays!.start)} – '
          '${format.format(customDays!.end)}';
    }
    return range.label;
  }

  /// As remembered in the browser: "last30", or "custom:2026-11-01:2026-11-30".
  String encode() {
    if (range == DashboardRange.custom && customDays != null) {
      final format = DateFormat('yyyy-MM-dd');
      return 'custom:${format.format(customDays!.start)}:'
          '${format.format(customDays!.end)}';
    }
    return range.name;
  }

  /// [encode]'s inverse; anything it cannot read is the [fallback].
  static DashboardPeriod decode(String? text) {
    if (text == null) return fallback;
    try {
      if (text.startsWith('custom:')) {
        final parts = text.split(':');
        final start = DateTime.parse(parts[1]);
        final end = DateTime.parse(parts[2]);
        if (end.isBefore(start)) return fallback;
        return DashboardPeriod(
          DashboardRange.custom,
          customDays: DateTimeRange(start: start, end: end),
        );
      }
      final range = DashboardRange.values.byName(text);
      // A custom range with no days is not a period.
      return range == DashboardRange.custom ? fallback : DashboardPeriod(range);
    } on Object {
      return fallback;
    }
  }

  static DateTime _day(DateTime moment) {
    final local = moment.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  bool operator ==(Object other) =>
      other is DashboardPeriod &&
      other.range == range &&
      other.customDays == customDays;

  @override
  int get hashCode => Object.hash(range, customDays);
}

/// The dashboard's period, remembered per browser.
class DashboardPeriodController extends Notifier<DashboardPeriod> {
  static const String storageKey = 'dashboard.period';

  @override
  DashboardPeriod build() {
    try {
      return DashboardPeriod.decode(
        ref.read(browserStorageProvider).read(storageKey),
      );
    } on Object {
      return DashboardPeriod.fallback;
    }
  }

  void set(DashboardPeriod period) {
    state = period;
    try {
      ref.read(browserStorageProvider).write(storageKey, period.encode());
    } on Object {
      // Applies now; it simply will not be remembered.
    }
  }
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodController, DashboardPeriod>(
      DashboardPeriodController.new,
    );

/// The moment the dashboard counts up to. Read once per rebuild, so the
/// counts and the trends agree with each other.
DateTime dashboardNow() => clock.now();
