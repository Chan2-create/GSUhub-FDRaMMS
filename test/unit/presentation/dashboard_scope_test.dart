import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/personnel_availability.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/report_providers.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_providers.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/user_management/presentation/personnel_providers.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/features/work_orders/presentation/work_order_providers.dart';

import '../../support/fake_admin_backend.dart';

/// Every count on the dashboard reads the same reports (2026-12-01): the
/// cards said 10 while the donut said 11, because the donut counted the
/// rejected, merged and archived reports the cards left out.
void main() {
  final now = DateTime.now();

  DamageReport report(
    String id,
    ReportStatus status, {
    DamageCategory category = DamageCategory.electrical,
    PriorityLevel requested = PriorityLevel.medium,
    PriorityLevel? official,
    DateTime? archivedAt,
    DateTime? rescheduledTo,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Report $id',
    description: 'Seeded for test.',
    category: category,
    requestorPriority: requested,
    officialPriority: official,
    status: status,
    archivedAt: archivedAt,
    rescheduledTo: rescheduledTo,
    submittedAt: now.toUtc(),
    updatedAt: now.toUtc(),
  );

  WorkOrder workOrder(
    String id, {
    WorkOrderStatus status = WorkOrderStatus.inProgress,
    int? dueInDays,
    List<String> people = const ['p-busy'],
    DateTime? archivedAt,
    DateTime? completedAt,
  }) => WorkOrder(
    id: id,
    reportIds: ['rep-$id'],
    title: 'Repair $id',
    description: 'Seeded for test.',
    category: DamageCategory.electrical,
    priority: PriorityLevel.medium,
    status: status,
    assignedPersonnelIds: people,
    scheduledFor: dueInDays == null
        ? null
        : DateTime(now.year, now.month, now.day + dueInDays).toUtc(),
    completedAt: completedAt,
    archivedAt: archivedAt,
    createdBy: 'admin-1',
    createdAt: now.subtract(const Duration(days: 30)).toUtc(),
    updatedAt: now.toUtc(),
  );

  Future<ProviderContainer> containerWith({
    List<DamageReport> reports = const [],
    List<WorkOrder> workOrders = const [],
    List<AppUser> personnel = const [],
  }) async {
    final container = ProviderContainer(
      overrides: [
        reportsStreamProvider.overrideWith(
          (ref) => Stream.value(Result.success(reports)),
        ),
        workOrdersStreamProvider.overrideWith(
          (ref) => Stream.value(Result.success(workOrders)),
        ),
        personnelStreamProvider.overrideWith(
          (ref) => Stream.value(Result.success(personnel)),
        ),
      ],
    );
    addTearDown(container.dispose);
    // Keep the streams listened to while the test reads them.
    container
      ..listen(reportsStreamProvider, (_, _) {})
      ..listen(workOrdersStreamProvider, (_, _) {})
      ..listen(personnelStreamProvider, (_, _) {});
    await container.read(reportsStreamProvider.future);
    await container.read(workOrdersStreamProvider.future);
    await container.read(personnelStreamProvider.future);
    return container;
  }

  T valueOf<T>(AsyncValue<Result<T>> value) =>
      value.value!.fold((data) => data, (f) => fail(f.message));

  // One of every counted status, plus a report closed out each way.
  final mixed = [
    report('a', ReportStatus.submitted, category: DamageCategory.plumbing),
    report('b', ReportStatus.underReview),
    report(
      'c',
      ReportStatus.approved,
      rescheduledTo: now.add(const Duration(days: 3)),
    ),
    report('d', ReportStatus.assigned, official: PriorityLevel.high),
    report('e', ReportStatus.inProgress, official: PriorityLevel.critical),
    report('f', ReportStatus.forReview, official: PriorityLevel.low),
    report('g', ReportStatus.completed, official: PriorityLevel.high),
    report('h', ReportStatus.closed, official: PriorityLevel.low),
    // Closed out: not in the total.
    report('x1', ReportStatus.rejected, category: DamageCategory.plumbing),
    report('x2', ReportStatus.merged),
    report('x3', ReportStatus.archived),
    // Archived by an administrator after it was closed: archived, once.
    report('x4', ReportStatus.closed, archivedAt: now.toUtc()),
    // Paused work (2026-12-05): open, so counted.
    report('i', ReportStatus.onHold, official: PriorityLevel.critical),
  ];

  group('one set of reports', () {
    test('the Total card, the donut and the priority chart agree, with a '
        'rejected, a merged and an archived report in the database', () async {
      final container = await containerWith(reports: mixed);

      final counts = valueOf(container.read(dashboardCountsProvider));
      final slices = valueOf(container.read(reportsByCategoryProvider));
      final priorities = valueOf(container.read(reportsByPriorityProvider));

      final donutTotal = slices.fold<int>(0, (sum, s) => sum + s.count);
      final chartTotal = priorities.fold<int>(0, (sum, p) => sum + p.total);

      expect(counts.total, 9);
      expect(donutTotal, counts.total);
      expect(chartTotal, counts.total);
    });

    test('the donut\'s shares are of the same total', () async {
      final container = await containerWith(reports: mixed);
      final slices = valueOf(container.read(reportsByCategoryProvider));

      // a is Plumbing; the rejected x1 is Plumbing too, and not counted.
      final plumbing = slices.singleWhere((s) => s.label == 'Plumbing');
      expect(plumbing.count, 1);
      expect(plumbing.share, 1 / 9);
      expect(
        slices.fold<double>(0, (sum, s) => sum + s.share),
        closeTo(1, 1e-9),
      );
    });

    test('each category says how many no one has acted on yet, and they '
        'add up to Needs review (2026-12-13)', () async {
      final container = await containerWith(reports: mixed);
      final counts = valueOf(container.read(dashboardCountsProvider));
      final slices = valueOf(container.read(reportsByCategoryProvider));

      // a is Plumbing and Pending; b is Electrical and Under Review.
      final plumbing = slices.singleWhere((s) => s.label == 'Plumbing');
      final electrical = slices.singleWhere((s) => s.label == 'Electrical');
      expect(plumbing.category, DamageCategory.plumbing);
      expect(plumbing.notActedOn, 1);
      expect(electrical.notActedOn, 1);
      expect(
        slices.fold<int>(0, (sum, s) => sum + s.notActedOn),
        counts.needsReview,
      );
    });

    test('the rule is one function, read for every report', () {
      expect(DashboardScope.counts(mixed[0]), isTrue);
      expect(DashboardScope.closedOutOf(mixed[8]), ClosedOut.rejected);
      expect(DashboardScope.closedOutOf(mixed[9]), ClosedOut.merged);
      expect(DashboardScope.closedOutOf(mixed[10]), ClosedOut.archived);
      expect(DashboardScope.closedOutOf(mixed[11]), ClosedOut.archived);
      for (final status in ReportStatus.values) {
        final counted = DashboardScope.counts(report('s', status));
        expect(
          counted,
          DashboardScope.counted.contains(status),
          reason: '$status',
        );
      }
    });
  });

  group('the status breakdown', () {
    test(
      'every counted status has a count, and they add up to the total',
      () async {
        final container = await containerWith(reports: mixed);
        final counts = valueOf(container.read(dashboardCountsProvider));

        expect(counts.byStatus.keys, DashboardScope.counted);
        final sum = counts.byStatus.values.fold<int>(0, (a, b) => a + b);
        expect(sum, counts.total);
        for (final status in DashboardScope.counted) {
          expect(counts.byStatus[status], 1, reason: '$status');
        }
      },
    );

    test('closed-out reports are counted apart, each once', () async {
      final container = await containerWith(reports: mixed);
      final counts = valueOf(container.read(dashboardCountsProvider));

      expect(counts.closedOut, {
        ClosedOut.rejected: 1,
        ClosedOut.merged: 1,
        ClosedOut.archived: 2,
      });
    });

    test(
      'a scheduled report is an approved one, noted, not a status',
      () async {
        final container = await containerWith(reports: mixed);
        final counts = valueOf(container.read(dashboardCountsProvider));

        expect(counts.scheduled, 1);
        expect(counts.byStatus[ReportStatus.approved], 1);
      },
    );

    test('an empty database counts zero in every status', () async {
      final container = await containerWith();
      final counts = valueOf(container.read(dashboardCountsProvider));

      expect(counts.total, 0);
      expect(counts.byStatus.values, everyElement(0));
    });
  });

  test('the priority chart keeps open and finished apart', () async {
    final container = await containerWith(reports: mixed);
    final byLevel = {
      for (final p in valueOf(container.read(reportsByPriorityProvider)))
        p.level: p,
    };

    // a, b, c: Medium by the requestor, open, unconfirmed.
    expect(byLevel[PriorityLevel.medium]!.unconfirmed, 3);
    // d open and confirmed; g finished.
    expect(byLevel[PriorityLevel.high]!.confirmed, 1);
    expect(byLevel[PriorityLevel.high]!.finished, 1);
    // f open; h finished.
    expect(byLevel[PriorityLevel.low]!.open, 1);
    expect(byLevel[PriorityLevel.low]!.finished, 1);
  });

  group('overdue', () {
    test('open work orders past their target day, the latest first', () async {
      final container = await containerWith(
        workOrders: [
          workOrder('late2', dueInDays: -2),
          workOrder('late5', dueInDays: -5, status: WorkOrderStatus.pending),
          workOrder('today', dueInDays: 0),
          workOrder('soon', dueInDays: 3),
          workOrder('none'),
          workOrder(
            'done',
            dueInDays: -4,
            status: WorkOrderStatus.completed,
            completedAt: now.subtract(const Duration(days: 1)).toUtc(),
          ),
          workOrder('archived', dueInDays: -6, archivedAt: now.toUtc()),
        ],
      );

      final overdue = valueOf(container.read(overdueWorkOrdersProvider));
      expect(overdue.map((w) => w.id), ['late5', 'late2']);
      expect(overdue.first.daysOverdueAt(now), 5);
      expect(overdue.last.daysOverdueAt(now), 2);
    });

    test('a day late the day after it was due', () {
      final due = workOrder('w', dueInDays: -1);
      expect(due.daysOverdueAt(now), 1);
      expect(workOrder('w', dueInDays: 2).daysOverdueAt(now), 0);
      expect(workOrder('w').daysOverdueAt(now), 0);
    });
  });

  test('workload: every active person, the freest first, counted as the '
      'assignment panels count', () async {
    final container = await containerWith(
      workOrders: [
        workOrder('1', people: ['p-busy']),
        workOrder('2', people: ['p-busy', 'p-one']),
        workOrder('3', people: ['p-busy'], status: WorkOrderStatus.completed),
        workOrder('4', people: ['p-busy'], archivedAt: now.toUtc()),
      ],
      personnel: [
        fakePersonnel(id: 'p-busy', fullName: 'Ana Busy'),
        fakePersonnel(id: 'p-one', fullName: 'Ben One'),
        fakePersonnel(id: 'p-free', fullName: 'Carl Free'),
        fakePersonnel(
          id: 'p-leave',
          fullName: 'Dina Leave',
        ).copyWith(availability: PersonnelAvailability.onLeave),
      ],
    );

    final loads = valueOf(container.read(staffWorkloadProvider));
    expect(loads.map((l) => l.person.fullName), [
      'Carl Free',
      'Ben One',
      'Ana Busy',
      'Dina Leave',
    ]);
    expect(loads.map((l) => l.held.length), [0, 1, 2, 0]);
  });
}
