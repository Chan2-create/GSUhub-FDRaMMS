/// Work-order tracking status, matching the four Kanban columns shown in
/// the Admin "Work Order Management" board (manuscript Figure 19):
/// Pending -> In Progress -> For Review -> Completed.
enum WorkOrderStatus {
  /// Created and awaiting personnel to begin work.
  pending,

  /// Actively being worked on by assigned maintenance personnel.
  inProgress,

  /// Paused, with a reason: waiting for parts, access or another trade
  /// (2026-12-05, from GSU's job order form). Back to in progress when it
  /// resumes.
  onHold,

  /// Work performed; awaiting Administrator review before closure.
  forReview,

  /// Reviewed and finished.
  completed;

  static const Map<WorkOrderStatus, Set<WorkOrderStatus>> _allowedTransitions =
      <WorkOrderStatus, Set<WorkOrderStatus>>{
        WorkOrderStatus.pending: {WorkOrderStatus.inProgress},
        WorkOrderStatus.inProgress: {
          WorkOrderStatus.forReview,
          WorkOrderStatus.onHold,
        },
        WorkOrderStatus.onHold: {WorkOrderStatus.inProgress},
        // Rework loop: an Administrator may bounce a work order back to
        // in-progress if the submitted accomplishment report is incomplete.
        // Not explicit in the source manuscript; documented as an assumption
        // in docs/architecture_decisions.md.
        WorkOrderStatus.forReview: {
          WorkOrderStatus.completed,
          WorkOrderStatus.inProgress,
        },
        // Rework (2026-12-05): GSU reopens it when the requestor says it
        // is not fixed.
        WorkOrderStatus.completed: {WorkOrderStatus.inProgress},
      };

  /// Whether a work order currently in this status may transition to
  /// [next].
  bool canTransitionTo(WorkOrderStatus next) =>
      _allowedTransitions[this]?.contains(next) ?? false;

  /// Done: nothing more happens to it unless GSU reopens it for rework.
  bool get isTerminal => this == WorkOrderStatus.completed;

  /// The value persisted on the `work_orders/{id}.status` field.
  String get id => name;

  /// Kanban column heading, as the design writes it.
  String get title => switch (this) {
    WorkOrderStatus.pending => 'Pending',
    WorkOrderStatus.inProgress => 'In Progress',
    WorkOrderStatus.onHold => 'On Hold',
    WorkOrderStatus.forReview => 'For Review',
    WorkOrderStatus.completed => 'Completed',
  };

  /// Chip label — the column heading in the chips' uppercase style.
  String get label => title.toUpperCase();

  static WorkOrderStatus fromId(String id) => WorkOrderStatus.values.firstWhere(
    (status) => status.id == id,
    orElse: () =>
        throw ArgumentError.value(id, 'id', 'Unknown WorkOrderStatus'),
  );
}
