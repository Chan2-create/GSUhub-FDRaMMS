import 'package:flutter/material.dart';

import '../../../core/enums/report_status.dart';
import '../data/models/damage_report.dart';

/// Mobile-specific grouping of reports for the faculty home screen's 2×2
/// overview grid (Objective 7, Phase 3): four buckets that represent the
/// faculty's journey through the system.
///
/// **For Confirmation** is what waits for the faculty's own answer to "Is
/// it fixed?" ([DamageReport.awaitsConfirmation]). Until 2026-12-16 it was
/// the work GSU was still checking, which the faculty can do nothing about;
/// that is In Progress here, as the report's own chip says.
enum MobileReportGroup {
  pending('Pending', Icons.pending_actions_rounded),
  inProgress('In Progress', Icons.build_rounded),
  forConfirmation('For Confirmation', Icons.check_circle_outline_rounded),
  completed('Completed', Icons.done_all_rounded);

  const MobileReportGroup(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The group [report] is counted in, or null for one closed out without
  /// a repair (rejected, merged, archived).
  static MobileReportGroup? of(DamageReport report) {
    if (report.isArchived) return null;
    return switch (report.status) {
      ReportStatus.submitted || ReportStatus.underReview => pending,
      ReportStatus.approved ||
      ReportStatus.assigned ||
      ReportStatus.inProgress ||
      ReportStatus.onHold ||
      ReportStatus.forReview => inProgress,
      ReportStatus.completed =>
        report.awaitsConfirmation ? forConfirmation : completed,
      ReportStatus.closed => completed,
      ReportStatus.rejected ||
      ReportStatus.merged ||
      ReportStatus.archived => null,
    };
  }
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
      final group = MobileReportGroup.of(report);
      if (group != null) counts[group] = counts[group]! + 1;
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
