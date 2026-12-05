import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../../core/enums/date_range_filter.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../feedback/data/models/service_feedback.dart';
import '../../feedback/presentation/widgets/star_rating.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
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

/// "Utility personnel performance" on Analytics (2026-12-01), restyled
/// 2026-12-05 as a Dashboard card holding the console's table.
class PersonnelPerformanceSection extends ConsumerWidget {
  const PersonnelPerformanceSection({super.key});

  static const double _px = 1 / ShellMetrics.consoleScale;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Name', flex: 30),
    InventoryColumn(
      'Open now',
      flex: 11,
      alignment: AlignmentDirectional.centerEnd,
    ),
    InventoryColumn(
      'Completed',
      flex: 12,
      alignment: AlignmentDirectional.centerEnd,
    ),
    InventoryColumn(
      'Avg completion',
      flex: 15,
      alignment: AlignmentDirectional.centerEnd,
    ),
    InventoryColumn('Avg rating', flex: 22),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(analyticsRangeProvider);
    final value = ref.watch(personnelPerformanceProvider);

    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    final rows = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };

    final List<Widget> children;
    if (failure != null) {
      children = [
        InventoryTableState(
          message: failure,
          icon: ShellIcons.cancelled,
          danger: true,
          action: OutlinedButton(
            onPressed: () => ref.invalidate(analyticsFeedbackProvider(range)),
            style: reportsDeskToolbarButtonStyle(),
            child: const Text('Try again'),
          ),
        ),
      ];
    } else if (rows == null) {
      children = const [InventorySkeletonRows(count: 3)];
    } else if (rows.isEmpty) {
      children = const [
        InventoryTableState(
          icon: ShellIcons.personnel,
          message:
              'No active utility personnel. Approve their accounts in User '
              'Accounts to see their work here.',
        ),
      ];
    } else {
      children = [for (final row in rows) _row(row)];
    }

    return DashboardCard(
      title: 'Utility personnel performance',
      subtitle:
          'Open work now, and work finished in the period '
          '(${range.label.toLowerCase()}): how long it took from the report '
          'to sign-off, and how requestors rated it.',
      contentPadding: EdgeInsets.zero,
      dividerUnderHeader: true,
      child: InventoryTable(
        columns: _columns,
        minWidth: 760,
        children: children,
      ),
    );
  }

  Widget _row(PersonPerformance row) {
    final figures = DashText.body.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final muted = DashColors.toneInk(DashTone.ended);
    final rating = row.averageRating;
    return InventoryTableRow(
      key: ValueKey(row.person.id),
      columns: _columns,
      cells: [
        Row(
          children: [
            InventoryAvatarDot(name: row.person.fullName),
            const SizedBox(width: 10),
            Expanded(
              child: InventoryTwoLine(
                title: row.person.fullName,
                subtitle:
                    row.person.specialization?.assignedPersonnelLabel ?? '—',
              ),
            ),
          ],
        ),
        Text('${row.open}', style: figures),
        Text(
          '${row.completed}',
          style: figures.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          row.averageDays == null
              ? '—'
              : '${row.averageDays!.toStringAsFixed(1)} days',
          style: row.averageDays == null
              ? figures.copyWith(color: muted)
              : figures,
        ),
        rating == null
            ? Text('Not rated', style: DashText.caption.copyWith(color: muted))
            : Row(
                children: [
                  _Stars(rating: rating),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${rating.toStringAsFixed(1)} of '
                      '${ServiceFeedback.maxRating}, '
                      '${ratingWordForAverage(rating)} '
                      '(${row.ratings})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: figures,
                    ),
                  ),
                ],
              ),
      ],
    );
  }
}

/// Five stars, filled to the rating, in the Dashboard's amber.
class _Stars extends StatelessWidget {
  const _Stars({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final on = DashColors.priority(PriorityLevel.high);
    final off = DashColors.trackEmpty;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= ServiceFeedback.maxRating; i++)
            Icon(
              rating >= i - 0.25
                  ? Icons.star_rounded
                  : rating >= i - 0.75
                  ? Icons.star_half_rounded
                  : Icons.star_rounded,
              size: 14 * PersonnelPerformanceSection._px,
              color: rating >= i - 0.75 ? on : off,
            ),
        ],
      ),
    );
  }
}
