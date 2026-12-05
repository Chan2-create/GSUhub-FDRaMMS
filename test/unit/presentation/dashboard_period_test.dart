import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;

/// The dashboard's period (2026-12-01) and the Damage Reports address a
/// dashboard card opens.
void main() {
  final now = DateTime(2026, 12, 1, 15, 30);

  group('the period', () {
    test('today runs from midnight and is compared with yesterday', () {
      const today = DashboardPeriod(DashboardRange.today);
      expect(today.startOf(now), DateTime(2026, 12));
      expect(today.includes(DateTime(2026, 12, 1, 0, 5), now), isTrue);
      expect(today.includes(DateTime(2026, 11, 30, 23, 55), now), isFalse);
      expect(
        today.includesPrevious(DateTime(2026, 11, 30, 23, 55), now),
        isTrue,
      );
      expect(today.previousLabel, 'yesterday');
    });

    test('7 and 30 days are the Analytics windows', () {
      const week = DashboardPeriod(DashboardRange.last7);
      expect(week.startOf(now), now.subtract(const Duration(days: 7)));
      expect(week.previousStartOf(now), now.subtract(const Duration(days: 14)));
      expect(week.previousLabel, 'last week');
      expect(
        const DashboardPeriod(DashboardRange.last30).previousLabel,
        'last month',
      );
    });

    test('a custom range covers its last day, compared with as many days '
        'before', () {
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
    });

    test('remembered as text, and anything unreadable is 30 days', () {
      for (final period in [
        const DashboardPeriod(DashboardRange.today),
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
      expect(DashboardPeriod.decode(null), DashboardPeriod.fallback);
      expect(DashboardPeriod.decode('weekly'), DashboardPeriod.fallback);
      expect(DashboardPeriod.decode('custom:nope'), DashboardPeriod.fallback);
      expect(DashboardPeriod.fallback.range, DashboardRange.last30);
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
          .set(const DashboardPeriod(DashboardRange.last7));
      expect(storage.values[DashboardPeriodController.storageKey], 'last7');

      final reopened = ProviderContainer(
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(reopened.dispose);
      expect(
        reopened.read(dashboardPeriodProvider).range,
        DashboardRange.last7,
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
          .set(const DashboardPeriod(DashboardRange.today));
      expect(
        container.read(dashboardPeriodProvider).range,
        DashboardRange.today,
      );
    });
  });

  group('the Damage Reports address', () {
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
