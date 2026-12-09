/// Lifecycle status of a facility damage report, spanning submission
/// through closure (manuscript §1.2, §1.7 "Maintenance Request Lifecycle";
/// §3.4 duplicate-report and rule-based classification rules).
///
/// The forward path is:
/// `submitted -> underReview -> approved -> assigned -> inProgress ->
/// forReview -> completed -> closed`.
///
/// From [underReview], a report may branch to [merged], [rejected], or
/// [archived] per the duplicate-report handling rules in §3.4. A
/// [submitted] report may also be [merged] straight away (Objective 4.C):
/// a duplicate is usually flagged before anyone starts reviewing it, and
/// making the administrator open it to start a review only to close it
/// would add a step that decides nothing. From
/// [forReview], a report may be sent back to [inProgress] for rework; the
/// source documents describe review and completion narratively but do not
/// specify whether rework is allowed, so this transition is a reasonable
/// addition documented in docs/architecture_decisions.md pending
/// confirmation.
enum ReportStatus {
  /// Newly created by a requestor; not yet reviewed.
  submitted,

  /// Under GSU Administrator review for classification and duplicate
  /// detection.
  underReview,

  /// Reviewed and confirmed as a legitimate, non-duplicate concern.
  approved,

  /// A work order has been created and assigned to personnel.
  assigned,

  /// Maintenance personnel are actively working the assigned work order.
  inProgress,

  /// Its work order is on hold, with a reason the requestor sees
  /// (2026-12-05).
  onHold,

  /// Work has been performed and is awaiting Administrator sign-off.
  forReview,

  /// Sign-off given; maintenance work is finished.
  completed,

  /// Terminal: fully closed after completion (and any post-service
  /// feedback has been collected).
  closed,

  /// Terminal: consolidated into another report as a duplicate.
  merged,

  /// Terminal: dismissed as invalid, unrelated, or out of GSU scope.
  rejected,

  /// Terminal: withdrawn from active tracking without being resolved.
  archived;

  static const Map<ReportStatus, Set<ReportStatus>>
  _allowedTransitions = <ReportStatus, Set<ReportStatus>>{
    ReportStatus.submitted: {ReportStatus.underReview, ReportStatus.merged},
    ReportStatus.underReview: {
      ReportStatus.approved,
      ReportStatus.merged,
      ReportStatus.rejected,
      ReportStatus.archived,
      // Back to Pending: a review started by mistake (2026-12-10).
      ReportStatus.submitted,
    },
    // Back to Under Review: the approval undone, before anyone is
    // assigned (2026-12-10).
    ReportStatus.approved: {ReportStatus.assigned, ReportStatus.underReview},
    ReportStatus.assigned: {ReportStatus.inProgress},
    ReportStatus.inProgress: {ReportStatus.forReview, ReportStatus.onHold},
    ReportStatus.onHold: {ReportStatus.inProgress},
    ReportStatus.forReview: {ReportStatus.completed, ReportStatus.inProgress},
    // Closed once rated; back in progress when GSU reopens it for
    // rework (2026-12-05).
    ReportStatus.completed: {ReportStatus.closed, ReportStatus.inProgress},
    ReportStatus.closed: <ReportStatus>{},
    ReportStatus.merged: <ReportStatus>{},
    ReportStatus.rejected: <ReportStatus>{},
    ReportStatus.archived: <ReportStatus>{},
  };

  /// Whether a report currently in this status may transition to [next].
  bool canTransitionTo(ReportStatus next) =>
      _allowedTransitions[this]?.contains(next) ?? false;

  /// Terminal statuses have no further allowed transitions.
  bool get isTerminal => _allowedTransitions[this]?.isEmpty ?? true;

  /// The value persisted on the `damage_reports/{id}.status` field.
  String get id => name;

  /// User-facing label, confirmed for Objective 2.B. The single source for
  /// status wording — widgets read this rather than keeping their own map.
  ///
  /// Two differ from the enum name on purpose: `submitted` reads PENDING
  /// (the mockups' "NEW" state, as 2.A already shipped it), and `completed`
  /// reads COMPLETED where the mockups say "RESOLVED".
  String get label => switch (this) {
    ReportStatus.submitted => 'PENDING',
    ReportStatus.underReview => 'UNDER REVIEW',
    ReportStatus.approved => 'APPROVED',
    ReportStatus.assigned => 'ASSIGNED',
    ReportStatus.inProgress => 'IN PROGRESS',
    ReportStatus.onHold => 'ON HOLD',
    ReportStatus.forReview => 'FOR REVIEW',
    ReportStatus.completed => 'COMPLETED',
    ReportStatus.closed => 'CLOSED',
    ReportStatus.merged => 'MERGED',
    ReportStatus.rejected => 'REJECTED',
    ReportStatus.archived => 'ARCHIVED',
  };

  /// The status's one name in running text, filters and tooltips
  /// (2026-12-01): "Under Review", where [label] is the chip's capitals.
  String get title => switch (this) {
    ReportStatus.submitted => 'Pending',
    ReportStatus.underReview => 'Under Review',
    ReportStatus.approved => 'Approved',
    ReportStatus.assigned => 'Assigned',
    ReportStatus.inProgress => 'In Progress',
    ReportStatus.onHold => 'On Hold',
    ReportStatus.forReview => 'For Review',
    ReportStatus.completed => 'Completed',
    ReportStatus.closed => 'Closed',
    ReportStatus.merged => 'Merged',
    ReportStatus.rejected => 'Rejected',
    ReportStatus.archived => 'Archived',
  };

  /// How the faculty and staff app's progress timeline names this status
  /// (Objective 3.B): plain words for the person who filed the report,
  /// where [label] is the administrator's vocabulary. Wording agreed for
  /// 3.B; the design's timeline shows only sample text.
  String get timelineLabel => switch (this) {
    ReportStatus.submitted => 'Report received',
    ReportStatus.underReview => 'Under review',
    ReportStatus.approved => 'Approved',
    ReportStatus.assigned => 'Personnel assigned',
    ReportStatus.inProgress => 'Work started',
    ReportStatus.onHold => 'On hold',
    // The words of the steps GSU's forms name (2026-12-05).
    ReportStatus.forReview => 'Work submitted for review',
    ReportStatus.completed => 'Approved and signed off',
    ReportStatus.closed => 'Rated',
    ReportStatus.merged => 'Merged with an existing report',
    ReportStatus.rejected => 'Not accepted',
    ReportStatus.archived => 'Archived',
  };

  /// Still in the administrator's hands or being worked — everything short
  /// of finished or discarded.
  bool get isOpen => switch (this) {
    ReportStatus.submitted ||
    ReportStatus.underReview ||
    ReportStatus.approved ||
    ReportStatus.assigned ||
    ReportStatus.inProgress ||
    ReportStatus.onHold ||
    ReportStatus.forReview => true,
    ReportStatus.completed ||
    ReportStatus.closed ||
    ReportStatus.merged ||
    ReportStatus.rejected ||
    ReportStatus.archived => false,
  };

  /// Where the report stands from the requestor's side — the three stages
  /// the faculty and staff app shows (Objective 3.A), and the same three
  /// colours the admin console's chips use.
  ReportProgress get progress => switch (this) {
    ReportStatus.submitted ||
    ReportStatus.underReview => ReportProgress.pending,
    ReportStatus.approved ||
    ReportStatus.assigned ||
    ReportStatus.inProgress ||
    ReportStatus.onHold ||
    ReportStatus.forReview => ReportProgress.inProgress,
    ReportStatus.completed || ReportStatus.closed => ReportProgress.completed,
    ReportStatus.merged ||
    ReportStatus.rejected ||
    ReportStatus.archived => ReportProgress.closedOut,
  };

  static ReportStatus fromId(String id) => ReportStatus.values.firstWhere(
    (status) => status.id == id,
    orElse: () => throw ArgumentError.value(id, 'id', 'Unknown ReportStatus'),
  );
}

/// [ReportStatus] collapsed to the stages a requestor follows: awaiting the
/// administrator, being worked, finished — and [closedOut] for a report
/// that ended without the work being done (merged into another, rejected,
/// archived). The eleven statuses are the administrator's vocabulary; this
/// is the faculty and staff app's.
enum ReportProgress {
  pending('Pending'),
  inProgress('In Progress'),
  completed('Completed'),
  closedOut('Closed');

  const ReportProgress(this.label);

  /// As the faculty and staff app writes it — "In Progress" (Figma
  /// `169:1251`; the home screen's "In-progress" is the same stage).
  final String label;
}
