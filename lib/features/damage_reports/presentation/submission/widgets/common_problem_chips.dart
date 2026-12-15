import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_typography.dart';
import '../common_problems.dart';

/// [commonProblems] as chips over the title's field; the one the title
/// says is marked. A press fills the title in, a second takes it out.
class CommonProblemChips extends StatelessWidget {
  const CommonProblemChips({
    required this.title,
    required this.enabled,
    required this.onPicked,
    super.key,
  });

  final String title;
  final bool enabled;

  /// The title to write: the problem, or nothing when it was taken out.
  final ValueChanged<String> onPicked;

  static Key chipKey(String problem) => ValueKey('problem-$problem');

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      for (final problem in commonProblems)
        ChoiceChip(
          key: chipKey(problem),
          label: Text(problem),
          labelStyle: AppType.bodySmall.copyWith(
            color: title.trim() == problem
                ? AppColors.textOnDark
                : AppColors.textStrong,
          ),
          selected: title.trim() == problem,
          showCheckmark: false,
          // Three to a row on a phone.
          labelPadding: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          selectedColor: AppColors.primaryFill,
          onSelected: enabled
              ? (picked) => onPicked(picked ? problem : '')
              : null,
        ),
    ],
  );
}
