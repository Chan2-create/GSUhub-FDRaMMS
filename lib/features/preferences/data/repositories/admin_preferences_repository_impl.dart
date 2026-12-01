import '../../../../core/data/supabase_repository.dart';
import '../../../../core/utils/result.dart';
import '../models/admin_preferences.dart';
import 'admin_preferences_repository.dart';

/// Supabase-backed [AdminPreferencesRepository] (2026-12-02). Row level
/// security shows each administrator only their own rows, so the reads
/// here need no filter of their own.
class AdminPreferencesRepositoryImpl extends SupabaseRepository
    implements AdminPreferencesRepository {
  const AdminPreferencesRepositoryImpl({
    required super.client,
    required super.guard,
    super.live,
  });

  static const String _preferences = 'admin_preferences';
  static const String _filters = 'saved_report_filters';

  @override
  Stream<Result<AdminPreferences>> watchMine() => guard.stream(
    liveRows(_preferences).map(
      (rows) => rows.isEmpty
          ? AdminPreferences.empty
          : AdminPreferences(
              (rows.first['data'] as Map<String, dynamic>?) ?? const {},
            ),
    ),
  );

  @override
  Future<Result<void>> setPreference(String key, Object? value) =>
      rpc('set_admin_preference', {'key': key, 'value': value});

  @override
  Stream<Result<List<SavedReportFilter>>> watchSavedFilters() => guard.stream(
    liveRows(
      _filters,
      (rows) => rows.order('created_at', ascending: true),
    ).map((rows) => [for (final row in rows) SavedReportFilter.fromRow(row)]),
  );

  @override
  Future<Result<String>> saveFilter(String name, Map<String, String> query) =>
      rpcOnce<String>('save_report_filter', {'name': name, 'query': query});

  @override
  Future<Result<void>> removeFilter(String id) =>
      rpc('remove_report_filter', {'id': id});

  @override
  Future<Result<WeeklySummary>> weeklySummaryPreview() => guard.call(() async {
    final json = await client.rpc<Map<String, dynamic>>(
      'weekly_summary_preview',
      params: const <String, Object?>{},
    );
    return WeeklySummary.fromJson(json);
  });
}
