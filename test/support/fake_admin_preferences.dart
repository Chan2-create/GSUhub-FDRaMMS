import 'dart:async';

import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/preferences/data/models/admin_preferences.dart';
import 'package:gsuhub/features/preferences/data/repositories/admin_preferences_repository.dart';

/// One administrator's preferences and saved filters, in memory
/// (2026-12-02), with what the database enforces: the known keys only, a
/// name saved twice replaces the first.
class FakeAdminPreferencesRepository implements AdminPreferencesRepository {
  FakeAdminPreferencesRepository({
    Map<String, dynamic>? preferences,
    List<SavedReportFilter>? filters,
    // The first-time tour already seen, unless a test says otherwise: it
    // would cover the page under test.
    bool tourSeen = true,
  }) : _data = {
         if (tourSeen) AdminPreferences.tourSeenAtKey: '2026-01-01T00:00:00Z',
         ...?preferences,
       },
       _filters = [...?filters];

  final Map<String, dynamic> _data;
  final List<SavedReportFilter> _filters;
  int _nextId = 1;

  /// Every preference set, in order: (key, value).
  final calls = <(String, Object?)>[];

  /// A failure every write answers with, when set.
  Failure? failure;

  final _preferenceChanges =
      StreamController<Result<AdminPreferences>>.broadcast();
  final _filterChanges =
      StreamController<Result<List<SavedReportFilter>>>.broadcast();

  Map<String, dynamic> get data => Map.unmodifiable(_data);
  List<SavedReportFilter> get filters => List.unmodifiable(_filters);

  static const _keys = {
    AdminPreferences.reportColumnsKey,
    AdminPreferences.dashboardLayoutKey,
    AdminPreferences.tourSeenAtKey,
    AdminPreferences.weeklySummaryKey,
  };

  @override
  Stream<Result<AdminPreferences>> watchMine() async* {
    yield Result.success(AdminPreferences(Map.of(_data)));
    yield* _preferenceChanges.stream;
  }

  @override
  Future<Result<void>> setPreference(String key, Object? value) async {
    if (failure case final failure?) return Result.failure(failure);
    if (!_keys.contains(key)) {
      return Result.failure(
        ValidationFailure('There is no preference called $key.'),
      );
    }
    calls.add((key, value));
    if (value == null) {
      _data.remove(key);
    } else {
      _data[key] = value;
    }
    _preferenceChanges.add(Result.success(AdminPreferences(Map.of(_data))));
    return const Result.success(null);
  }

  @override
  Stream<Result<List<SavedReportFilter>>> watchSavedFilters() async* {
    yield Result.success(List.of(_filters));
    yield* _filterChanges.stream;
  }

  @override
  Future<Result<String>> saveFilter(
    String name,
    Map<String, String> query,
  ) async {
    if (failure case final failure?) return Result.failure(failure);
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      return const Result.failure(ValidationFailure('Name the saved filter.'));
    }
    final at = _filters.indexWhere((f) => f.name == clean);
    final id = at >= 0 ? _filters[at].id : 'sf-${_nextId++}';
    final saved = SavedReportFilter(id: id, name: clean, query: query);
    if (at >= 0) {
      _filters[at] = saved;
    } else {
      _filters.add(saved);
    }
    _filterChanges.add(Result.success(List.of(_filters)));
    return Result.success(id);
  }

  /// What the preview answers with.
  Result<WeeklySummary> preview = const Result.success(
    WeeklySummary(newReports: 0, completed: 0, overdue: 0, stuck: 0),
  );

  @override
  Future<Result<WeeklySummary>> weeklySummaryPreview() async => preview;

  @override
  Future<Result<void>> removeFilter(String id) async {
    if (failure case final failure?) return Result.failure(failure);
    _filters.removeWhere((f) => f.id == id);
    _filterChanges.add(Result.success(List.of(_filters)));
    return const Result.success(null);
  }
}
