import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/facilities/data/models/building.dart';
import 'package:gsuhub/features/map_view/presentation/report_map.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart' show currentPath;

/// The campus map (2026-11-12; on the Damage Reports page since
/// 2026-11-26, when Map View left the sidebar): the geo-tagged damage
/// reports as pins, each read together with its facility, location
/// description and photos, as the manuscript says a geo-tag is (§2
/// "Geo-Tagging and Location-Based Reporting"), over the buildings pinned
/// on the Facilities page. Over the in-memory backend, with no map tiles
/// fetched.
void main() {
  // On the DOrSU campus: the map stays on it (2026-12-08).
  const library = GeoCoordinates(latitude: 6.93178, longitude: 126.25484);
  const engineering = GeoCoordinates(latitude: 6.93123, longitude: 126.25415);
  const gym = GeoCoordinates(latitude: 6.93105, longitude: 126.25586);

  /// Two open reports with a geo-tag, one open without, one closed with.
  Future<PersonnelHarness> console() async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(
      fakeAdministrator.uid,
      role: UserRole.admin,
      fullName: 'Ramon Dela Cruz',
    );
    await app.data.addReport(
      'rep-1',
      title: 'Leaking pipe',
      locationDescription: 'Second floor, beside the stairs',
      coordinates: engineering,
      submittedAt: DateTime.utc(2026, 11, 2),
    );
    await app.data.addReport(
      'rep-2',
      title: 'Broken window',
      status: ReportStatus.inProgress,
      coordinates: library,
      submittedAt: DateTime.utc(2026, 11, 3),
    );
    await app.data.addReport('rep-3', title: 'Loose handrail');
    await app.data.addReport(
      'rep-4',
      title: 'Dead socket',
      status: ReportStatus.closed,
      coordinates: gym,
    );
    return app;
  }

  /// The Damage Reports page, tall enough to hold the map under the list.
  Future<void> open(
    PersonnelHarness app,
    WidgetTester tester, {
    Size size = const Size(1440, 2600),
  }) => app.pump(tester, start: RoutePaths.adminReports, size: size);

  /// [finder], inside the map's panel only: the reports table above it
  /// names the same places.
  Finder inMap(Finder finder) => find.descendant(
    of: find.byKey(const ValueKey('report-map-panel'), skipOffstage: false),
    matching: finder,
  );

  Future<void> tapInMap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(inMap(finder).first);
    await tester.pumpAndSettle();
    await tester.tap(inMap(finder).first);
    await tester.pumpAndSettle();
  }

  Finder pin(String title) =>
      find.byTooltip('$title, Engineering Building', skipOffstage: false);

  testWidgets('pins the open geo-tagged reports and counts the rest', (
    tester,
  ) async {
    final app = await console();
    await open(app, tester);

    expect(inMap(find.text('2')), findsOneWidget);
    expect(
      find.byTooltip(
        'Leaking pipe, Engineering Building · '
        'Second floor, beside the stairs',
      ),
      findsOneWidget,
    );
    expect(pin('Broken window'), findsOneWidget);
    // Closed, so off the map until asked for; no geo-tag, so never on it.
    expect(pin('Dead socket'), findsNothing);
    expect(pin('Loose handrail'), findsNothing);
    expect(find.text('1 open report has no geo-tag.'), findsOneWidget);
    // Newest first in the list beside the map.
    expect(
      tester.getTopLeft(inMap(find.text('Broken window'))).dy,
      lessThan(tester.getTopLeft(inMap(find.text('Leaking pipe'))).dy),
    );
  });

  testWidgets('finished reports join the map when asked for', (tester) async {
    final app = await console();
    await open(app, tester);

    await tapInMap(
      tester,
      find.widgetWithText(OutlinedButton, 'Finished reports'),
    );

    expect(inMap(find.text('3')), findsOneWidget);
    expect(pin('Dead socket'), findsOneWidget);
    expect(find.text('1 report has no geo-tag.'), findsOneWidget);
  });

  testWidgets('a pin shows what a geo-tag is read with, and leads to the '
      'report', (tester) async {
    final app = await console();
    await open(app, tester);

    await tapInMap(
      tester,
      find.byTooltip(
        'Leaking pipe, Engineering Building · '
        'Second floor, beside the stairs',
      ),
    );

    expect(find.text('Selected report'), findsOneWidget);
    // In the details beside the map, and in the pin's popup (2026-12-08).
    expect(inMap(find.text('#REP-1')), findsNWidgets(2));
    expect(inMap(find.text('Engineering Building')), findsOneWidget);
    expect(inMap(find.text('Second floor, beside the stairs')), findsOneWidget);
    expect(find.text('6.93123, 126.25415'), findsOneWidget);
    expect(find.text('No photos were attached.'), findsOneWidget);

    await tapInMap(tester, find.widgetWithText(FilledButton, 'Open report'));
    expect(currentPath(tester), RoutePaths.adminReportDetailFor('rep-1'));
  });

  testWidgets('the list selects a pin too, and gives the list back', (
    tester,
  ) async {
    final app = await console();
    await open(app, tester);

    await tapInMap(tester, find.text('Broken window'));
    expect(find.text('Selected report'), findsOneWidget);
    expect(find.text('6.93178, 126.25484'), findsOneWidget);

    await tapInMap(tester, find.text('All reports'));
    expect(find.text('Reports on the map'), findsOneWidget);
    expect(find.text('Selected report'), findsNothing);
  });

  testWidgets('says so when no report has a geo-tag', (tester) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.addReport('rep-3', title: 'Loose handrail');
    await open(app, tester);

    expect(
      find.text('No open reports have a geo-tag to show.'),
      findsOneWidget,
    );
    expect(inMap(find.byTooltip('Zoom in')), findsNothing);
    expect(find.text('Reports on the map'), findsNothing);
  });

  testWidgets('fits a phone: the reports go under the map', (tester) async {
    final app = await console();
    await open(app, tester, size: const Size(360, 3600));

    expect(
      tester.getTopLeft(find.text('Reports on the map')).dy,
      greaterThan(tester.getBottomLeft(find.byType(ReportMap)).dy),
    );
    // Each row starts at the card's left edge, under its heading: not
    // centred in the card.
    expect(
      tester.getTopLeft(inMap(find.text('Broken window'))).dx,
      tester.getTopLeft(find.text('Reports on the map')).dx,
    );
  });

  testWidgets('the map is whole on Work Order Reports, and the old Map View '
      'address lands there (2026-11-26)', (tester) async {
    final app = await console();
    await app.pump(
      tester,
      start: RoutePaths.adminMapView,
      size: const Size(1440, 2600),
    );

    expect(currentPath(tester), RoutePaths.adminReports);
    final title = find.text('Campus map');
    expect(title, findsOneWidget);
    // Interactive: its zoom controls, and no way off to another page.
    expect(inMap(find.byTooltip('Zoom in')), findsOneWidget);
    expect(inMap(find.byTooltip('Zoom out')), findsOneWidget);
    expect(find.text('Open Map View'), findsNothing);
    expect(find.text('Map View'), findsNothing);
  });

  testWidgets('the buildings pinned on the Facilities page are on the map, '
      'even with no geo-tagged report', (tester) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.addReport('rep-3', title: 'Loose handrail');
    await app.data.facilities.createBuilding(
      draft: const BuildingDraft(
        name: 'Science Building',
        code: 'SCI',
        latitude: 6.9318,
        longitude: 126.2551,
      ),
      actor: FirestoreHarness.admin,
    );
    await open(app, tester);

    // The desktop page draws its own map (the console redesign, 2026-12-06),
    // not the empty state: the building is on it with its name.
    expect(find.text('No open reports have a geo-tag to show.'), findsNothing);
    expect(
      find.byTooltip('Science Building', skipOffstage: false),
      findsOneWidget,
    );
  });
}
