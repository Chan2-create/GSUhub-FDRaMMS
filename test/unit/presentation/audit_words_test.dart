import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/audit/presentation/audit_words.dart';

/// What the Audit Log calls a record, and what an entry says: never the
/// database's own code (2026-12-16).
void main() {
  const code = 'SnHtPYO8oR01tFJD2bp8';

  AuditLogEntry entry(
    String type, {
    String id = code,
    String said = 'Something changed',
    Map<String, dynamic>? changes,
  }) => AuditLogEntry(
    id: 'a1',
    actorId: 'admin-1',
    actorName: 'Ana Cruz',
    action: AuditAction.created,
    entityType: type,
    entityId: id,
    description: said,
    changes: changes,
    timestamp: DateTime.utc(2026, 12, 16),
  );

  setUp(() => DisplayId.remember('repcode', 'DR-2026-0042'));
  tearDown(DisplayId.forgetAll);

  test('a record with a number is called by it', () {
    expect(
      auditRecordName(entry(TableNames.damageReports, id: 'repcode')),
      'Report #DR-2026-0042',
    );
    expect(
      auditRecordName(entry(TableNames.workOrders, id: 'wo-0002')),
      'Work order #WO-0002',
    );
    // A task and an accomplishment report, by their work order's.
    for (final (type, kind) in [
      (TableNames.tasks, 'Tasks'),
      (TableNames.accomplishmentReports, 'Accomplishment reports'),
    ]) {
      expect(
        auditRecordName(entry(type, changes: {'workOrderId': 'wo-0003'})),
        '$kind #WO-0003',
      );
    }
  });

  test('one without a number is called by its kind only', () {
    for (final (type, kind) in [
      (TableNames.tools, 'Tool'),
      (TableNames.toolRequests, 'Tool request'),
      (TableNames.toolLoans, 'Tool loan'),
      (TableNames.facilities, 'Room'),
      (TableNames.users, 'Account'),
    ]) {
      expect(auditRecordName(entry(type)), kind);
    }
  });

  test('"created from report" names the report, old entries too', () {
    expect(
      auditDescription(
        entry(
          TableNames.workOrders,
          said: 'Work order created from report repcode',
        ),
      ),
      'Work order created from report #DR-2026-0042',
    );
    expect(
      auditDescription(
        entry(TableNames.tools, said: 'Sent the drill to repair'),
      ),
      'Sent the drill to repair',
    );
  });

  test('a report\'s status change reads like a work order\'s', () {
    // The database writes a report's statuses in capitals and a work
    // order's in words, so one history read "PENDING to UNDER REVIEW"
    // above "Pending to In Progress" (2026-12-20).
    String said(String text) =>
        auditDescription(entry(TableNames.damageReports, said: text));

    expect(
      said('Status changed from PENDING to UNDER REVIEW'),
      'Status changed from Pending to Under Review',
    );
    expect(
      said('Status changed from FOR REVIEW to COMPLETED'),
      'Status changed from For Review to Completed',
    );
    // A work order's already reads so; other wording is left alone.
    expect(
      said('Status changed from Pending to In Progress'),
      'Status changed from Pending to In Progress',
    );
    expect(said('Sent the TV to repair'), 'Sent the TV to repair');
  });
}
