import 'package:flutter/foundation.dart';

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/enums/user_role.dart';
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
    this.changedBy,
    this.byRole,
    this.byName,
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
    changedBy: change.changedBy,
    byRole: change.changedByRole,
    byName: change.changedByName,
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

  /// Whoever made it: their uid, their role then, and a technician's name
  /// (2026-12-22). Null on a step the page fills in itself (a report from
  /// before 3.B).
  final String? changedBy;
  final UserRole? byRole;
  final String? byName;

  /// A step kept in the history's step column: asked for materials, and
  /// materials ready (2026-12-22). Their note is for older apps, which
  /// show the status instead; this app's label says it all.
  bool get isMaterialStep => event?.inStepColumn ?? false;

  /// Who made the step, as the requestor of [reporterId]'s report is told
  /// (2026-12-22): "You", "GSU" for any administrator (never by name), the
  /// technician by name, and "GSUhub" for what it did itself. Null when
  /// nobody is known.
  String? actorFor(String reporterId) {
    if (automatic) return 'GSUhub';
    final by = changedBy;
    if (by == null) return null;
    if (by == reporterId) return 'You';
    return switch (byRole) {
      UserRole.admin => 'GSU',
      UserRole.maintenancePersonnel => byName ?? 'Utility personnel',
      UserRole.requestor || null => null,
    };
  }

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
    changedBy: changedBy,
    byRole: byRole,
    byName: byName,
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
      other.automatic == automatic &&
      other.changedBy == changedBy &&
      other.byRole == byRole &&
      other.byName == byName;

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
    changedBy,
    byRole,
    byName,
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
      // status and names the new technician. Never a step like "waiting
      // for materials", which may carry Assigned as its status
      // (2026-12-22).
      assignment: newestFirst
          .where(
            (entry) =>
                entry.event == null &&
                (entry.status == ReportStatus.assigned ||
                    entry.personnelName != null),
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

/// The five stages along the top of the requestor's report page
/// (2026-12-22): received, reviewed by GSU, assigned to a technician,
/// being fixed, done. They replace the design's three (`169:1000`:
/// Submitted, Active, Finished), where everything from approval to sign-off
/// read "Active".
enum ReportStage {
  received('Received'),
  reviewed('Reviewed'),
  assigned('Assigned'),
  beingFixed('Being fixed'),
  done('Done');

  const ReportStage(this.label);

  final String label;
}

/// How far a report has come along the [ReportStage]s: the stage reached,
/// and whether it is still [underway] — GSU reviewing it, a technician
/// being chosen, the work being done — rather than finished.
@immutable
class StageProgress {
  const StageProgress(this.stage, {this.underway = false});

  final ReportStage stage;
  final bool underway;

  /// Null for a report that ended without the work: merged into another,
  /// not accepted, or archived. The page says why instead.
  static StageProgress? of(ReportStatus status) => switch (status) {
    ReportStatus.submitted => const StageProgress(ReportStage.received),
    ReportStatus.underReview => const StageProgress(
      ReportStage.reviewed,
      underway: true,
    ),
    ReportStatus.approved => const StageProgress(
      ReportStage.assigned,
      underway: true,
    ),
    ReportStatus.assigned => const StageProgress(ReportStage.assigned),
    ReportStatus.inProgress || ReportStatus.onHold || ReportStatus.forReview =>
      const StageProgress(ReportStage.beingFixed, underway: true),
    ReportStatus.completed ||
    ReportStatus.closed => const StageProgress(ReportStage.done),
    ReportStatus.merged ||
    ReportStatus.rejected ||
    ReportStatus.archived => null,
  };

  @override
  bool operator ==(Object other) =>
      other is StageProgress &&
      other.stage == stage &&
      other.underway == underway;

  @override
  int get hashCode => Object.hash(stage, underway);

  @override
  String toString() =>
      'StageProgress(${stage.name}${underway ? ', underway' : ''})';
}
