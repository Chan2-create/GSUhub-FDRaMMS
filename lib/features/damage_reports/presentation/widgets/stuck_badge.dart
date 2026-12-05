import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';

/// "STUCK" beside a report that has waited too long in one status
/// (2026-12-01): an icon and the word, never colour alone.
class StuckBadge extends StatelessWidget {
  const StuckBadge({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.statusWorkingFill,
      borderRadius: AppRadius.small,
      border: Border.all(color: AppColors.statusWorkingInk),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.hourglass_bottom_rounded,
              size: 12,
              color: AppColors.statusWorkingInk,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            'STUCK',
            style: AppTextStyles.statusChip.copyWith(
              color: AppColors.statusWorkingInk,
            ),
          ),
        ],
      ),
    ),
  );
}
