import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/date_range_filter.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/audit/data/models/audit_page.dart';
import 'package:gsuhub/features/audit/presentation/audit_log_screen.dart';

/// The Audit Log reads one page at a time from the database (2026-12-01).
void main() {
  final now = DateTime(2026, 12, 1, 15, 30);

  AuditLogEntry entry(int n, {String actor = 'Ana', String id = 'r-1'}) =>
      AuditLogEntry(
        id: 'a$n',
        actorId: 'id-$actor',
        actorName: actor,
        action: n.isEven ? AuditAction.created : AuditAction.updated,
        entityType: 'damage_reports',
        entityId: id,
        description: 'Entry $n',
        timestamp: now.subtract(Duration(hours: n)),
      );

  group('AuditPageQuery.term', () {
    test('drops what a PostgREST filter reserves, and the # of an id', () {
      const query = AuditPageQuery(limit: 25, search: '  #DR-K3,(x)"*%:\\ ');
      expect(query.term, 'dr-k3 x');
    });

    test('reads the id out of a shown one', () {
      expect(
        const AuditPageQuery(limit: 1, search: '#DR-K3MPQ9').idTerm,
        'k3mpq9',
      );
      expect(const AuditPageQuery(limit: 1, search: 'leak').idTerm, isNull);
    });
  });

  group('AuditPageQuery.pageOf', () {
    final all = [for (var n = 1; n <= 30; n++) entry(n)];

    test('newest first, one page, and the total that match', () {
      final page = const AuditPageQuery(limit: 25).pageOf(all.reversed);
      expect(page.total, 30);
      expect(page.entries, hasLength(25));
      expect(page.entries.first.description, 'Entry 1');
    });

    test('the second page holds the rest', () {
      final page = const AuditPageQuery(limit: 25, offset: 25).pageOf(all);
      expect(page.entries.map((e) => e.description), [
        for (var n = 26; n <= 30; n++) 'Entry $n',
      ]);
    });

    test('filters by action, person, period and search', () {
      expect(
        const AuditPageQuery(
          limit: 50,
          action: AuditAction.created,
        ).pageOf(all).total,
        15,
      );
      expect(
        AuditPageQuery(
          limit: 50,
          from: now.subtract(const Duration(hours: 5)),
        ).pageOf(all).total,
        5,
      );
      expect(
        const AuditPageQuery(limit: 50, search: 'entry 2').pageOf(all).total,
        11, // 2, and 20 to 29
      );
      expect(
        const AuditPageQuery(limit: 50, actorId: 'id-Ramon').pageOf(all).total,
        0,
      );
    });

    test('finds a record by the id the console shows', () {
      final page = const AuditPageQuery(
        limit: 5,
        search: '#DR-K3MPQ9',
      ).pageOf([entry(1, id: 'k3mpq9abcdefgh'), entry(2)]);
      expect(page.total, 1);
    });
  });

  group('AuditLogView.query', () {
    test('starts the period at midnight, so it holds all day', () {
      const view = AuditLogView(range: DateRangeFilter.last7, page: 2);
      final query = view.query(now);
      expect(query.from, DateTime(2026, 11, 24));
      expect(query.offset, 50);
      expect(query.limit, AuditLogView.pageSize);
      expect(view.query(now.add(const Duration(hours: 3))), query);
    });

    test('all time asks from the beginning', () {
      expect(
        const AuditLogView(range: DateRangeFilter.all).query(now).from,
        isNull,
      );
    });
  });
}
