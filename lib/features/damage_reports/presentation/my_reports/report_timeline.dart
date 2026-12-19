import 'package:flutter/foundation.dart';

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/enums/report_status.dart';
import '../../data/models/damage_report.dart';
import '../../data/models/status_change.dart';

/// One step on the requestor's progress timeline (Objective 3.B).
@immutable
class TimelineEntry {
  const TimelineEntry({
    required this.status,
    required this.at,
    this.note,
    this.personnelName,
    this.personnelSpecialization,
    this.rescheduledTo,
    this.event,
    this.after,
    this.automatic = false,
  });

  factory TimelineEntry.of(StatusChange change) => TimelineEntry(
    status: change.status,
    at: change.changedAt,
    note: change.note,
    personnelName: change.personnelName,
    personnelSpecialization: change.personnelSpecialization,
    rescheduledTo: change.rescheduledTo,
    event: change.event,
    automatic: change.isAutomatic,
  );

  final ReportStatus status;
  final DateTime at;

  /// The administrator's reason, on a rejection.
  final String? note;

  /// Who will do the work, on an assignment.
  final String? personnelName;
  final DamageCategory? personnelSpecialization;

  /// The date the work was moved to, on an entry that rescheduled the
  /// report (2026-11-26) rather than moved it; [note] says why.
  final DateTime? rescheduledTo;

  /// A step, not a move: the diagnosis, the requestor's answer
  /// (2026-12-05).
  final TimelineEvent? event;

  /// The status the report moved from, for a move: "In progress" after
  /// On hold is the work resuming (2026-12-05).
  final ReportStatus? after;

  /// Made by GSUhub, not a person ([StatusChange.isAutomatic]).
  final bool automatic;

  /// The step's name on the timeline. A repair GSUhub confirmed for a
  /// requestor who did not answer says so (2026-12-16), not "by
  /// requestor".
  String get label => event == TimelineEvent.confirmed && automatic
      ? 'Confirmed automatically'
      : event?.label ??
            switch ((status, after)) {
              (ReportStatus.inProgress, ReportStatus.onHold) => 'Resumed',
              (ReportStatus.inProgress, ReportStatus.completed) =>
                'Reopened for rework',
              (ReportStatus.inProgress, ReportStatus.forReview) =>
                'Sent back to finish',
              _ => status.timelineLabel,
            };

  TimelineEntry _after(ReportStatus? previous) => TimelineEntry(
    status: status,
    at: at,
    note: note,
    personnelName: personnelName,
    personnelSpecialization: personnelSpecialization,
    rescheduledTo: rescheduledTo,
    event: event,
    after: previous,
    automatic: automatic,
  );

  @override
  bool operator ==(Object other) =>
      other is TimelineEntry &&
      other.status == status &&
      other.at == at &&
      other.note == note &&
      other.personnelName == personnelName &&
      other.personnelSpecialization == personnelSpecialization &&
      other.rescheduledTo == rescheduledTo &&
      other.event == event &&
      other.after == after &&
      other.automatic == automatic;

  @override
  int get hashCode => Object.hash(
    status,
    at,
    note,
    personnelName,
    personnelSpecialization,
    rescheduledTo,
    event,
    after,
    automatic,
  );

  @override
  String toString() => 'TimelineEntry(${event ?? status} at $at)';
}

/// A report's progress as the requestor sees it: its status history,
/// newest first, and who it was assigned to.
///
/// Built from the report as well as its history, so it holds up where the
/// history is incomplete. Reports filed before 3.B have no history at all,
/// and a report moved before 3.B has entries only from then on: the filing
/// is taken from `submittedAt`, and a current status the history has not
/// reached from `updatedAt` — the server time the move itself was stamped
/// with, so it reads the same as the entry that would have recorded it.
@immutable
class ReportTimeline {
  const ReportTimeline._({required this.entries, required this.assignment});

  factory ReportTimeline.of(DamageReport report, List<StatusChange> history) {
    final steps = [for (final change in history) TimelineEntry.of(change)]
      ..sort((a, b) => a.at.compareTo(b.at));

    if (steps.isEmpty || steps.first.status != ReportStatus.submitted) {
      steps.insert(
        0,
        TimelineEntry(status: ReportStatus.submitted, at: report.submittedAt),
      );
    }
    if (steps.last.status != report.status) {
      steps.add(
        TimelineEntry(
          status: report.status,
          at: report.updatedAt,
          note: report.status == ReportStatus.rejected
              ? report.rejectionReason
              : null,
        ),
      );
    }

    // Each move knows what it moved from: the last move before it, steps
    // (a diagnosis, an answer) aside.
    ReportStatus? previous;
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      steps[i] = step._after(previous);
      if (step.event == null) previous = step.status;
    }

    final newestFirst = steps.reversed.toList(growable: false);
    return ReportTimeline._(
      entries: newestFirst,
      // The newest step that names a technician: the assignment, or a
      // reassignment since (Objective 7.A), which keeps the report's own
      // status and names the new technician.
      assignment: newestFirst
          .where(
            (entry) =>
                entry.status == ReportStatus.assigned ||
                entry.personnelName != null,
          )
          .firstOrNull,
    );
  }

  /// Every step, newest first, as the design's timeline runs (Figma
  /// `169:1064`).
  final List<TimelineEntry> entries;

  /// The latest assignment or reassignment, for the "Assigned Maintenance
  /// Personnel" card (Figma `169:1048`) — null until the report is
  /// assigned.
  final TimelineEntry? assignment;
}
