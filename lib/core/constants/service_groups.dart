import 'damage_categories.dart';

/// GSU's services as the administrator names them when asked what was done
/// this month (recording of 2026-12-14): Electrical, Aircon maintenance,
/// Plumbing, and General services for the rest.
///
/// Only how the Work Order Report is filtered and counted. Reports and
/// work orders keep the manuscript's seven categories ([DamageCategory]),
/// which also decide the technician (Table 3.3).
enum ServiceGroup {
  electrical('Electrical', 'electrical', [DamageCategory.electrical]),
  aircon('Aircon maintenance', 'aircon', [DamageCategory.airConditioning]),
  plumbing('Plumbing', 'plumbing', [DamageCategory.plumbing]),
  general('General services', 'general-services', [
    DamageCategory.structural,
    DamageCategory.carpentry,
    DamageCategory.cleaningAndSanitation,
    DamageCategory.generalMaintenance,
  ]);

  const ServiceGroup(this.label, this.slug, this.categories);

  final String label;

  /// In a file's name.
  final String slug;

  final List<DamageCategory> categories;

  /// Every category is in one group.
  static ServiceGroup of(DamageCategory category) =>
      values.firstWhere((group) => group.categories.contains(category));
}
