import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/facilities/data/models/facility_draft.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_card.dart';
import 'package:gsuhub/shells/admin/dashboard/status_chip.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';

/// Facilities (Objective 6.C): the rooms reports are filed against, kept
/// from the console; since 2026-11-26 the buildings too, each with its map
/// pin, a room going into one on a floor. The equipment left the page on
/// 2026-12-09; the rooms' QR stickers came back on 2026-12-10, for the
/// faculty app's Scan room QR.
void main() {
  Future<PersonnelHarness> console(WidgetTester tester) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.facilities.createFacility(
      draft: const FacilityDraft(
        buildingName: 'Science Building',
        roomIdentifier: 'Laboratory 1',
        qrCode: 'FAC-SCI-LAB1',
      ),
      actor: FirestoreHarness.admin,
    );
    await app.pump(
      tester,
      start: RoutePaths.adminFacilities,
      size: const Size(1440, 1000),
    );
    return app;
  }

  testWidgets('lists the rooms, and the sidebar leads here', (tester) async {
    await console(tester);

    // The page and its sidebar item (2026-12-09: no longer "& Equipment").
    expect(find.text('Facilities'), findsWidgets);
    expect(find.text('Facilities & Equipment'), findsNothing);
    // In the buildings, and as the room's building.
    expect(find.text('Science Building'), findsNWidgets(2));
    // The card, beside the key number of the same name (2026-12-05).
    expect(find.widgetWithText(DashboardCard, 'Buildings'), findsOneWidget);
    expect(find.text('No pin'), findsOneWidget);
    expect(find.text('Laboratory 1'), findsOneWidget);
    expect(find.widgetWithText(ToneChip, 'Active'), findsOneWidget);
  });

  testWidgets('Add Room registers one with a code from its id', (tester) async {
    final app = await console(tester);

    await tester.tap(find.text('Add room'));
    await tester.pumpAndSettle();
    // The building is chosen from the list, not typed (2026-11-26).
    await tester.tap(find.byKey(const ValueKey('room-building')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science Building').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Room (optional)'),
      'Room 305',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Floor (optional)'),
      '3rd floor',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add room').last);
    await tester.pumpAndSettle();

    final rooms = await app.data.firestore
        .collection(TableNames.facilities)
        .where('roomIdentifier', isEqualTo: 'Room 305')
        .get();
    final room = rooms.docs.single;
    expect(room.data()['qrCode'], 'FAC-${room.id.toUpperCase()}');
    expect(room.data()['buildingName'], 'Science Building');
    expect(room.data()['floor'], '3rd floor');
    expect(find.text('Room 305'), findsOneWidget);
    expect(find.text('3rd floor'), findsOneWidget);
  });

  testWidgets('Add Building registers one with its pin, picked on the map, '
      'and a room can go into it (2026-11-26)', (tester) async {
    final app = await console(tester);

    await tester.tap(find.byKey(const ValueKey('add-building')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('building-name')),
      'Engineering Building',
    );
    // Its code starts its work order numbers (2026-12-13).
    await tester.enterText(find.byKey(const ValueKey('building-code')), 'eng');
    await tester.pump();
    expect(
      find.text(
        'Its work orders are numbered WOF-ENG-${DateTime.now().year}-1001.',
      ),
      findsOneWidget,
    );
    // The map pin, typed: the picker itself is a full-screen map.
    await tester.enterText(
      find.widgetWithText(TextField, 'Latitude (optional)'),
      '6.9318',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Longitude (optional)'),
      '126.2551',
    );
    await tester.tap(find.byKey(const ValueKey('save-building')));
    await tester.pumpAndSettle();

    final buildings = await app.data.firestore
        .collection(TableNames.buildings)
        .where('name', isEqualTo: 'Engineering Building')
        .get();
    expect(buildings.docs, hasLength(1));
    expect(buildings.docs.single.data()['code'], 'ENG');
    expect(find.text('Engineering Building'), findsOneWidget);
    expect(find.text('ENG'), findsOneWidget);
    expect(find.text('6.93180, 126.25510'), findsOneWidget);
  });

  testWidgets('a building without a code shows Not set, and its edit asks '
      'for one (2026-12-13)', (tester) async {
    final app = await console(tester);

    // Registered by its room's building name, as before codes.
    expect(find.text('Not set'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit Science Building'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-building')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the building’s code: it starts its work order numbers.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const ValueKey('building-code')), 'sci');
    await tester.tap(find.byKey(const ValueKey('save-building')));
    await tester.pumpAndSettle();

    final buildings = await app.data.firestore
        .collection(TableNames.buildings)
        .where('name', isEqualTo: 'Science Building')
        .get();
    expect(buildings.docs.single.data()['code'], 'SCI');
    expect(find.text('Not set'), findsNothing);
    expect(find.text('SCI'), findsOneWidget);
  });

  testWidgets('a building with rooms in it is not deleted', (tester) async {
    await console(tester);

    await tester.tap(find.byTooltip('Delete Science Building'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Science Building still has 1 room.'),
      findsOneWidget,
    );
  });

  testWidgets('a room is deactivated, and left off the report form', (
    tester,
  ) async {
    final app = await console(tester);

    final deactivate = find.byTooltip(
      'Deactivate Science Building, Laboratory 1',
    );
    // Below the key numbers and the buildings since 2026-12-05.
    await tester.ensureVisible(deactivate);
    await tester.pumpAndSettle();
    await tester.tap(deactivate);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ToneChip, 'Inactive'), findsOneWidget);
    final active = (await app.data.facilities.getFacilities()).fold(
      (rooms) => rooms,
      (f) => fail(f.message),
    );
    expect(active, isEmpty);
  });

  testWidgets('no equipment (2026-12-09)', (tester) async {
    await console(tester);

    expect(find.widgetWithText(DashboardCard, 'Equipment'), findsNothing);
    expect(find.text('Add equipment'), findsNothing);
    expect(find.text('Needs attention'), findsNothing);
  });

  testWidgets("a room's QR code shows, with its label to download "
      '(2026-12-10)', (tester) async {
    await console(tester);

    await tester.tap(
      find.byTooltip('QR code of Science Building, Laboratory 1'),
    );
    await tester.pumpAndSettle();

    expect(find.text('FAC-SCI-LAB1'), findsOneWidget);
    expect(find.text('Download label'), findsOneWidget);
  });

  testWidgets('Print QR labels saves one sheet for the active rooms '
      '(2026-12-10)', (tester) async {
    final app = await console(tester);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('print-room-labels')));
      for (var i = 0; i < 50 && app.downloads.savedBytes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    final sheet = app.downloads.savedBytes.single;
    expect(sheet.fileName, 'gsuhub-room-qr-labels.pdf');
    expect(String.fromCharCodes(sheet.bytes.take(5)), '%PDF-');
    expect(find.textContaining('1 label saved'), findsOneWidget);
  });

  testWidgets("a building's print button saves its rooms' sheet", (
    tester,
  ) async {
    final app = await console(tester);

    await tester.runAsync(() async {
      await tester.tap(
        find.byTooltip('Print QR labels for the rooms of Science Building'),
      );
      for (var i = 0; i < 50 && app.downloads.savedBytes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    expect(
      app.downloads.savedBytes.single.fileName,
      'gsuhub-room-qr-labels-science-building.pdf',
    );
  });

  testWidgets('an edited room keeps its code, which is not asked for', (
    tester,
  ) async {
    final app = await console(tester);

    await tester.tap(find.byTooltip('Edit Science Building, Laboratory 1'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Code on its sticker'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Floor (optional)'),
      'Ground floor',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final rooms = (await app.data.facilities.getFacilities()).fold(
      (rooms) => rooms,
      (f) => fail(f.message),
    );
    expect(rooms.single.floor, 'Ground floor');
    expect(rooms.single.qrCode, 'FAC-SCI-LAB1');
  });
}
