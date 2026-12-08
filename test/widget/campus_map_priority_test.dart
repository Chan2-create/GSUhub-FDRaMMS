import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/brand_colors.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/map_key_card.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/priority_pin.dart';
import 'package:gsuhub/features/map_view/presentation/widgets/report_pin_popup.dart';

import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart' show currentPath;

/// The console's campus map with the DOrSU outline, report pins coloured
/// by priority, the map key's checkboxes and a pin's popup (2026-12-08).
/// Over the in-memory backend, with no map tiles fetched.
void main() {
  // On the campus (OpenStreetMap's Administration Building, library,
  // gymnasium and Graduate School), and one in Mati's city centre.
  const admin = GeoCoordinates(latitude: 6.93212, longitude: 126.25529);
  const library = GeoCoordinates(latitude: 6.93238, longitude: 126.25477);
  const gym = GeoCoordinates(latitude: 6.93105, longitude: 126.25586);
  const graduate = GeoCoordinates(latitude: 6.93106, longitude: 126.25377);
  const offCampus = GeoCoordinates(latitude: 6.9551, longitude: 126.2166);

  /// One open report per priority on the campus — High not yet confirmed
  /// — and one off it.
  Future<PersonnelHarness> console() async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(
      fakeAdministrator.uid,
      role: UserRole.admin,
      fullName: 'Ramon Dela Cruz',
    );
    await app.data.addReport(
      'rep-1',
      title: 'Exposed wiring',
      officialPriority: PriorityLevel.critical,
      coordinates: admin,
    );
    await app.data.addReport(
      'rep-2',
      title: 'Leaking pipe',
      // The requestor's High, not yet confirmed.
      officialPriority: null,
      coordinates: library,
    );
    await app.data.addReport(
      'rep-3',
      title: 'Broken window',
      officialPriority: PriorityLevel.medium,
      coordinates: gym,
    );
    await app.data.addReport(
      'rep-4',
      title: 'Loose handrail',
      officialPriority: PriorityLevel.low,
      coordinates: graduate,
    );
    await app.data.addReport(
      'rep-5',
      title: 'Fallen signboard',
      officialPriority: PriorityLevel.low,
      coordinates: offCampus,
    );
    return app;
  }

  Future<void> open(PersonnelHarness app, WidgetTester tester) async {
    await app.pump(
      tester,
      start: RoutePaths.adminReports,
      size: const Size(1440, 2600),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('map-key')));
    await tester.pumpAndSettle();
  }

  Finder pin(String title) =>
      find.byTooltip('$title, Engineering Building', skipOffstage: false);

  /// The colour [title]'s pin is drawn in: its disc's fill, or its ring
  /// when hollow.
  BoxDecoration disc(WidgetTester tester, String title) =>
      tester
              .widget<Container>(
                find.descendant(
                  of: pin(title),
                  matching: find.byKey(PriorityPinHead.discKey),
                ),
              )
              .decoration!
          as BoxDecoration;

  Future<void> tapPin(WidgetTester tester, String title) async {
    await tester.tap(pin(title));
    await tester.pumpAndSettle();
  }

  testWidgets('each pin takes its priority colour and letter; an '
      'unconfirmed one is hollow', (tester) async {
    final app = await console();
    await open(app, tester);

    expect(disc(tester, 'Exposed wiring').color, AppColors.priorityPinCritical);
    expect(disc(tester, 'Broken window').color, AppColors.priorityPinMedium);
    expect(disc(tester, 'Loose handrail').color, AppColors.priorityPinLow);
    for (final (title, letter) in [
      ('Exposed wiring', 'C'),
      ('Leaking pipe', 'H'),
      ('Broken window', 'M'),
      ('Loose handrail', 'L'),
    ]) {
      expect(
        find.descendant(of: pin(title), matching: find.text(letter)),
        findsOneWidget,
        reason: title,
      );
    }

    // High, but only the requestor's: white inside a ring of the colour.
    final hollow = disc(tester, 'Leaking pipe');
    expect(hollow.color, BrandColors.white);
    expect(hollow.border, isA<Border>());
    expect((hollow.border! as Border).top.color, AppColors.priorityPinHigh);
    expect(disc(tester, 'Exposed wiring').border, isNull);

    // The key names each colour and says what hollow means.
    for (final name in ['Critical', 'High', 'Medium', 'Low', 'Building']) {
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('map-key')),
          matching: find.text(name),
        ),
        findsOneWidget,
        reason: name,
      );
    }
    expect(find.text('Unconfirmed priority (hollow pin)'), findsOneWidget);
  });

  testWidgets('unchecking a priority hides exactly its pins, and checking '
      'it brings them back', (tester) async {
    final app = await console();
    await open(app, tester);

    await tester.tap(find.byKey(const ValueKey('map-key-critical')));
    await tester.pumpAndSettle();
    expect(pin('Exposed wiring'), findsNothing);
    expect(pin('Leaking pipe'), findsOneWidget);
    expect(pin('Broken window'), findsOneWidget);
    expect(pin('Loose handrail'), findsOneWidget);
    // The list beside the map is not filtered.
    expect(find.text('Exposed wiring'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('map-key-low')));
    await tester.pumpAndSettle();
    expect(pin('Loose handrail'), findsNothing);
    expect(pin('Broken window'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('map-key-critical')));
    await tester.pumpAndSettle();
    expect(pin('Exposed wiring'), findsOneWidget);
    expect(pin('Loose handrail'), findsNothing);
  });

  testWidgets('a click or drag on the key leaves the map and the selection '
      'as they were', (tester) async {
    final app = await console();
    await open(app, tester);
    await tapPin(tester, 'Broken window');
    expect(find.text('Selected report'), findsOneWidget);
    expect(find.byType(ReportPinPopup), findsOneWidget);
    final before = tester.getCenter(pin('Broken window'));

    await tester.tap(find.text('Unconfirmed priority (hollow pin)'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('map-key')),
      const Offset(-120, 80),
    );
    await tester.pumpAndSettle();

    expect(tester.getCenter(pin('Broken window')), before);
    expect(find.text('Selected report'), findsOneWidget);
    expect(find.byType(ReportPinPopup), findsOneWidget);
  });

  testWidgets('a pin opens a popup with its priority and coordinates, and '
      'Open report goes to that report', (tester) async {
    final app = await console();
    await open(app, tester);

    await tapPin(tester, 'Leaking pipe');
    final popup = find.byType(ReportPinPopup);
    expect(popup, findsOneWidget);
    Finder inPopup(String text) =>
        find.descendant(of: popup, matching: find.text(text));
    expect(inPopup('#REP-2'), findsOneWidget);
    expect(inPopup('Leaking pipe'), findsOneWidget);
    expect(inPopup('Priority: High (unconfirmed)'), findsOneWidget);
    expect(inPopup('6.932380, 126.254770'), findsOneWidget);
    // The pin still selects its report beside the map.
    expect(find.text('Selected report'), findsOneWidget);

    await tester.tap(
      find.descendant(of: popup, matching: find.text('Open report')),
    );
    await tester.pumpAndSettle();
    expect(currentPath(tester), RoutePaths.adminReportDetailFor('rep-2'));
  });

  testWidgets('the popup closes with its ✕ and with Esc', (tester) async {
    final app = await console();
    await open(app, tester);

    await tapPin(tester, 'Exposed wiring');
    expect(find.text('Priority: Critical'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportPinPopup), findsNothing);
    // Closing the popup keeps the report selected.
    expect(find.text('Selected report'), findsOneWidget);

    await tapPin(tester, 'Broken window');
    expect(find.byType(ReportPinPopup), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ReportPinPopup), findsNothing);
  });

  testWidgets('counts the reports outside the campus map, and keeps them in '
      'the list', (tester) async {
    final app = await console();
    await open(app, tester);

    expect(find.text(MapKeyCard.outsideNote(1)), findsOneWidget);
    expect(find.text('1 report is outside the campus map'), findsOneWidget);
    expect(pin('Fallen signboard'), findsNothing);
    expect(find.text('Fallen signboard'), findsWidgets);
  });

  test('the outside note counts in words', () {
    expect(MapKeyCard.outsideNote(1), '1 report is outside the campus map');
    expect(MapKeyCard.outsideNote(3), '3 reports are outside the campus map');
  });

  test('a letter stands out from its pin colour', () {
    for (final level in PriorityLevel.values) {
      final fill = priorityPinColor(level);
      final ink = priorityPinInk(fill);
      final lf = fill.computeLuminance();
      final li = ink.computeLuminance();
      final ratio =
          (lf > li ? lf + 0.05 : li + 0.05) / (lf > li ? li + 0.05 : lf + 0.05);
      expect(ratio, greaterThanOrEqualTo(3), reason: level.name);
    }
  });
}
