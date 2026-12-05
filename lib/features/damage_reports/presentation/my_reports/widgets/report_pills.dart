import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_text_styles.dart';
import '../../../../../core/constants/damage_categories.dart';
import '../../../../../core/widgets/category_chip.dart';
import '../../../data/models/damage_report.dart';

/// The damage type a requestor's report card shows: the one GSU confirmed
/// once there is one, otherwise the type the requestor suggested (3.C).
/// Never the keyword classifier's unreviewed guess (3.B). Null when
/// neither exists yet.
DamageCategory? shownCategoryOf(DamageReport report) =>
    confirmedCategoryOf(report) ?? report.requestorCategory;

/// The damage type GSU has decided on, or null until it has (Objective
/// 3.B): an administrator set it by hand, confirmed it with the official
/// priority (Objective 4.C), or approved the report with it. The keyword
/// classifier's guess (4.A) on a report still in review — or one turned
/// down, merged or archived — is not GSU's decision, so the detail page
/// does not present it as one.
///
/// The rule is [DamageReport.officialCategory], which the console's report
/// page follows too, so the phone and the console never disagree on what
/// is official (2026-11-16).
DamageCategory? confirmedCategoryOf(DamageReport report) =>
    report.officialCategory;

/// The room part of where a report was filed: what its location says
/// beyond the building's own name — "Engineering Building, Room 101" gives
/// "Room 101". Null when the location names only the building.
String? roomOf(DamageReport report) {
  final location = report.locationDescription?.trim();
  if (location == null || location.isEmpty) return null;
  final building = report.facilityName?.trim();
  if (building == null || building.isEmpty) return location;
  if (location == building) return null;
  final prefix = '$building, ';
  return location.startsWith(prefix)
      ? location.substring(prefix.length)
      : location;
}

/// A category in the faculty and staff app's words — "Electrical", "HVAC"
/// — the admin console's short labels in sentence case.
String requestorCategoryLabel(DamageCategory category) {
  final short = CategoryChip.shortLabelOf(category);
  return category == DamageCategory.airConditioning
      ? short
      : short[0] + short.substring(1).toLowerCase();
}

/// The home screen's category pill: white on navy (Figma `170:2050`).
class HomeCategoryPill extends StatelessWidget {
  const HomeCategoryPill({required this.category, super.key});

  final DamageCategory category;

  // In the category's own colours, with its icon (2026-12-05): the same
  // look as the console's category chip, light and dark.
  @override
  Widget build(BuildContext context) {
    final colors = CategoryChip.colorsOf(category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              CategoryChip.iconOf(category),
              size: 13,
              color: colors.foreground,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            requestorCategoryLabel(category),
            style: AppTextStyles.requestorChip.copyWith(
              color: colors.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// My Reports' category pill: brown on sand (Figma `169:1251`).
class MyReportsCategoryPill extends StatelessWidget {
  const MyReportsCategoryPill({required this.category, super.key});

  final DamageCategory category;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.warmFill,
      borderRadius: AppRadius.xLarge,
    ),
    child: Text(
      requestorCategoryLabel(category),
      style: AppTextStyles.myReportsCategory,
    ),
  );
}

/// Where a report is, as its card heads it — "AB Bldg, Room 101".
String reportPlaceOf(DamageReport report) =>
    report.locationDescription ?? report.facilityName ?? report.title;
