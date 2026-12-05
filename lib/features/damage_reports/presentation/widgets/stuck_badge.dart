import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';

/// "STUCK" beside a report that has waited too long in one status
/// (2026-12-01): an icon and the word, never colour alone.
class StuckBadge extends StatelessWidget {
  const StuckBadge({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: Icon(
          Icons.hourglass_bottom_rounded,
          size: 14,
          color: AppColors.statusWorkingInk,
        ),
      ),
      const SizedBox(width: 4),
      Text(
        'Stuck',
        style: AppTextStyles.statusChip.copyWith(
          color: AppColors.statusWorkingInk,
          fontSize: 12,
          letterSpacing: 0,
        ),
      ),
    ],
  );
}
