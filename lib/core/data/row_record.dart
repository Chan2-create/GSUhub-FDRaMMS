import 'data_record.dart';
import 'geo_coordinates.dart';

/// A Postgres row, shaped into the [DataRecord] the models read
/// (Objective 1; backend-neutral since Objective 7.A).
///
/// The models keep their field names and their converters, which validate
/// every field: `snake_case` columns become the `camelCase` fields,
/// timestamps become UTC [DateTime]s, dates become days at UTC midnight,
/// and `latitude` with `longitude` become the `coordinates`
/// [GeoCoordinates].
abstract final class RowRecord {
  /// The record of a row of a table with an `id` column.
  static DataRecord fromRow(Map<String, dynamic> row) =>
      DataRecord(row['id'] as String, fields(row));

  /// The record of a row keyed by another column: a work order's materials
  /// are rows keyed by (work order, item), each named by its item.
  static DataRecord fromKeyedRow(
    Map<String, dynamic> row, {
    required String idColumn,
  }) => DataRecord(row[idColumn] as String, fields(row));

  /// An `app_config` row: its `data` is the settings, beside who saved
  /// them and when.
  static DataRecord fromConfigRow(Map<String, dynamic> row) =>
      DataRecord(row['id'] as String, {
        ...?(row['data'] as Map<String, dynamic>?),
        'updatedBy': row['updated_by'],
        'updatedAt': _time(row['updated_at']),
      });

  /// The model fields of [row].
  static Map<String, dynamic> fields(Map<String, dynamic> row) {
    final fields = <String, dynamic>{};
    for (final MapEntry(:key, :value) in row.entries) {
      if (key == 'latitude' || key == 'longitude') continue;
      fields[_camel(key)] = isTimeColumn(key)
          ? _time(value)
          : isDateColumn(key)
          ? _day(value)
          : value;
    }
    if (row.containsKey('latitude') || row.containsKey('longitude')) {
      final latitude = row['latitude'] as num?;
      final longitude = row['longitude'] as num?;
      fields['coordinates'] = latitude == null || longitude == null
          ? null
          : GeoCoordinates(
              latitude: latitude.toDouble(),
              longitude: longitude.toDouble(),
            );
    }
    return fields;
  }

  /// The column a model field became: `unitOfMeasurement` is
  /// `unit_of_measurement`.
  static String columnFor(String field) {
    final column = StringBuffer();
    for (final char in field.split('')) {
      final lower = char.toLowerCase();
      column.write(char != lower ? '_$lower' : char);
    }
    return column.toString();
  }

  /// Whether [column] is a `timestamptz`, which the API sends as text and
  /// the models read as a [DateTime]. Every such column in the migrations
  /// must be here: a missing one reaches a model as a String and fails
  /// the whole list it is in (`rescheduled_to`, 2026-11-26, once a report
  /// was scheduled). `row_record_test.dart` checks the migrations.
  static bool isTimeColumn(String column) =>
      column.endsWith('_at') ||
      column == 'timestamp' ||
      column == 'due_date' ||
      column == 'scheduled_for' ||
      column == 'rescheduled_to';

  /// Whether [column] is a `date` — a calendar day, which the API sends as
  /// "2026-12-14" text and the models read as a [DateTime] at UTC midnight.
  /// Every such column in the migrations must be here, for the same reason
  /// as [isTimeColumn]: `date_needed` was missing (2026-12-08), and the
  /// first report with a date needed failed the console's Damage Reports
  /// and the faculty app's lists alike. `row_record_test.dart` checks.
  static bool isDateColumn(String column) =>
      column == 'date_needed' || column == 'day';

  static String _camel(String column) {
    final parts = column.split('_');
    return [
      parts.first,
      for (final part in parts.skip(1))
        if (part.isNotEmpty) part[0].toUpperCase() + part.substring(1),
    ].join();
  }

  /// A `date` as the API sends it ("2026-12-14"), as that day at UTC
  /// midnight. A calendar day, not a moment: the models keep dates in UTC
  /// (`RecordConverters.optionalDate`), and the screens print a date
  /// needed as it is, so a local midnight would turn into the day before
  /// in the Philippines.
  static DateTime? _day(Object? value) {
    if (value == null) return null;
    if (value is DateTime) {
      return DateTime.utc(value.year, value.month, value.day);
    }
    final parsed = DateTime.parse((value as String).substring(0, 10));
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  /// A `timestamptz` as the API sends it, as a UTC [DateTime]. A time
  /// without a zone is UTC: Realtime can send one bare, and read as local
  /// it would shift by the device's offset.
  static DateTime? _time(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value.toUtc();
    final text = value as String;
    final zoned =
        text.endsWith('Z') || RegExp(r'[+-]\d{2}(:?\d{2})?$').hasMatch(text);
    return DateTime.parse(zoned ? text : '${text}Z').toUtc();
  }
}
