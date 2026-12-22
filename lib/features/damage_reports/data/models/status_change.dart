import '../../../../core/constants/damage_categories.dart';
import '../../../../core/data/data_record.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/enums/user_role.dart';
import '../../../../core/utils/record_converters.dart';

/// One step of a report's progress: an entry of
/// `damage_reports/{reportId}/status_history` (Objective 3.B).
///
/// Written in the same transaction as the status change it records, so the
/// requestor's timeline cannot disagree with the report. The same moves are
/// in `audit_logs`, but requestors cannot read those, and a work order's
/// moves are logged against the work order rather than the report.
///
/// DERIVED — the manuscript asks for "real-time status monitoring" (§1.5)
/// without saying how progress is stored. See docs/data_dictionary.md.
/// A step on a report's timeline that is not a status move (2026-12-05):
/// the technician's diagnosis, the requestor's answer to "is it fixed?".
/// Stored in the history's status column under these names.
///
/// The material steps (2026-12-22) are stored in the history's step column
/// instead, with the report's own status in the status column: an older
/// app, which reads every status as a [ReportStatus], still reads them.
enum TimelineEvent {
  diagnosed('Diagnosis recorded', ReportStatus.inProgress),
  confirmed('Confirmed by requestor', ReportStatus.completed),
  notFixed('Requestor says not fixed', ReportStatus.completed),
  waitingForMaterials(
    'Waiting for materials',
    ReportStatus.inProgress,
    inStepColumn: true,
  ),
  materialsReady(
    'Materials ready',
    ReportStatus.inProgress,
    inStepColumn: true,
  );

  const TimelineEvent(this.label, this.during, {this.inStepColumn = false});

  /// How the timeline names it.
  final String label;

  /// The report's status while it happens. For a step kept in the step
  /// column the entry carries the real one.
  final ReportStatus during;

  /// Stored in the history's step column, not its status column.
  final bool inStepColumn;

  String get id => name;

  static TimelineEvent? fromId(String id) =>
      TimelineEvent.values.where((event) => event.id == id).firstOrNull;
}

class StatusChange {
  StatusChange({
    required this.id,
    required this.status,
    required this.changedAt,
    required this.changedBy,
    this.note,
    this.personnelName,
    this.personnelSpecialization,
    this.rescheduledTo,
    this.event,
    this.changedByRole,
    this.changedByName,
  }) {
    RecordConverters.validateNotBlank(changedBy, 'changedBy');
  }

  factory StatusChange.fromRecord(DataRecord record) {
    final data = record.fields;
    final statusEvent = TimelineEvent.fromId(
      RecordConverters.require<String>(data, 'status'),
    );
    // A step this app does not know yet reads as its status, as an older
    // app reads every step.
    final stepEvent = switch (RecordConverters.optional<String>(data, 'step')) {
      final id? => TimelineEvent.fromId(id),
      null => null,
    };
    final role = RecordConverters.optional<String>(data, 'changedByRole');
    return StatusChange(
      id: record.id,
      event: statusEvent ?? stepEvent,
      status:
          statusEvent?.during ??
          RecordConverters.requireEnum(data, 'status', ReportStatus.fromId),
      changedByRole: UserRole.values
          .where((value) => value.id == role)
          .firstOrNull,
      changedByName: RecordConverters.optional<String>(data, 'changedByName'),
      changedAt: RecordConverters.requireDate(data, 'changedAt'),
      changedBy: RecordConverters.require<String>(data, 'changedBy'),
      note: RecordConverters.optional<String>(data, 'note'),
      personnelName: RecordConverters.optional<String>(data, 'personnelName'),
      personnelSpecialization: RecordConverters.optionalEnum(
        data,
        'personnelSpecialization',
        DamageCategory.fromId,
      ),
      rescheduledTo: RecordConverters.optionalDate(data, 'rescheduledTo'),
    );
  }

  final String id;

  /// The status the report moved to.
  final ReportStatus status;

  /// Server time of the move.
  final DateTime changedAt;

  /// The uid of whoever made the move. The rules require it to be the
  /// writer.
  final String changedBy;

  /// What the requestor is told beyond the status itself: the reason a
  /// report was rejected.
  final String? note;

  /// Who will do the work, on an `assigned` entry. Kept here because a
  /// requestor cannot read other people's accounts or the work order, and
  /// the detail screen names the assigned personnel (Figma `169:1048`).
  final String? personnelName;

  /// That person's trade, on an `assigned` entry.
  final DamageCategory? personnelSpecialization;

  /// Set on an entry that moved the work to a later date rather than the
  /// report to another status (2026-11-26): the report stays [status],
  /// waiting until then, and [note] says why.
  final DateTime? rescheduledTo;

  /// Set on a row that records a step, not a move (2026-12-05); [status]
  /// is then the report's status at the time.
  final TimelineEvent? event;

  /// The role of whoever made the entry, when they made it (2026-12-22).
  /// Null for an entry GSUhub made itself, and for one written before the
  /// database kept it.
  final UserRole? changedByRole;

  /// The technician's name, on an entry a technician made. Never an
  /// administrator's: the requestor is told "GSU".
  final String? changedByName;

  /// Whether GSUhub made the entry itself: a repair confirmed because the
  /// requestor did not answer in time (`auto_confirm`, 2026-12-05).
  bool get isAutomatic => changedBy == systemActor;

  /// Who the database says made an entry nobody made.
  static const String systemActor = 'system';

  /// Whether this entry is a rescheduling, not a move.
  bool get isReschedule => rescheduledTo != null;

  Map<String, dynamic> toFields() {
    final event = this.event;
    final inStep = event != null && event.inStepColumn;
    return {
      'status': inStep ? status.id : event?.id ?? status.id,
      'changedAt': changedAt,
      'changedBy': changedBy,
      'note': note,
      'personnelName': personnelName,
      'personnelSpecialization': personnelSpecialization?.id,
      'rescheduledTo': rescheduledTo,
      if (inStep) 'step': event.id,
      'changedByRole': ?changedByRole?.id,
      'changedByName': ?changedByName,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatusChange &&
          other.id == id &&
          other.status == status &&
          other.changedAt == changedAt &&
          other.changedBy == changedBy &&
          other.note == note &&
          other.personnelName == personnelName &&
          other.personnelSpecialization == personnelSpecialization &&
          other.rescheduledTo == rescheduledTo &&
          other.event == event &&
          other.changedByRole == changedByRole &&
          other.changedByName == changedByName;

  @override
  int get hashCode => Object.hash(
    id,
    status,
    changedAt,
    changedBy,
    note,
    personnelName,
    personnelSpecialization,
    rescheduledTo,
    event,
    changedByRole,
    changedByName,
  );

  @override
  String toString() =>
      'StatusChange(id: $id, status: $status, changedAt: $changedAt)';
}
