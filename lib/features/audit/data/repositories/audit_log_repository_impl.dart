import 'package:supabase/supabase.dart'
    show CountOption, PostgrestFilterBuilder, PostgrestList;

import '../../../../core/data/row_record.dart';
import '../../../../core/data/supabase_repository.dart';
import '../../../../core/enums/audit_action.dart';
import '../../../../core/utils/result.dart';
import '../models/audit_log_entry.dart';
import '../models/audit_page.dart';
import 'audit_log_repository.dart';

/// Supabase-backed [AuditLogRepository] (Objective 1).
///
/// Read-only here. Every entry is written by the database function that
/// makes the change it records, in the same transaction, under the
/// caller's own name; nobody can update or delete one (the table refuses
/// it, owner included). Administrators read them under row level security.
class AuditLogRepositoryImpl extends SupabaseRepository
    implements AuditLogRepository {
  const AuditLogRepositoryImpl({
    required super.client,
    required super.guard,
    super.live,
  });

  static const String _table = 'audit_logs';

  /// Entries are not written on their own: one that recorded no change, or
  /// a change made some other way, would make the trail say something
  /// that did not happen.
  @override
  Future<Result<String>> record(AuditLogEntry entry) =>
      SupabaseRepository.unsupported('AuditLogRepository.record');

  @override
  Future<Result<List<AuditLogEntry>>> getForEntity({
    required String entityType,
    required String entityId,
    int limit = 50,
  }) => getMany(
    query: client
        .from(_table)
        .select()
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .order('timestamp')
        .limit(limit),
    convert: AuditLogEntry.fromRecord,
  );

  @override
  Future<Result<List<AuditLogEntry>>> getForActor(
    String actorId, {
    int limit = 50,
  }) => getMany(
    query: client
        .from(_table)
        .select()
        .eq('actor_id', actorId)
        .order('timestamp')
        .limit(limit),
    convert: AuditLogEntry.fromRecord,
  );

  @override
  Future<Result<List<AuditLogEntry>>> query({
    AuditAction? action,
    String? entityType,
    DateTime? from,
    DateTime? to,
    int limit = 100,
  }) {
    var built = client.from(_table).select();
    if (action != null) built = built.eq('action', action.id);
    if (entityType != null) built = built.eq('entity_type', entityType);
    if (from != null) {
      built = built.gte('timestamp', SupabaseRepository.time(from)!);
    }
    if (to != null) {
      built = built.lte('timestamp', SupabaseRepository.time(to)!);
    }
    return getMany(
      query: built.order('timestamp').limit(limit),
      convert: AuditLogEntry.fromRecord,
    );
  }

  @override
  Stream<Result<List<AuditLogEntry>>> watchRecent({int limit = 100}) =>
      watchMany(
        stream: liveRows(
          _table,
          (rows) => rows.order('timestamp').limit(limit),
        ),
        convert: AuditLogEntry.fromRecord,
      );

  /// The filters and the page are applied by the database: `range()` for
  /// the rows and an exact count for the total, in one request. LiveSync
  /// reads it again when an entry is added, so the page stays live. The
  /// rows and the count travel as one row, which is what LiveSync carries.
  @override
  Stream<Result<AuditPage>> watchPage(AuditPageQuery query) => guard.stream(
    live
        .watchRows(
          tables: {_table},
          fetch: () async {
            final response =
                await _filtered(client.from(_table).select(), query)
                    .order('timestamp')
                    .range(query.offset, query.offset + query.limit - 1)
                    .count(CountOption.exact);
            return [
              {'total': response.count, 'rows': response.data},
            ];
          },
        )
        .map((wrapped) {
          final page = wrapped.single;
          return AuditPage(
            entries: [
              for (final row in page['rows'] as List)
                AuditLogEntry.fromRecord(
                  RowRecord.fromRow(row as Map<String, dynamic>),
                ),
            ],
            total: page['total'] as int,
          );
        }),
  );

  static PostgrestFilterBuilder<PostgrestList> _filtered(
    PostgrestFilterBuilder<PostgrestList> rows,
    AuditPageQuery query,
  ) {
    var built = rows;
    if (query.action case final action?) {
      built = built.eq('action', action.id);
    }
    if (query.actorId case final actorId?) {
      built = built.eq('actor_id', actorId);
    }
    if (query.from case final from?) {
      built = built.gte('timestamp', SupabaseRepository.time(from)!);
    }
    final term = query.term;
    if (term.isNotEmpty) {
      // [AuditPageQuery.term] has none of the characters the filter
      // syntax reserves; * is PostgREST's wildcard.
      built = built.or(
        [
          'description.ilike.*$term*',
          'actor_name.ilike.*$term*',
          'entity_id.ilike.*$term*',
          if (query.idTerm case final id?) 'entity_id.ilike.*$id*',
        ].join(','),
      );
    }
    return built;
  }
}
