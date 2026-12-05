/// The requestor's answer once the work is signed off: is it fixed?
/// ("Conformed by" on GSU's job order form; 2026-12-05.) Not fixed tells
/// GSU, who can reopen the work for rework; rating waits for Fixed.
enum RepairConfirmation {
  fixed,
  notFixed;

  String get id => name;

  /// As the report page and the timeline say it.
  String get label => switch (this) {
    RepairConfirmation.fixed => 'Confirmed fixed',
    RepairConfirmation.notFixed => 'Not fixed',
  };

  static RepairConfirmation fromId(String id) =>
      RepairConfirmation.values.firstWhere(
        (answer) => answer.id == id,
        orElse: () =>
            throw ArgumentError.value(id, 'id', 'Unknown RepairConfirmation'),
      );
}
