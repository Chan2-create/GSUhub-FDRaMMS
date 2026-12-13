/// Human-readable record numbers for the admin tables and cards.
///
/// Reports and work orders carry a reference number (2026-12-11, the GSU
/// Administrator's choice): DR-2026-0042, WO-2026-0017, given by the
/// database in the order they were filed or raised, year by year
/// (`20261211120000_reference_numbers.sql`). Work orders raised since
/// 2026-12-13 are numbered for the Work Order Form, WOF-A-2026-1001: the
/// code of their room's building, the year and its count from 1001
/// (`20261213160000_work_order_form_numbers.sql`). Each is learned here as its
/// row is read ([remember]), so every screen that names a record by its id
/// shows the number without carrying the record itself.
///
/// Otherwise, as before: a seeded id that already reads well (`rep-0001`)
/// is shown as it is, and a generated one by its first six characters,
/// until its row has been read.
abstract final class DisplayId {
  static final Map<String, String> _numbers = {};

  /// Learns [id]'s reference number, when it has one.
  static void remember(String id, String? refNo) {
    if (refNo != null && refNo.isNotEmpty) _numbers[id] = refNo;
  }

  /// Forgets every number learned, between tests. No Flutter import for
  /// `@visibleForTesting`: tool/seed.dart reaches this file through the
  /// notice models and runs under plain `dart run`, without `dart:ui`.
  static void forgetAll() => _numbers.clear();

  /// `#DR-2026-0042`; `rep-0001` → `#REP-0001`; otherwise an auto id →
  /// `#DR-K3MPQ9`.
  static String report(String id) => _format(id, prefix: 'DR');

  /// `#WOF-A-2026-1001` (`#WO-2026-0017` before 2026-12-13); `wo-0001` →
  /// `#WO-0001`; otherwise an auto id → `#WO-K3MPQ9`.
  static String workOrder(String id) => _format(id, prefix: 'WO');

  /// `rq-0001` → `#RQ-0001`; an auto id → `#RQ-K3MPQ9` (Group 43's
  /// "Request #RQ-982").
  static String materialRequest(String id) => _format(id, prefix: 'RQ');

  /// A short account number for the "ID: 4821-M" line under a person's
  /// name. Auth uids are 28 characters of noise, so the first six are
  /// shown; a seeded id (`seed-personnel-0002`) shows its number.
  static String user(String id) {
    final short = id.contains('-')
        ? id.substring(id.lastIndexOf('-') + 1)
        : (id.length <= _autoIdLength ? id : id.substring(0, _autoIdLength));
    return short.toUpperCase();
  }

  static const int _autoIdLength = 6;

  static String _format(String id, {required String prefix}) {
    // Seeded ids already carry a readable prefix and number, as the
    // database's app.display_id keeps them too.
    if (id.contains('-')) return '#${id.toUpperCase()}';

    final number = prefix == 'RQ' ? null : _numbers[id];
    if (number != null) return '#$number';

    final short = id.length <= _autoIdLength
        ? id
        : id.substring(0, _autoIdLength);
    return '#$prefix-${short.toUpperCase()}';
  }
}
