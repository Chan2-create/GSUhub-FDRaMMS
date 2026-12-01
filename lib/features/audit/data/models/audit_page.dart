import '../../../../core/enums/audit_action.dart';
import 'audit_log_entry.dart';

/// What one page of the Audit Log asks the database for (2026-12-01):
/// the filters, applied there rather than to what comes back, and which
/// rows. The trail only grows, so it is read a page at a time with
/// `range()` instead of in full.
class AuditPageQuery {
  const AuditPageQuery({
    required this.limit,
    this.action,
    this.actorId,
    this.from,
    this.search = '',
    this.offset = 0,
  });

  final AuditAction? action;
  final String? actorId;

  /// The start of the period; null for all time.
  final DateTime? from;

  /// Matched against what was done, who did it, and the record's id
  /// (as stored, or as the console shows it: `#DR-K3MPQ9`).
  final String search;

  final int offset;
  final int limit;

  /// The search as the database is given it: lower case, without the
  /// characters a PostgREST filter reserves (`,` `(` `)` `"` `\` `*` `%`
  /// `:`), and without the `#` the console puts before an id.
  String get term => search
      .toLowerCase()
      .replaceAll(RegExp(r'[,()"\\*%:#]'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  /// The id inside a shown one: `dr-k3mpq9` → `k3mpq9`, since an auto id is
  /// shown as its first characters after a prefix. Null when [term] is
  /// not of that shape.
  String? get idTerm =>
      RegExp(r'^(dr|wo|rq)-([a-z0-9]+)$').firstMatch(term)?.group(2);

  /// Whether [entry] passes the filters: the database's rule, for the
  /// fakes that stand in for it.
  bool matches(AuditLogEntry entry) {
    if (action != null && entry.action != action) return false;
    if (actorId != null && entry.actorId != actorId) return false;
    if (from != null && entry.timestamp.isBefore(from!)) return false;
    final t = term;
    if (t.isEmpty) return true;
    final id = entry.entityId.toLowerCase();
    return entry.description.toLowerCase().contains(t) ||
        entry.actorName.toLowerCase().contains(t) ||
        id.contains(t) ||
        (idTerm != null && id.contains(idTerm!));
  }

  /// The page of [all] this asks for, newest first, as the database
  /// answers it.
  AuditPage pageOf(Iterable<AuditLogEntry> all) {
    final matching = [
      for (final entry in all)
        if (matches(entry)) entry,
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return AuditPage(
      entries: matching.skip(offset).take(limit).toList(),
      total: matching.length,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AuditPageQuery &&
      other.action == action &&
      other.actorId == actorId &&
      other.from == from &&
      other.search == search &&
      other.offset == offset &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(action, actorId, from, search, offset, limit);
}

/// One page of the trail, newest first, and how many entries match.
class AuditPage {
  const AuditPage({required this.entries, required this.total});

  final List<AuditLogEntry> entries;
  final int total;
}
