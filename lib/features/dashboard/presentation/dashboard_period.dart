import 'package:clock/clock.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/storage/browser_storage.dart';

/// The dashboard's period choices (2026-12-10, the GSU Administrator's
/// request): a day, a week, a month, a quarter or a year, each one stepped
/// back through with ‹ › to see what happened then, or a range picked from
/// the calendar. Until 2026-12-10 they were Today, 7 days and 30 days.
enum DashboardRange {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  quarterly('Quarterly'),
  yearly('Yearly'),
  custom('Custom');

  const DashboardRange(this.label);

  final String label;

  /// The unit in words: "day", "week", …; null for a custom range.
  String? get unit => switch (this) {
    daily => 'day',
    weekly => 'week',
    monthly => 'month',
    quarterly => 'quarter',
    yearly => 'year',
    custom => null,
  };
}

/// The period the whole dashboard counts: its key numbers, breakdown,
/// charts, trends, the Report log and the cards all read the same one.
///
/// A calendar period: a day from midnight, a week from Monday, a month,
/// a quarter (January–March, …) or a year, compared with the one before
/// it. [anchor] is a day inside the period shown, so earlier periods can
/// be reviewed; null shows the current one. A custom range runs from the
/// start of its first day to the end of its last, and is compared with the
/// same number of days before it.
class DashboardPeriod {
  const DashboardPeriod(this.range, {this.anchor, this.customDays});

  /// The default, and the fallback when nothing is remembered: this month.
  static const DashboardPeriod fallback = DashboardPeriod(
    DashboardRange.monthly,
  );

  final DashboardRange range;

  /// A day inside the period shown; null for the current period.
  final DateTime? anchor;

  /// The picked days, for [DashboardRange.custom].
  final DateTimeRange? customDays;

  /// Whether this is the day, week, month, quarter or year now running.
  bool get isCurrent => range != DashboardRange.custom && anchor == null;

  /// Start of the period, [now] standing for today.
  DateTime startOf(DateTime now) {
    final day = _day(anchor ?? now);
    return switch (range) {
      DashboardRange.daily => day,
      DashboardRange.weekly => DateTime(
        day.year,
        day.month,
        day.day - (day.weekday - DateTime.monday),
      ),
      DashboardRange.monthly => DateTime(day.year, day.month),
      DashboardRange.quarterly => DateTime(
        day.year,
        (day.month - 1) ~/ 3 * 3 + 1,
      ),
      DashboardRange.yearly => DateTime(day.year),
      DashboardRange.custom =>
        customDays == null ? day : _day(customDays!.start),
    };
  }

  /// End of the period: the midnight after its last day, not included.
  DateTime endOf(DateTime now) {
    final start = startOf(now);
    if (range == DashboardRange.custom) {
      final last = customDays == null ? start : _day(customDays!.end);
      return DateTime(last.year, last.month, last.day + 1);
    }
    return _shift(start, 1);
  }

  /// Start of the period just before this one.
  DateTime previousStartOf(DateTime now) {
    final start = startOf(now);
    if (range == DashboardRange.custom) {
      final days = _daysIn(now);
      return DateTime(start.year, start.month, start.day - days);
    }
    return _shift(start, -1);
  }

  /// Whether [moment] falls within the period.
  bool includes(DateTime moment, DateTime now) {
    final local = moment.toLocal();
    return !local.isBefore(startOf(now)) && local.isBefore(endOf(now));
  }

  /// Whether [moment] falls within the period just before this one.
  bool includesPrevious(DateTime moment, DateTime now) {
    final local = moment.toLocal();
    return !local.isBefore(previousStartOf(now)) &&
        local.isBefore(startOf(now));
  }

  /// The period [by] steps later (negative: earlier): the next or previous
  /// day, week, month, quarter or year, or as many days as a custom range
  /// holds. Back on the current period, [anchor] is null again.
  DashboardPeriod step(int by, DateTime now) {
    if (range == DashboardRange.custom) {
      final days = customDays;
      if (days == null) return this;
      final length = _daysIn(now) * by;
      return DashboardPeriod(
        range,
        customDays: DateTimeRange(
          start: DateTime(
            days.start.year,
            days.start.month,
            days.start.day + length,
          ),
          end: DateTime(days.end.year, days.end.month, days.end.day + length),
        ),
      );
    }
    return containing(_shift(startOf(now), by), now);
  }

  /// The period of this kind holding [day]; the current one when [day]
  /// falls in it.
  DashboardPeriod containing(DateTime day, DateTime now) {
    final current = DashboardPeriod(range);
    final candidate = DashboardPeriod(range, anchor: _day(day));
    return candidate.startOf(now) == current.startOf(now) ? current : candidate;
  }

  /// Whether a later period has begun: none is offered past today.
  bool canStepForward(DateTime now) {
    if (range == DashboardRange.custom) {
      return customDays != null && !endOf(now).isAfter(_day(now));
    }
    return !isCurrent;
  }

  /// How the trends name the period before: "last month", or "the month
  /// before" for a period in the past.
  String get previousLabel {
    if (range == DashboardRange.custom) {
      final days = customDays == null
          ? ''
          : '${customDays!.duration.inDays + 1} ';
      return 'the previous ${days}days';
    }
    if (!isCurrent) return 'the ${range.unit} before';
    return switch (range) {
      DashboardRange.daily => 'yesterday',
      _ => 'last ${range.unit}',
    };
  }

  /// The period in words: "Today", "Mon, Dec 8, 2026", "Dec 7 – 13,
  /// 2026", "December 2026", "Q4 2026 (Oct – Dec)", "2026".
  String describe(DateTime now) {
    final start = startOf(now);
    final last = endOf(now).subtract(const Duration(days: 1));
    switch (range) {
      case DashboardRange.daily:
        return isCurrent ? 'Today' : DateFormat('EEE, MMM d, y').format(start);
      case DashboardRange.weekly:
      case DashboardRange.custom:
        if (range == DashboardRange.custom && customDays == null) {
          return range.label;
        }
        return describeDays(start, last);
      case DashboardRange.monthly:
        return DateFormat('MMMM y').format(start);
      case DashboardRange.quarterly:
        final month = DateFormat('MMM');
        return 'Q${(start.month - 1) ~/ 3 + 1} ${start.year} '
            '(${month.format(start)} – ${month.format(last)})';
      case DashboardRange.yearly:
        return '${start.year}';
    }
  }

  /// "Dec 7 – 13, 2026", "Nov 30 – Dec 6, 2026", "Dec 28, 2026 – Jan 3,
  /// 2027": two days in words, the year once where it can be.
  static String describeDays(DateTime first, DateTime last) {
    if (first == last) return DateFormat('MMM d, y').format(first);
    if (first.year != last.year) {
      final full = DateFormat('MMM d, y');
      return '${full.format(first)} – ${full.format(last)}';
    }
    final end = first.month == last.month
        ? DateFormat('d, y').format(last)
        : DateFormat('MMM d, y').format(last);
    return '${DateFormat('MMM d').format(first)} – $end';
  }

  /// As remembered in the browser: "monthly", or
  /// "custom:2026-11-01:2026-11-30". A period stepped back to is not
  /// remembered: the dashboard opens on the current one.
  String encode() {
    if (range == DashboardRange.custom && customDays != null) {
      final format = DateFormat('yyyy-MM-dd');
      return 'custom:${format.format(customDays!.start)}:'
          '${format.format(customDays!.end)}';
    }
    return range.name;
  }

  /// [encode]'s inverse; anything it cannot read is the [fallback]. The
  /// choices before 2026-12-10 open as their nearest: Today as Daily, 7
  /// days as Weekly, 30 days as Monthly.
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
      final range = switch (text) {
        'today' => DashboardRange.daily,
        'last7' => DashboardRange.weekly,
        'last30' => DashboardRange.monthly,
        _ => DashboardRange.values.byName(text),
      };
      // A custom range with no days is not a period.
      return range == DashboardRange.custom ? fallback : DashboardPeriod(range);
    } on Object {
      return fallback;
    }
  }

  int _daysIn(DateTime now) {
    final start = startOf(now);
    final end = endOf(now);
    return DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  }

  /// [start] moved [by] of this period's unit.
  DateTime _shift(DateTime start, int by) => switch (range) {
    DashboardRange.daily => DateTime(start.year, start.month, start.day + by),
    DashboardRange.weekly => DateTime(
      start.year,
      start.month,
      start.day + 7 * by,
    ),
    DashboardRange.monthly => DateTime(start.year, start.month + by),
    DashboardRange.quarterly => DateTime(start.year, start.month + 3 * by),
    DashboardRange.yearly => DateTime(start.year + by),
    DashboardRange.custom => start,
  };

  static DateTime _day(DateTime moment) {
    final local = moment.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  bool operator ==(Object other) =>
      other is DashboardPeriod &&
      other.range == range &&
      other.anchor == anchor &&
      other.customDays == customDays;

  @override
  int get hashCode => Object.hash(range, anchor, customDays);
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
