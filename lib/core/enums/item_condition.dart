/// Physical condition of a durable item — a tool (`tools`) or a registered
/// asset (`assets`). Values mirror the condition column in the Admin
/// Inventory Management screen (manuscript Figure 15: Excellent, Good,
/// Fair, Poor), with Broken in place of Poor (the GSU Administrator,
/// 2026-12-14; Poor removed 2026-12-16): a worn tool that still works is
/// Fair and stays on the shelf, a broken one cannot be used and goes to
/// repair.
///
/// Consumable `inventory_items` do not use this — they are tracked by
/// quantity, not condition.
enum ItemCondition {
  excellent,
  good,
  fair,

  /// No longer chosen, only read: records from before 2026-12-16 say it,
  /// and so does an app not yet updated. Use [choices] in a picker.
  poor,
  broken;

  /// What can be chosen for a tool, best first.
  static const choices = [excellent, good, fair, broken];

  /// What a picker starts on for an item in this condition: nothing for
  /// [poor], so that someone who sees the item says Fair or Broken.
  ItemCondition? get asChoice => this == poor ? null : this;

  /// The value persisted on the owning document's `condition` field.
  String get id => name;

  /// How the apps name it (Objective 5.C).
  String get label => switch (this) {
    ItemCondition.excellent => 'Excellent',
    ItemCondition.good => 'Good',
    ItemCondition.fair => 'Fair',
    ItemCondition.poor => 'Poor',
    ItemCondition.broken => 'Broken',
  };

  /// What choosing it does, said under the choice where it matters; null
  /// for the conditions that say it themselves.
  String? get meaning => switch (this) {
    ItemCondition.fair => 'Worn, but it still works. It stays usable.',
    ItemCondition.broken =>
      'It cannot be used. It goes to repair, not back on the shelf.',
    _ => null,
  };

  static ItemCondition fromId(String id) => ItemCondition.values.firstWhere(
    (condition) => condition.id == id,
    orElse: () => throw ArgumentError.value(id, 'id', 'Unknown ItemCondition'),
  );
}
