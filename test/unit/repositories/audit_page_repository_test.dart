import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/data/live_sync.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/errors/supabase_error_mapper.dart';
import 'package:gsuhub/core/services/supabase/supabase_call_guard.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_page.dart';
import 'package:gsuhub/features/audit/data/repositories/audit_log_repository_impl.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

import '../../support/test_app_config.dart';

class _SilentChannel implements ChangeChannel {
  @override
  Future<void> close() async {}
}

/// The Audit Log's page is cut by the database (2026-12-01): the request
/// carries the filters and the range, and asks for an exact count.
void main() {
  late List<http.BaseRequest> requests;
  late SupabaseClient client;
  late LiveSync live;
  late AuditLogRepositoryImpl repository;

  setUp(() {
    requests = [];
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      accessToken: () async => 'token',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode([
            {
              'id': 'a1',
              'actor_id': 'u-1',
              'actor_name': 'Ana Reyes',
              'action': 'created',
              'entity_type': 'damage_reports',
              'entity_id': 'r-1',
              'description': 'Filed a report',
              'changes': null,
              'timestamp': '2026-12-01T08:00:00+00:00',
            },
          ]),
          200,
          headers: {
            'content-type': 'application/json',
            // PostgREST's answer to an exact count over a range.
            'content-range': '25-25/61',
          },
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    live = LiveSync(
      openChannel: ({required onChange, required onStatus}) => _SilentChannel(),
      isTransient: SupabaseErrorMapper.isRetryable,
    );
    addTearDown(live.dispose);
    repository = AuditLogRepositoryImpl(
      client: client,
      guard: SupabaseCallGuard(testAppConfig()),
      live: live,
    );
  });

  test(
    'one request: filters, newest first, the range, an exact count',
    () async {
      final page = await repository
          .watchPage(
            AuditPageQuery(
              limit: 25,
              offset: 25,
              action: AuditAction.created,
              actorId: 'u-1',
              from: DateTime.utc(2026, 11, 2),
              search: '#DR-K3MPQ9',
            ),
          )
          .first;

      final AuditPage(:entries, :total) = (page as Success<AuditPage>).value;
      expect(total, 61);
      expect(entries.single.description, 'Filed a report');

      final request = requests.single;
      final query = request.url.queryParameters;
      expect(request.url.path, '/rest/v1/audit_logs');
      expect(query['action'], 'eq.created');
      expect(query['actor_id'], 'eq.u-1');
      expect(query['timestamp'], startsWith('gte.2026-11-02'));
      expect(query['order'], 'timestamp.desc.nullslast');
      expect(query['offset'], '25');
      expect(query['limit'], '25');
      expect(
        query['or'],
        '(description.ilike.*dr-k3mpq9*,actor_name.ilike.*dr-k3mpq9*,'
        'entity_id.ilike.*dr-k3mpq9*,entity_id.ilike.*k3mpq9*)',
      );
      expect(request.headers['Prefer'], contains('count=exact'));
    },
  );

  test('without a search there is no or filter', () async {
    await repository.watchPage(const AuditPageQuery(limit: 25)).first;
    expect(requests.single.url.queryParameters.containsKey('or'), isFalse);
  });
}
