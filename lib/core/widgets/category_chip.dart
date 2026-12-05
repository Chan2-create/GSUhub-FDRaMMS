import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';

import '../constants/app_text_styles.dart';
import '../constants/damage_categories.dart';

/// Soft background and strong foreground for one damage category.
typedef CategoryColors = ({Color background, Color foreground});

/// A damage category as a pill — "ELECTRICAL" (Figma `200:4316`).
///
/// One palette for the whole app, so a category reads the same colour on
/// the personnel table and in Analytics. Taken from the Personnel frame,
/// the only design that ties colours to the manuscript's real categories:
/// it draws four of the seven (electrical, plumbing, air conditioning as
/// "HVAC", general as "GENERAL"). Structural, carpentry and cleaning follow
/// the same pale-fill, dark-text pattern.
class CategoryChip extends StatelessWidget {
  const CategoryChip({required this.category, super.key});

  final DamageCategory category;

  static CategoryColors colorsOf(DamageCategory category) => switch (category) {
    DamageCategory.electrical => (
      background: AppColors.categoryElectricalFill,
      foreground: AppColors.categoryElectricalInk,
    ),
    DamageCategory.plumbing => (
      background: AppColors.categoryPlumbingFill,
      foreground: AppColors.categoryPlumbingInk,
    ),
    DamageCategory.structural => (
      background: AppColors.categoryStructuralFill,
      foreground: AppColors.categoryStructuralInk,
    ),
    DamageCategory.carpentry => (
      background: AppColors.categoryCarpentryFill,
      foreground: AppColors.categoryCarpentryInk,
    ),
    DamageCategory.airConditioning => (
      background: AppColors.categoryCoolingFill,
      foreground: AppColors.categoryCoolingInk,
    ),
    DamageCategory.cleaningAndSanitation => (
      background: AppColors.categoryCleaningFill,
      foreground: AppColors.categoryCleaningInk,
    ),
    DamageCategory.generalMaintenance => (
      background: AppColors.categoryGeneralFill,
      foreground: AppColors.categoryGeneralInk,
    ),
  };

  /// The pill's short label. The design abbreviates where the full name
  /// would not fit its column — "HVAC", "GENERAL" — and the rest follow.
  static String shortLabelOf(DamageCategory category) => switch (category) {
    DamageCategory.electrical => 'ELECTRICAL',
    DamageCategory.plumbing => 'PLUMBING',
    DamageCategory.structural => 'STRUCTURAL',
    DamageCategory.carpentry => 'CARPENTRY',
    DamageCategory.airConditioning => 'HVAC',
    DamageCategory.cleaningAndSanitation => 'CLEANING',
    DamageCategory.generalMaintenance => 'GENERAL',
  };

  /// A glyph per category, for the Analytics issue list.
  static IconData iconOf(DamageCategory category) => switch (category) {
    DamageCategory.electrical => Icons.bolt_rounded,
    DamageCategory.plumbing => Icons.water_drop_rounded,
    DamageCategory.structural => Icons.foundation_rounded,
    DamageCategory.carpentry => Icons.carpenter_rounded,
    DamageCategory.airConditioning => Icons.ac_unit_rounded,
    DamageCategory.cleaningAndSanitation => Icons.cleaning_services_rounded,
    DamageCategory.generalMaintenance => Icons.handyman_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final colors = colorsOf(category);
    return Tooltip(
      message: category.label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: AppRadius.large,
        ),
        child: Text(
          shortLabelOf(category),
          style: AppTextStyles.categoryChip.copyWith(color: colors.foreground),
          maxLines: 1,
        ),
      ),
    );
  }
}
