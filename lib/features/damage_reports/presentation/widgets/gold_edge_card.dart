import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';

/// White with a gold left edge: the faculty app's report card, on the
/// report page and, since 2026-12-13, the Work Order Request card on the
/// report form's Problem step.
class GoldEdgeCard extends StatelessWidget {
  const GoldEdgeCard({
    required this.children,
    super.key,
    this.padding = const EdgeInsets.all(16),
  });

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  // Clipped rather than given a border radius: Flutter draws a one-sided
  // border only on a square box.
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: AppRadius.large,
      boxShadow: AppShadows.resting,
    ),
    child: ClipRRect(
      borderRadius: AppRadius.large,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(
            left: BorderSide(color: AppColors.accentGold, width: 4),
          ),
        ),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    ),
  );
}
