import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../../core/utils/result.dart';
import '../data/models/admin_preferences.dart';

/// The signed-in administrator's preferences, live (2026-12-02).
final adminPreferencesStreamProvider = StreamProvider<Result<AdminPreferences>>(
  (ref) => ref.watch(adminPreferencesRepositoryProvider).watchMine(),
);

/// The preferences in force: the saved ones, or none while they load, if
/// they cannot be read, or before the migration that keeps them has run.
/// Every preference has a default, so the console works the same without.
final adminPreferencesProvider = Provider<AdminPreferences>(
  (ref) => switch (ref.watch(adminPreferencesStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => AdminPreferences.empty,
  },
);

/// The signed-in administrator's saved Damage Reports filters, live.
final savedReportFiltersProvider =
    StreamProvider<Result<List<SavedReportFilter>>>(
      (ref) =>
          ref.watch(adminPreferencesRepositoryProvider).watchSavedFilters(),
    );
