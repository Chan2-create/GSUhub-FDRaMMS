import '../../core/routing/route_paths.dart';
import '../../core/utils/display_id.dart';
import '../../features/damage_reports/data/models/damage_report.dart';
import '../../features/facilities/data/models/building.dart';
import '../../features/user_management/data/models/app_user.dart';
import '../../features/work_orders/data/models/work_order.dart';

/// The groups the header's search answers in (2026-12-01), in the order
/// they are listed.
enum SearchGroup {
  reports('Reports'),
  workOrders('Work orders'),
  buildings('Buildings'),
  people('People');

  const SearchGroup(this.label);

  final String label;
}

/// One answer: what it is, a line about it, and where it leads.
class SearchHit {
  const SearchHit({
    required this.group,
    required this.title,
    required this.subtitle,
    required this.path,
    this.personnelSearch,
  });

  final SearchGroup group;
  final String title;
  final String subtitle;

  /// The page it opens.
  final String path;

  /// For a utility person: the Personnel page opens searching for them.
  final String? personnelSearch;
}

/// Everything in the console matching [query], grouped (2026-12-01):
/// reports by number, title, location or reporter; work orders by number,
/// title or location; buildings by name; people (reporters and utility
/// personnel) by name or email. At most [perGroup] in each group. What
/// it searches is what the console already shows the administrator, so
/// it finds nothing they could not open.
List<SearchHit> searchConsole(
  String query, {
  required List<DamageReport> reports,
  required List<WorkOrder> workOrders,
  required List<Building> buildings,
  required List<AppUser> personnel,
  int perGroup = 5,
}) {
  final term = query.trim().toLowerCase();
  if (term.length < 2) return const [];
  bool hit(Iterable<String?> fields) =>
      fields.any((field) => field?.toLowerCase().contains(term) ?? false);

  final hits = <SearchHit>[];

  for (final report
      in reports
          .where(
            (r) => hit([
              DisplayId.report(r.id),
              r.id,
              r.title,
              r.facilityName,
              r.locationDescription,
              r.reporterName,
            ]),
          )
          .take(perGroup)) {
    hits.add(
      SearchHit(
        group: SearchGroup.reports,
        title: '${DisplayId.report(report.id)} · ${report.title}',
        subtitle: [
          ?report.facilityName ?? report.locationDescription,
          report.reporterName,
        ].join(' · '),
        path: RoutePaths.adminReportDetailFor(report.id),
      ),
    );
  }

  for (final workOrder
      in workOrders
          .where(
            (w) =>
                hit([DisplayId.workOrder(w.id), w.id, w.title, w.facilityName]),
          )
          .take(perGroup)) {
    hits.add(
      SearchHit(
        group: SearchGroup.workOrders,
        title: '${DisplayId.workOrder(workOrder.id)} · ${workOrder.title}',
        subtitle: workOrder.facilityName ?? '',
        path: RoutePaths.adminWorkOrderDetailFor(workOrder.id),
      ),
    );
  }

  for (final building in buildings.where((b) => hit([b.name])).take(perGroup)) {
    hits.add(
      SearchHit(
        group: SearchGroup.buildings,
        title: building.name,
        subtitle: 'Damage reports in this building',
        path: RoutePaths.adminReportsWith({'building': building.id}),
      ),
    );
  }

  final people = <SearchHit>[];
  for (final person in personnel.where((p) => hit([p.fullName, p.email]))) {
    people.add(
      SearchHit(
        group: SearchGroup.people,
        title: person.fullName,
        subtitle: 'Utility personnel · ${person.email}',
        path: RoutePaths.adminPersonnel,
        personnelSearch: person.fullName,
      ),
    );
  }
  final reporters = {
    for (final report in reports)
      if (hit([report.reporterName])) report.reporterName,
  };
  for (final name in reporters) {
    people.add(
      SearchHit(
        group: SearchGroup.people,
        title: name,
        subtitle: 'Reporter · their damage reports',
        path: RoutePaths.adminReportsWith({'q': name}),
      ),
    );
  }
  hits.addAll(people.take(perGroup));

  return hits;
}
