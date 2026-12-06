import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/enums/report_status.dart';
import '../../../core/utils/result.dart';
import '../data/models/damage_report.dart';

/// Mobile-specific grouping of report statuses for the faculty home screen's
/// 2×2 overview grid (Objective 7, Phase 3). Groups reports into four buckets
/// that represent the faculty's journey through the system.
enum MobileReportGroup {
  pending('Pending', Icons.pending_actions_rounded),
  inProgress('In Progress', Icons.build_rounded),
  forConfirmation('For Confirmation', Icons.check_circle_outline_rounded),
  completed('Completed', Icons.done_all_rounded);

  const MobileReportGroup(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Which statuses belong to this group.
  bool contains(ReportStatus status) => switch (this) {
    MobileReportGroup.pending => [
      ReportStatus.submitted,
      ReportStatus.underReview,
    ].contains(status),
    MobileReportGroup.inProgress => [
      ReportStatus.approved,
      ReportStatus.assigned,
      ReportStatus.inProgress,
      ReportStatus.onHold,
    ].contains(status),
    MobileReportGroup.forConfirmation => status == ReportStatus.forReview,
    MobileReportGroup.completed => [
      ReportStatus.completed,
      ReportStatus.closed,
    ].contains(status),
  };
}

/// The faculty's reports grouped for the mobile home screen (Objective 7,
/// Phase 3): four buckets representing their journey, plus closed-out reports
/// (rejected, merged, archived) which don't appear in the overview.
@immutable
class MobileReportOverview {
  const MobileReportOverview({
    required this.pending,
    required this.inProgress,
    required this.forConfirmation,
    required this.completed,
  });

  factory MobileReportOverview.of(Iterable<DamageReport> reports) {
    final counts = <MobileReportGroup, int>{
      for (final group in MobileReportGroup.values) group: 0,
    };

    for (final report in reports) {
      // Skip closed-out reports (rejected, merged, archived)
      if (report.isArchived || report.status == ReportStatus.archived) {
        continue;
      }
      if (report.status == ReportStatus.rejected ||
          report.status == ReportStatus.merged) {
        continue;
      }

      // Group the report
      for (final group in MobileReportGroup.values) {
        if (group.contains(report.status)) {
          counts[group] = counts[group]! + 1;
          break;
        }
      }
    }

    return MobileReportOverview(
      pending: counts[MobileReportGroup.pending]!,
      inProgress: counts[MobileReportGroup.inProgress]!,
      forConfirmation: counts[MobileReportGroup.forConfirmation]!,
      completed: counts[MobileReportGroup.completed]!,
    );
  }

  final int pending;
  final int inProgress;
  final int forConfirmation;
  final int completed;

  /// The total across all groups (should equal active reports).
  int get total => pending + inProgress + forConfirmation + completed;

  /// All groups as a list for iteration.
  List<(MobileReportGroup, int)> get groups => [
    (MobileReportGroup.pending, pending),
    (MobileReportGroup.inProgress, inProgress),
    (MobileReportGroup.forConfirmation, forConfirmation),
    (MobileReportGroup.completed, completed),
  ];
}
