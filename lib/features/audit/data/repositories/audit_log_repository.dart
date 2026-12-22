import '../../../../core/enums/audit_action.dart';
import '../../../../core/utils/result.dart';
import '../models/audit_log_entry.dart';
import '../models/audit_page.dart';

/// Abstract contract for the append-only `audit_logs` collection
/// (manuscript §3.4, Auditability).
///
/// Like the inventory ledger, the invariant is enforced by the shape of
/// this contract: there is **no update and no delete method**. An audit
/// trail that can be rewritten is not evidence of anything.
///
/// **Interface only** — implementation is 1.C.
abstract interface class AuditLogRepository {
  /// Appends an entry. The only write operation this contract offers.
  Future<Result<String>> record(AuditLogEntry entry);

  /// History for one document, e.g. every change to a given report.
  Future<Result<List<AuditLogEntry>>> getForEntity({
    required String entityType,
    required String entityId,
    int limit = 50,
  });

  /// Everything one user did — the "who changed this" question, asked from
  /// the other direction.
  Future<Result<List<AuditLogEntry>>> getForActor(
    String actorId, {
    int limit = 50,
  });

  /// Filtered query for the Admin activity view.
  Future<Result<List<AuditLogEntry>>> query({
    AuditAction? action,
    String? entityType,
    DateTime? from,
    DateTime? to,
    int limit = 100,
  });

  /// The newest [limit] entries, newest first, read again as entries are
  /// added: the dashboard's recent activity (2026-12-22).
  Stream<Result<List<AuditLogEntry>>> watchRecent({int limit = 100});

  /// One page of the trail for the Audit Log, newest first, with how many
  /// entries match, read again as entries are added (2026-12-01).
  Stream<Result<AuditPage>> watchPage(AuditPageQuery query);
}
