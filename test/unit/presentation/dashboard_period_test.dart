import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';

/// The dashboard's period (calendar periods since 2026-12-10) and the
/// Damage Reports address a dashboard card opens.
void main() {
  // A Tuesday.
  final now = DateTime(2026, 12, 1, 15, 30);

  group('the period', () {
    test('daily runs from midnight and is compared with yesterday', () {
      const today = DashboardPeriod(DashboardRange.daily);
      expect(today.startOf(now), DateTime(2026, 12));
      expect(today.endOf(now), DateTime(2026, 12, 2));
      expect(today.includes(DateTime(2026, 12, 1, 0, 5), now), isTrue);
      // Later today counts too: a clock behind the server hides nothing.
      expect(today.includes(DateTime(2026, 12, 1, 23, 50), now), isTrue);
      expect(today.includes(DateTime(2026, 11, 30, 23, 55), now), isFalse);
      expect(
        today.includesPrevious(DateTime(2026, 11, 30, 23, 55), now),
        isTrue,
      );
      expect(today.previousLabel, 'yesterday');
      expect(today.describe(now), 'Today');
    });

    test('weekly runs Monday to Sunday', () {
      const week = DashboardPeriod(DashboardRange.weekly);
      expect(week.startOf(now), DateTime(2026, 11, 30));
      expect(week.endOf(now), DateTime(2026, 12, 7));
      expect(week.previousStartOf(now), DateTime(2026, 11, 23));
      expect(week.previousLabel, 'last week');
      expect(week.describe(now), 'Nov 30 – Dec 6, 2026');
    });

    test('monthly, quarterly and yearly follow the calendar', () {
      const month = DashboardPeriod(DashboardRange.monthly);
      expect(month.startOf(now), DateTime(2026, 12));
      expect(month.endOf(now), DateTime(2027));
      expect(month.previousStartOf(now), DateTime(2026, 11));
      expect(month.describe(now), 'December 2026');
      expect(month.previousLabel, 'last month');

      const quarter = DashboardPeriod(DashboardRange.quarterly);
      expect(quarter.startOf(now), DateTime(2026, 10));
      expect(quarter.endOf(now), DateTime(2027));
      expect(quarter.previousStartOf(now), DateTime(2026, 7));
      expect(quarter.describe(now), 'Q4 2026 (Oct – Dec)');

      const year = DashboardPeriod(DashboardRange.yearly);
      expect(year.startOf(now), DateTime(2026));
      expect(year.previousStartOf(now), DateTime(2025));
      expect(year.describe(now), '2026');
      expect(year.previousLabel, 'last year');
    });

    test('stepping back reaches past periods, and forward stops at the '
        'current one', () {
      const month = DashboardPeriod(DashboardRange.monthly);
      expect(month.canStepForward(now), isFalse);

      final october = month.step(-1, now).step(-1, now);
      expect(october.startOf(now), DateTime(2026, 10));
      expect(october.isCurrent, isFalse);
      expect(october.canStepForward(now), isTrue);
      expect(october.previousLabel, 'the month before');
      expect(october.describe(now), 'October 2026');
      expect(october.includes(DateTime(2026, 10, 31, 23), now), isTrue);
      expect(october.includes(DateTime(2026, 11), now), isFalse);

      expect(october.step(2, now), month);

      final q1 = const DashboardPeriod(DashboardRange.quarterly).step(-3, now);
      expect(q1.describe(now), 'Q1 2026 (Jan – Mar)');
      final lastYear = const DashboardPeriod(DashboardRange.yearly)
          .step(-1, now);
      expect(lastYear.describe(now), '2025');
    });

    test("a chosen day shows its period; today's is the current one", () {
      const day = DashboardPeriod(DashboardRange.daily);
      final picked = day.containing(DateTime(2026, 11, 18), now);
      expect(picked.describe(now), 'Wed, Nov 18, 2026');
      expect(picked.previousLabel, 'the day before');
      expect(day.containing(DateTime(2026, 12), now), day);

      const week = DashboardPeriod(DashboardRange.weekly);
      expect(
        week.containing(DateTime(2026, 11, 18), now).startOf(now),
        DateTime(2026, 11, 16),
      );
    });

    test('a custom range covers its last day, compared with as many days '
        'before, and steps by its length', () {
      final custom = DashboardPeriod(
        DashboardRange.custom,
        customDays: DateTimeRange(
          start: DateTime(2026, 11),
          end: DateTime(2026, 11, 10),
        ),
      );
      expect(custom.includes(DateTime(2026, 11, 10, 23), now), isTrue);
      expect(custom.includes(DateTime(2026, 11, 11, 0, 1), now), isFalse);
      expect(custom.includesPrevious(DateTime(2026, 10, 25), now), isTrue);
      expect(custom.includesPrevious(DateTime(2026, 10, 21), now), isFalse);
      expect(custom.previousLabel, 'the previous 10 days');
      expect(custom.describe(now), 'Nov 1 – 10, 2026');
      expect(custom.step(-1, now).startOf(now), DateTime(2026, 10, 22));
      expect(custom.canStepForward(now), isTrue);
    });

    test('remembered as text; anything unreadable is this month, and the '
        'choices before 2026-12-10 open as their nearest', () {
      for (final period in [
        const DashboardPeriod(DashboardRange.daily),
        const DashboardPeriod(DashboardRange.quarterly),
        DashboardPeriod(
          DashboardRange.custom,
          customDays: DateTimeRange(
            start: DateTime(2026, 11),
            end: DateTime(2026, 11, 30),
          ),
        ),
      ]) {
        expect(DashboardPeriod.decode(period.encode()), period);
      }
      // A past period is not remembered: the dashboard opens on today's.
      expect(
        const DashboardPeriod(DashboardRange.monthly).step(-1, now).encode(),
        'monthly',
      );
      expect(DashboardPeriod.decode(null), DashboardPeriod.fallback);
      expect(DashboardPeriod.decode('fortnightly'), DashboardPeriod.fallback);
      expect(DashboardPeriod.decode('custom:nope'), DashboardPeriod.fallback);
      expect(DashboardPeriod.fallback.range, DashboardRange.monthly);
      expect(DashboardPeriod.decode('today').range, DashboardRange.daily);
      expect(DashboardPeriod.decode('last7').range, DashboardRange.weekly);
      expect(DashboardPeriod.decode('last30').range, DashboardRange.monthly);
    });

    test('the choice is kept per browser', () {
      final storage = MemoryBrowserStorage();
      final container = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);

      expect(container.read(dashboardPeriodProvider), DashboardPeriod.fallback);
      container
          .read(dashboardPeriodProvider.notifier)
          .set(const DashboardPeriod(DashboardRange.weekly));
      expect(storage.values[DashboardPeriodController.storageKey], 'weekly');

      final reopened = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(reopened.dispose);
      expect(
        reopened.read(dashboardPeriodProvider).range,
        DashboardRange.weekly,
      );
    });

    test('storage that fails reads as nothing remembered', () {
      final container = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(_Broken())],
      );
      addTearDown(container.dispose);
      expect(container.read(dashboardPeriodProvider), DashboardPeriod.fallback);
      container
          .read(dashboardPeriodProvider.notifier)
          .set(const DashboardPeriod(DashboardRange.daily));
      expect(
        container.read(dashboardPeriodProvider).range,
        DashboardRange.daily,
      );
    });
  });

  group('the Work Order Reports address', () {
    test('a view and its query string are the same thing', () {
      final view = ReportsView(
        statuses: {ReportStatus.submitted, ReportStatus.underReview},
        submittedFrom: DateTime(2026, 11, 1, 8),
        archived: true,
        page: 2,
      );
      final query = view.toQuery();
      expect(query['status'], 'submitted,underReview');
      expect(query['page'], '3');
      expect(ReportsView.fromQuery(query), view);
      expect(const ReportsView().toQuery(), isEmpty);
    });

    test('nonsense in the address is ignored, not an error', () {
      final view = ReportsView.fromQuery({
        'status': 'bogus,approved',
        'priority': 'urgent',
        'from': 'yesterday',
        'page': '-4',
      });
      expect(view.statuses, {ReportStatus.approved});
      expect(view.priority, isNull);
      expect(view.submittedFrom, isNull);
      expect(view.page, 0);
    });
  });
}

class _Broken implements BrowserStorage {
  @override
  String? read(String key) => throw StateError('blocked');

  @override
  void write(String key, String value) => throw StateError('full');
}
