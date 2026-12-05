import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_typography.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/date_range_filter.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/section_card.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../feedback/data/models/service_feedback.dart';
import '../../feedback/presentation/widgets/star_rating.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_directory_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import 'analytics_providers.dart';

/// One utility person's work in the Analytics period (2026-12-01).
class PersonPerformance {
  const PersonPerformance({
    required this.person,
    required this.open,
    required this.completed,
    this.averageDays,
    this.averageRating,
    this.ratings = 0,
  });

  final AppUser person;

  /// Work orders held now: not completed, not archived (the assignment
  /// panels' count).
  final int open;

  /// Work orders signed off within the period.
  final int completed;

  /// Mean days from the report being filed to the work being signed off,
  /// over [completed] (the resolution time Analytics already reports).
  final double? averageDays;

  /// Mean of the requestors' three ratings, 1 to 5, over their work
  /// orders rated in the period.
  final double? averageRating;
  final int ratings;
}

/// Every active utility person's open work, work finished in [range],
/// average completion time and average rating (2026-12-01), the busiest
/// first.
List<PersonPerformance> personnelPerformance({
  required List<AppUser> people,
  required List<DamageReport> reports,
  required List<WorkOrder> workOrders,
  required List<ServiceFeedback> feedback,
  required DateRangeFilter range,
  required DateTime now,
}) {
  final filed = {for (final report in reports) report.id: report.submittedAt};
  final byWorkOrder = {
    for (final workOrder in workOrders) workOrder.id: workOrder,
  };
  final rows = <PersonPerformance>[];
  for (final person in people) {
    var open = 0;
    final days = <double>[];
    for (final workOrder in workOrders) {
      if (!workOrder.assignedPersonnelIds.contains(person.id)) continue;
      if (!workOrder.isArchived &&
          workOrder.status != WorkOrderStatus.completed) {
        open++;
      }
      final done = workOrder.completedAt;
      if (workOrder.status != WorkOrderStatus.completed ||
          done == null ||
          !range.includes(done, now)) {
        continue;
      }
      final starts = [for (final id in workOrder.reportIds) ?filed[id]];
      final start = starts.isEmpty
          ? workOrder.createdAt
          : starts.reduce((a, b) => a.isBefore(b) ? a : b);
      days.add(done.difference(start).inMinutes / Duration.minutesPerDay);
    }
    final scores = [
      for (final rating in feedback)
        if (byWorkOrder[rating.workOrderId]?.assignedPersonnelIds.contains(
              person.id,
            ) ??
            false)
          (rating.responseTimeRating +
                  rating.serviceQualityRating +
                  rating.overallSatisfactionRating) /
              3,
    ];
    double? mean(List<double> values) =>
        values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
    rows.add(
      PersonPerformance(
        person: person,
        open: open,
        completed: days.length,
        averageDays: mean(days),
        averageRating: mean(scores),
        ratings: scores.length,
      ),
    );
  }
  rows.sort((a, b) {
    final byDone = b.completed.compareTo(a.completed);
    return byDone != 0
        ? byDone
        : a.person.fullName.compareTo(b.person.fullName);
  });
  return rows;
}

/// The ratings given in the Analytics period.
final analyticsFeedbackProvider = FutureProvider.autoDispose
    .family<Result<List<ServiceFeedback>>, DateRangeFilter>((ref, range) {
      final now = DateTime.now();
      return ref
          .watch(feedbackRepositoryProvider)
          .getInRange(from: range.startOf(now) ?? DateTime(2000), to: now);
    });

/// The performance table's rows for the Analytics period.
final personnelPerformanceProvider =
    Provider<AsyncValue<Result<List<PersonPerformance>>>>((ref) {
      final range = ref.watch(analyticsRangeProvider);
      final people = ref.watch(activeStaffProvider);
      final reports = ref.watch(reportsStreamProvider);
      final workOrders = ref.watch(workOrdersStreamProvider);
      // Ratings are a column, not the table: without them the rest shows.
      final feedback = switch (ref.watch(analyticsFeedbackProvider(range))) {
        AsyncData(value: Success(:final value)) => value,
        _ => const <ServiceFeedback>[],
      };
      return people.whenData(
        (peopleResult) => peopleResult.map(
          (list) => personnelPerformance(
            people: list,
            reports: switch (reports) {
              AsyncData(value: Success(:final value)) => value,
              _ => const <DamageReport>[],
            },
            workOrders: switch (workOrders) {
              AsyncData(value: Success(:final value)) => value,
              _ => const <WorkOrder>[],
            },
            feedback: feedback,
            range: range,
            now: DateTime.now(),
          ),
        ),
      );
    });

/// "Utility Personnel Performance" on Analytics (2026-12-01).
class PersonnelPerformanceSection extends ConsumerWidget {
  const PersonnelPerformanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(analyticsRangeProvider);
    return SectionCard(
      title: 'Utility personnel performance',
      subtitle:
          'Open work now, and work finished in the period '
          '(${range.label.toLowerCase()}): how long it took from the report '
          'to sign-off, and how requestors rated it.',
      contentPadding: EdgeInsets.zero,
      child: AsyncValueView<List<PersonPerformance>>(
        value: ref.watch(personnelPerformanceProvider),
        isEmpty: (rows) => rows.isEmpty,
        emptyIcon: Icons.engineering_rounded,
        emptyMessage:
            'No active utility personnel. Approve their accounts in User '
            'Accounts to see their work here.',
        onRetry: () => ref.invalidate(analyticsFeedbackProvider(range)),
        data: (rows) => AppDataTable<PersonPerformance>(
          rows: rows,
          columns: [
            AppTableColumn(
              label: 'Name',
              flex: 2,
              cell: (row) => Text(row.person.fullName, style: AppType.label),
            ),
            AppTableColumn(
              label: 'Trade',
              flex: 2,
              cell: (row) => Text(
                row.person.specialization?.assignedPersonnelLabel ?? '—',
                style: AppType.body,
              ),
            ),
            AppTableColumn(
              label: 'Open now',
              width: 110,
              cell: (row) => Text('${row.open}', style: AppType.body),
            ),
            AppTableColumn(
              label: 'Completed',
              width: 120,
              cell: (row) => Text('${row.completed}', style: AppType.body),
            ),
            AppTableColumn(
              label: 'Avg completion',
              width: 150,
              cell: (row) => Text(
                row.averageDays == null
                    ? '—'
                    : '${row.averageDays!.toStringAsFixed(1)} days',
                style: AppType.body,
              ),
            ),
            AppTableColumn(
              label: 'Avg rating',
              width: 160,
              cell: (row) => Text(
                row.averageRating == null
                    ? 'Not rated'
                    : '${row.averageRating!.toStringAsFixed(1)} of '
                          '${ServiceFeedback.maxRating}, '
                          '${ratingWordForAverage(row.averageRating!)} '
                          '(${row.ratings})',
                style: AppType.body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
