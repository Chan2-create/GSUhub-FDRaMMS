import '../../../../core/utils/result.dart';
import '../models/admin_preferences.dart';

/// The signed-in administrator's own preferences and saved filters
/// (2026-12-02). The database answers only with theirs, and takes whose
/// from the sign-in.
abstract interface class AdminPreferencesRepository {
  /// This administrator's preferences, live; empty when none are saved.
  Stream<Result<AdminPreferences>> watchMine();

  /// Sets one preference ([AdminPreferences.reportColumnsKey] and the
  /// rest), or clears it when [value] is null.
  Future<Result<void>> setPreference(String key, Object? value);

  /// This administrator's saved Damage Reports filters, oldest first,
  /// live.
  Stream<Result<List<SavedReportFilter>>> watchSavedFilters();

  /// Saves [query] under [name], replacing one of that name. The id.
  Future<Result<String>> saveFilter(String name, Map<String, String> query);

  Future<Result<void>> removeFilter(String id);

  /// What this week's summary email would say (2026-12-02).
  Future<Result<WeeklySummary>> weeklySummaryPreview();
}
