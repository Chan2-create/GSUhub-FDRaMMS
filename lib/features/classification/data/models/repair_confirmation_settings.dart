import '../../../../core/data/data_record.dart';

/// How long a requestor has to answer "is it fixed?" before the repair
/// confirms itself (2026-12-05, `config/requestor_confirmation`). The
/// database's hourly sweep does the confirming; Settings changes the days.
class RepairConfirmationSettings {
  const RepairConfirmationSettings({this.autoConfirmWorkingDays = 3});

  factory RepairConfirmationSettings.fromRecord(DataRecord record) =>
      RepairConfirmationSettings(
        autoConfirmWorkingDays:
            (record.fields['autoConfirmWorkingDays'] as num?)?.toInt() ??
            defaults.autoConfirmWorkingDays,
      );

  static const RepairConfirmationSettings defaults =
      RepairConfirmationSettings();

  static const int minDays = 1;
  static const int maxDays = 30;

  final int autoConfirmWorkingDays;

  Map<String, dynamic> toFields() => {
    'autoConfirmWorkingDays': autoConfirmWorkingDays,
  };

  /// What is wrong with [text] as the number of days, or null.
  static String? problemWith(String text) {
    final days = int.tryParse(text.trim());
    if (days == null || days < minDays || days > maxDays) {
      return 'A whole number of working days from $minDays to $maxDays.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is RepairConfirmationSettings &&
      other.autoConfirmWorkingDays == autoConfirmWorkingDays;

  @override
  int get hashCode => autoConfirmWorkingDays.hashCode;
}
