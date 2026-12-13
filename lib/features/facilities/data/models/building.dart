import '../../../../core/data/data_record.dart';
import '../../../../core/data/geo_coordinates.dart';
import '../../../../core/utils/record_converters.dart';

/// A `buildings` row (2026-11-26): a campus building the administrator
/// registers on the Facilities page, with its pin on the map. Rooms
/// ([Facility]) belong to one and carry its name, so the report form lists
/// them under it.
class Building {
  Building({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.code,
    this.coordinates,
    this.deletedAt,
  }) {
    RecordConverters.validateNotBlank(name, 'name');
  }

  factory Building.fromRecord(DataRecord record) {
    final data = record.fields;
    return Building(
      id: record.id,
      name: RecordConverters.require<String>(data, 'name'),
      description: RecordConverters.optional<String>(data, 'description'),
      code: RecordConverters.optional<String>(data, 'code'),
      coordinates: RecordConverters.optional<GeoCoordinates>(
        data,
        'coordinates',
      ),
      createdAt: RecordConverters.requireDate(data, 'createdAt'),
      updatedAt: RecordConverters.requireDate(data, 'updatedAt'),
      deletedAt: RecordConverters.optionalDate(data, 'deletedAt'),
    );
  }

  final String id;

  /// "Engineering Building". One building of a name at a time.
  final String name;

  /// Wayfinding words, optional: "Beside the gymnasium".
  final String? description;

  /// The administrator's code for it, "A" or "FACET" (2026-12-13): its
  /// work orders are numbered WOF-A-2026-1001. Null until one is set; its
  /// work orders are WOF-GEN-… meanwhile.
  final String? code;

  /// The building's pin on the campus map, set by the administrator.
  /// Optional; a building without one is left off the map.
  final GeoCoordinates? coordinates;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// When an administrator deleted it. Kept for the rooms and reports
  /// that name it; left out of every list.
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Building &&
          other.id == id &&
          other.name == name &&
          other.description == description &&
          other.code == code &&
          other.coordinates == coordinates &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    code,
    coordinates,
    createdAt,
    updatedAt,
    deletedAt,
  );

  @override
  String toString() => 'Building(id: $id, name: $name)';
}

/// What the console's building form holds.
class BuildingDraft {
  const BuildingDraft({
    required this.name,
    this.description,
    this.code,
    this.latitude,
    this.longitude,
  });

  static const int nameLimit = 120;
  static const int descriptionLimit = 200;
  static const int codeLimit = 10;

  /// Kept for work in a room with no building: WOF-GEN-2026-1001.
  static const String noBuildingCode = 'GEN';

  final String name;
  final String? description;

  /// "A", "AB", "FACET": letters and digits, in capitals once
  /// [normalized]. It starts the building's work order numbers.
  final String? code;
  final double? latitude;
  final double? longitude;

  BuildingDraft normalized() => BuildingDraft(
    name: name.trim().replaceAll(RegExp(r'\s+'), ' '),
    description: _orNull(description),
    code: _orNull(code)?.toUpperCase(),
    latitude: latitude,
    longitude: longitude,
  );

  /// Why the draft cannot be saved, or null when it can.
  String? get problem {
    final draft = normalized();
    if (draft.name.isEmpty) return 'Enter the building’s name.';
    if (draft.name.length > nameLimit) {
      return 'Keep the name to $nameLimit characters.';
    }
    if ((draft.description?.length ?? 0) > descriptionLimit) {
      return 'Keep the description to $descriptionLimit characters.';
    }
    if (codeProblem(draft.code) case final problem?) return problem;
    return pinProblem(draft.latitude, draft.longitude);
  }

  /// Why [code] cannot be saved, or null when it can. The console asks
  /// every building for one, so its work orders are numbered by it; the
  /// database's app.building_code_checked refuses the same, and a code
  /// another building has.
  static String? codeProblem(String? code) {
    final clean = code?.trim().toUpperCase() ?? '';
    if (clean.isEmpty) {
      return 'Enter the building’s code: it starts its work order numbers.';
    }
    if (!RegExp(r'^[A-Z0-9]{1,10}$').hasMatch(clean)) {
      return 'Use letters and digits for the code, at most $codeLimit, with '
          'no spaces: A, AB, FACET.';
    }
    if (clean == noBuildingCode) {
      return '$noBuildingCode is kept for work in a room with no building. '
          'Choose another code.';
    }
    return null;
  }

  /// Why a pin cannot be saved, or null when it can: both or neither, on
  /// the map.
  static String? pinProblem(double? latitude, double? longitude) {
    if ((latitude == null) != (longitude == null)) {
      return 'Enter both the latitude and the longitude, or neither.';
    }
    if (latitude != null && latitude.abs() > 90) {
      return 'The latitude must be between -90 and 90.';
    }
    if (longitude != null && longitude.abs() > 180) {
      return 'The longitude must be between -180 and 180.';
    }
    return null;
  }

  static String? _orNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
