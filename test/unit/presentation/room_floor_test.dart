import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';
import 'package:gsuhub/features/facilities/presentation/room_floor.dart';

/// The floors the Room list is grouped by (2026-12-16).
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

  test('one floor however it was written', () {
    for (final written in [
      '2ND FLOOR',
      '2ND',
      '2nd floor',
      '2nd  Floor.',
      'Second floor',
      '2/F',
      '2F',
      'Floor 2',
      'Level 2',
      '2',
    ]) {
      expect(RoomFloor.of(written).label, '2nd floor', reason: written);
    }
    for (final written in ['Ground floor', 'GROUND', 'G/F', 'gf']) {
      expect(RoomFloor.of(written).label, 'Ground floor', reason: written);
    }
    expect(RoomFloor.of('1ST FLOOR').label, '1st floor');
    expect(RoomFloor.of('3rd').label, '3rd floor');
    expect(RoomFloor.of('11th floor').label, '11th floor');
    expect(RoomFloor.of('BASEMENT').label, 'Basement');
  });

  test('anything else is kept as written, but not in capitals', () {
    expect(RoomFloor.of('ROOF DECK').label, 'Roof deck');
    expect(RoomFloor.of('Mezzanine, east').label, 'Mezzanine, east');
    expect(RoomFloor.of('  '), RoomFloor.none);
    expect(RoomFloor.of(null), RoomFloor.none);
  });

  test('floors go from the bottom up, rooms without one last, each '
      "floor's rooms in the order given", () {
    final grouped = RoomFloor.group([
      room('AVR', '2ND FLOOR'),
      room('Comfort Room', null),
      room('Archives', 'Roof deck'),
      room('Circulation', '1st'),
      room('Lobby', 'Ground floor'),
      room('Reading Area', '2nd'),
      room('Vault', 'Basement'),
    ]);
    expect(
      [for (final (floor, _) in grouped) floor.label],
      [
        'Basement',
        'Ground floor',
        '1st floor',
        '2nd floor',
        'Roof deck',
        'Other rooms',
      ],
    );
    expect(
      [for (final room in grouped[3].$2) room.name],
      ['AVR', 'Reading Area'],
    );
  });
}
