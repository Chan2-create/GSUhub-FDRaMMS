import '../../../core/constants/table_names.dart';
import '../../../core/utils/display_id.dart';
import '../data/models/audit_log_entry.dart';

/// How a record's kind reads in the Audit Log.
String auditRecordLabel(String entityType) => switch (entityType) {
  TableNames.damageReports => 'Report',
  TableNames.workOrders => 'Work order',
  TableNames.users => 'Account',
  TableNames.inventoryItems => 'Material',
  TableNames.materialRequests => 'Material request',
  TableNames.tools => 'Tool',
  TableNames.toolRequests => 'Tool request',
  TableNames.toolLoans => 'Tool loan',
  TableNames.facilities => 'Room',
  TableNames.assets => 'Equipment',
  _ =>
    entityType.isEmpty
        ? 'Record'
        : entityType[0].toUpperCase() +
              entityType.substring(1).replaceAll('_', ' '),
};

/// The record an entry is about: its kind, and its number when it has one
/// (a report, a work order, a material request; a task or an
/// accomplishment report by its work order's).
///
/// The rest have no number, only the database's own code
/// (`SnHtPYO8oR01tFJD2bp8`), which named nothing to anybody. Since
/// 2026-12-16 only the kind is shown: the description beside it says which
/// tool, room or person.
String auditRecordName(AuditLogEntry entry) {
  final kind = auditRecordLabel(entry.entityType);
  final number = switch (entry.entityType) {
    TableNames.damageReports => DisplayId.report(entry.entityId),
    TableNames.workOrders => DisplayId.workOrder(entry.entityId),
    TableNames.materialRequests => DisplayId.materialRequest(entry.entityId),
    TableNames.tasks ||
    TableNames.accomplishmentReports => switch (entry.changes?['workOrderId']) {
      final String id => DisplayId.workOrder(id),
      _ => null,
    },
    _ => null,
  };
  return number == null ? kind : '$kind $number';
}

/// What an entry says, with the report's number in place of the database
/// code in "Work order created from report …" (2026-12-16), and a
/// report's statuses in words, as a work order's are: "from PENDING to
/// UNDER REVIEW" reads "from Pending to Under Review" (2026-12-20). The
/// log itself is never rewritten, so old entries read right too.
String auditDescription(AuditLogEntry entry) => entry.description
    .replaceFirstMapped(
      _createdFrom,
      (match) => '${match[1]}${DisplayId.report(match[2]!)}',
    )
    .replaceFirstMapped(
      _statusInCapitals,
      (match) =>
          'Status changed from ${_words(match[1]!)} '
          'to ${_words(match[2]!)}',
    );

final RegExp _createdFrom = RegExp(
  r'^(Work order created from report )([A-Za-z0-9_-]+)$',
);

final RegExp _statusInCapitals = RegExp(
  r'^Status changed from ([A-Z][A-Z ]*[A-Z]) to ([A-Z][A-Z ]*[A-Z])$',
);

/// "UNDER REVIEW" → "Under Review".
String _words(String capitals) => capitals
    .split(' ')
    .map((word) => word[0] + word.substring(1).toLowerCase())
    .join(' ');
