import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/result.dart';
import '../data/models/work_order.dart';

/// Utility-specific grouping of work order statuses for the home screen's
/// 2×2 overview grid (Objective 7, Phase 4).
enum UtilityWorkGroup {
  assigned('Assigned', Icons.assignment_rounded),
  inProgress('In Progress', Icons.build_rounded),
  forReview('For Review', Icons.check_circle_outline_rounded),
  completed('Completed', Icons.done_all_rounded);

  const UtilityWorkGroup(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Which statuses belong to this group.
  bool contains(WorkOrderStatus status) => switch (this) {
    UtilityWorkGroup.assigned => status == WorkOrderStatus.pending,
    UtilityWorkGroup.inProgress => [
      WorkOrderStatus.inProgress,
      WorkOrderStatus.onHold,
    ].contains(status),
    UtilityWorkGroup.forReview => status == WorkOrderStatus.forReview,
    UtilityWorkGroup.completed => status == WorkOrderStatus.completed,
  };
}

/// Work orders grouped for the utility home screen (Phase 4):
/// four buckets representing their workflow journey.
@immutable
class UtilityWorkOverview {
  const UtilityWorkOverview({
    required this.assigned,
    required this.inProgress,
    required this.forReview,
    required this.completed,
  });

  factory UtilityWorkOverview.of(Iterable<WorkOrder> workOrders) {
    final counts = <UtilityWorkGroup, int>{
      for (final group in UtilityWorkGroup.values) group: 0,
    };

    for (final wo in workOrders) {
      for (final group in UtilityWorkGroup.values) {
        if (group.contains(wo.status)) {
          counts[group] = counts[group]! + 1;
          break;
        }
      }
    }

    return UtilityWorkOverview(
      assigned: counts[UtilityWorkGroup.assigned]!,
      inProgress: counts[UtilityWorkGroup.inProgress]!,
      forReview: counts[UtilityWorkGroup.forReview]!,
      completed: counts[UtilityWorkGroup.completed]!,
    );
  }

  final int assigned;
  final int inProgress;
  final int forReview;
  final int completed;

  int get total => assigned + inProgress + forReview + completed;

  List<(UtilityWorkGroup, int)> get groups => [
    (UtilityWorkGroup.assigned, assigned),
    (UtilityWorkGroup.inProgress, inProgress),
    (UtilityWorkGroup.forReview, forReview),
    (UtilityWorkGroup.completed, completed),
  ];
}
