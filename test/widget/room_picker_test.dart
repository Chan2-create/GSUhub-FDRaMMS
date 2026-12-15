import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/damage_reports/presentation/submission/widgets/room_picker_sheet.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';

/// The faculty report's Room list (2026-12-16): by floor, with a search
/// when the building has many rooms.
void main() {
  Facility room(String name, String? floor) => Facility(
    id: name,
    name: name,
    buildingName: 'University Library',
    roomIdentifier: name,
    floor: floor,
    qrCode: 'QR-$name',
    isActive: true,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  final library = [
    room('AVR', '2ND FLOOR'),
    room('Cataloging', '1ST FLOOR'),
    room('Circulation', '1ST FLOOR'),
    room('Comfort Room A', '1ST FLOOR'),
    room('Comfort Room B', '2ND FLOOR'),
    room('E-Library', '2ND'),
    room('Filipiniana', '2ND FLOOR'),
    room('Lobby', '1ST FLOOR'),
    room('Stockroom', null),
  ];

  late Facility? picked;

  Future<void> open(
    WidgetTester tester,
    List<Facility> rooms, {
    Facility? selected,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    picked = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await showRoomPicker(
                context,
                building: 'University Library',
                rooms: rooms,
                selected: selected,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('rooms sit under their floors, the 1st first, those without '
      'a floor last', (tester) async {
    await open(tester, library);
    expect(find.text('Which room?'), findsOneWidget);
    expect(find.text('University Library'), findsOneWidget);
    // "2ND FLOOR" and "2ND" are one floor.
    expect(find.text('2nd floor'), findsOneWidget);
    expect(top(tester, '1st floor'), lessThan(top(tester, 'Lobby')));
    expect(top(tester, 'Lobby'), lessThan(top(tester, '2nd floor')));
    expect(top(tester, '2nd floor'), lessThan(top(tester, 'E-Library')));
    await tester.scrollUntilVisible(
      find.text('Stockroom'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Other rooms'), findsOneWidget);

    await tester.tap(find.text('Stockroom'));
    await tester.pumpAndSettle();
    expect(picked?.name, 'Stockroom');
  });

  testWidgets('the search finds a room by its name or floor, says when '
      'nothing matches, and clears', (tester) async {
    await open(tester, library);
    final search = find.byKey(RoomPickerSheet.searchKey);

    await tester.enterText(search, 'comfort 2nd');
    await tester.pump();
    expect(find.text('Comfort Room B'), findsOneWidget);
    expect(find.text('Comfort Room A'), findsNothing);

    await tester.enterText(search, 'pool');
    await tester.pump();
    expect(find.textContaining('No room here matches “pool”'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear the search'));
    await tester.pump();
    expect(find.text('AVR'), findsOneWidget);

    await tester.enterText(search, 'FILI');
    await tester.pump();
    await tester.tap(find.text('Filipiniana'));
    await tester.pumpAndSettle();
    expect(picked?.name, 'Filipiniana');
  });

  testWidgets('a building with a few rooms lists them plainly, the chosen '
      'one ticked; closing picks none', (tester) async {
    final rooms = [room('Room 101', null), room('Room 203', null)];
    await open(tester, rooms, selected: rooms.last);
    expect(find.byKey(RoomPickerSheet.searchKey), findsNothing);
    expect(find.text('Other rooms'), findsNothing);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Room 203'),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.text('Which room?'), findsNothing);
    expect(picked, isNull);
  });

  testWidgets('large text on a small phone still fits', (tester) async {
    await open(tester, library);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
