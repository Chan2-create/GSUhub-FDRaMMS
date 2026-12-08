import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/enums/priority_level.dart';
import '../../../core/utils/result.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';

/// What the Map View has to draw: the reports that carry a geo-tag, and
/// how many do not.
///
/// The geo-tag is supplementary (manuscript §1.5, §2 "Geo-Tagging and
/// Location-Based Reporting"): a report is complete without one, so the
/// reports left off the map are counted rather than hidden silently.
class ReportMapData {
  const ReportMapData({required this.located, required this.withoutGeoTag});

  /// Splits [reports] for the map. Archived reports are out of the
  /// console's lists and stay off the map too; finished and discarded
  /// ones join only when [includeFinished] is set.
  factory ReportMapData.from(
    List<DamageReport> reports, {
    required bool includeFinished,
  }) {
    final located = <DamageReport>[];
    var withoutGeoTag = 0;
    for (final report in reports) {
      if (report.isArchived) continue;
      if (!includeFinished && !report.status.isOpen) continue;
      if (report.coordinates == null) {
        withoutGeoTag++;
      } else {
        located.add(report);
      }
    }
    located.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return ReportMapData(
      located: List.unmodifiable(located),
      withoutGeoTag: withoutGeoTag,
    );
  }

  /// Reports with a geo-tag, newest first.
  final List<DamageReport> located;

  /// Reports in the same scope that were filed without a geo-tag.
  final int withoutGeoTag;
}

/// Whether the map also shows reports that are finished or discarded.
/// Off by default: the geo-tag is there "for verification and response"
/// (manuscript §2), and those are the open reports.
class MapFinishedController extends Notifier<bool> {
  @override
  bool build() => false;

  // ignore: avoid_positional_boolean_parameters, a FilterChip's callback
  void set(bool includeFinished) => state = includeFinished;
}

final mapIncludesFinishedProvider =
    NotifierProvider<MapFinishedController, bool>(MapFinishedController.new);

/// The report whose pin is selected, by id; null when none is.
class MapSelectionController extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? reportId) => state = reportId;
}

final selectedMapReportProvider =
    NotifierProvider<MapSelectionController, String?>(
      MapSelectionController.new,
    );

/// The campus map's reports, live from the same feed as the reports
/// table.
final reportMapProvider = Provider<AsyncValue<Result<ReportMapData>>>((ref) {
  final includeFinished = ref.watch(mapIncludesFinishedProvider);
  return ref
      .watch(reportsStreamProvider)
      .whenData(
        (result) => result.map(
          (reports) =>
              ReportMapData.from(reports, includeFinished: includeFinished),
        ),
      );
});

/// Which pins the campus map's key shows (2026-12-08), and whether the key
/// is open. The key's checkboxes filter the map's pins only: never the
/// Damage Reports filters or the list beside the map.
@immutable
class MapPinFilter {
  const MapPinFilter({
    this.priorities = const {
      PriorityLevel.critical,
      PriorityLevel.high,
      PriorityLevel.medium,
      PriorityLevel.low,
    },
    this.buildings = true,
    this.keyOpen,
  });

  /// The priorities whose report pins are drawn, by
  /// [DamageReport.effectivePriority]. All four to begin with.
  final Set<PriorityLevel> priorities;

  /// Whether the building pins are drawn.
  final bool buildings;

  /// Whether the key is open; null until the administrator opens or
  /// closes it, when the map decides by its size.
  final bool? keyOpen;

  /// Whether [report]'s pin is drawn.
  bool shows(DamageReport report) =>
      priorities.contains(report.effectivePriority);

  MapPinFilter _copy({
    Set<PriorityLevel>? priorities,
    bool? buildings,
    bool? keyOpen,
  }) => MapPinFilter(
    priorities: priorities ?? this.priorities,
    buildings: buildings ?? this.buildings,
    keyOpen: keyOpen ?? this.keyOpen,
  );
}

/// [MapPinFilter] for the session: not auto-disposed, so the choice is
/// still there when the administrator comes back to Damage Reports, until
/// the console is reloaded.
class MapPinFilterController extends Notifier<MapPinFilter> {
  @override
  MapPinFilter build() => const MapPinFilter();

  void togglePriority(PriorityLevel level) {
    final priorities = {...state.priorities};
    if (!priorities.remove(level)) priorities.add(level);
    state = state._copy(priorities: priorities);
  }

  void toggleBuildings() => state = state._copy(buildings: !state.buildings);

  // ignore: avoid_positional_boolean_parameters, a toggle's new value
  void setKeyOpen(bool open) => state = state._copy(keyOpen: open);
}

final mapPinFilterProvider =
    NotifierProvider<MapPinFilterController, MapPinFilter>(
      MapPinFilterController.new,
    );
