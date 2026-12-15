import '../data/models/facility.dart';

/// A floor as the Room list heads it (2026-12-16). GSU writes floors by
/// hand, so "1ST FLOOR", "1st floor", "1st" and "First floor" are all on
/// record; they are one floor here, "1st floor", in order from the
/// basement up.
class RoomFloor implements Comparable<RoomFloor> {
  const RoomFloor._(this._order, this.label);

  factory RoomFloor.of(String? written) {
    final text = (written ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) return none;
    final lower = text.toLowerCase().replaceAll('.', '');
    if (RegExp(r'^basement( floor)?$').hasMatch(lower)) {
      return const RoomFloor._(-1, 'Basement');
    }
    if (RegExp(r'^(ground( floor| level)?|g ?/? ?f)$').hasMatch(lower)) {
      return const RoomFloor._(0, 'Ground floor');
    }
    final number =
        _numbered.firstMatch(lower)?.group(1) ??
        _named.firstMatch(lower)?.group(1);
    final floor = number == null
        ? null
        : int.tryParse(number) ?? _words.indexOf(number) + 1;
    if (floor != null && floor > 0) {
      return RoomFloor._(floor, '$floor${_ending(floor)} floor');
    }
    // As written, but not in capitals.
    return RoomFloor._(
      _unplaced,
      text == text.toUpperCase()
          ? '${text[0]}${text.substring(1).toLowerCase()}'
          : text,
    );
  }

  /// Rooms with no floor on record, last.
  static const RoomFloor none = RoomFloor._(_unplaced + 1, 'Other rooms');

  static const int _unplaced = 1000;

  /// "2", "2nd", "2nd floor", "2/F", "Level 2", "Floor 2".
  static final RegExp _numbered = RegExp(
    r'^(?:floor |level )?(\d{1,2}) ?(?:st|nd|rd|th)? ?/? ?'
    r'(?:floor|flr|fl|f|level)?$',
  );
  static final RegExp _named = RegExp('^(${_words.join('|')})(?: floor)?\$');
  static const List<String> _words = [
    'first',
    'second',
    'third',
    'fourth',
    'fifth',
    'sixth',
    'seventh',
    'eighth',
    'ninth',
    'tenth',
  ];

  static String _ending(int floor) => switch ((floor % 10, floor % 100)) {
    (_, 11 || 12 || 13) => 'th',
    (1, _) => 'st',
    (2, _) => 'nd',
    (3, _) => 'rd',
    _ => 'th',
  };

  final int _order;

  /// "2nd floor", "Ground floor", "Roof deck".
  final String label;

  @override
  int compareTo(RoomFloor other) => _order == other._order
      ? label.toLowerCase().compareTo(other.label.toLowerCase())
      : _order.compareTo(other._order);

  @override
  bool operator ==(Object other) =>
      other is RoomFloor &&
      other._order == _order &&
      other.label.toLowerCase() == label.toLowerCase();

  @override
  int get hashCode => Object.hash(_order, label.toLowerCase());

  /// [rooms] by floor, the floors from the bottom up, each floor's rooms
  /// in the order given.
  static List<(RoomFloor, List<Facility>)> group(Iterable<Facility> rooms) {
    final floors = <RoomFloor, List<Facility>>{};
    for (final room in rooms) {
      (floors[RoomFloor.of(room.floor)] ??= []).add(room);
    }
    return [
      for (final floor in floors.keys.toList()..sort()) (floor, floors[floor]!),
    ];
  }
}
