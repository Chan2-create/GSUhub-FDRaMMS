import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/service_feedback.dart';

/// The word for a rating of [stars]: the workmanship rating of GSU's job
/// order form (2026-12-05; it was Poor to Excellent), beside the stars, in
/// Analytics and in the export.
String ratingWord(int stars) => switch (stars) {
  1 => 'Poor',
  2 => 'Unsatisfactory',
  3 => 'Satisfactory',
  4 => 'Very Satisfactory',
  5 => 'Outstanding',
  _ => '',
};

/// The word for an average of ratings, rounded to the nearest whole star.
String ratingWordForAverage(double average) =>
    ratingWord(average.round().clamp(1, 5));

/// "4 – Very Satisfactory", as the export writes a rating.
String ratingWithWord(int stars) => '$stars – ${ratingWord(stars)}';

/// Five stars, filled gold up to [value] and outlined in sand beyond it
/// (Figma 169:1797). Tappable when [onChanged] is given; each star is a
/// 48px target with its own label for screen readers.
class StarRating extends StatelessWidget {
  const StarRating({
    required this.value,
    required this.label,
    super.key,
    this.onChanged,
    this.size = 40,
  });

  /// 0 for not rated yet.
  final int value;

  /// What is being rated, for screen readers — "Response time".
  final String label;

  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final stars = [
      for (var star = 1; star <= ServiceFeedback.maxRating; star++)
        _Star(
          filled: star <= value,
          size: size,
          semanticLabel:
              '$label: $star of ${ServiceFeedback.maxRating}, '
              '${ratingWord(star)}',
          selected: star == value,
          onTap: onChanged == null ? null : () => onChanged!(star),
        ),
    ];

    if (onChanged == null) {
      return Semantics(
        label: value == 0
            ? '$label: not rated'
            : '$label: $value of ${ServiceFeedback.maxRating}, '
                  '${ratingWord(value)}',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: stars),
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: stars);
  }
}

class _Star extends StatelessWidget {
  const _Star({
    required this.filled,
    required this.size,
    required this.semanticLabel,
    required this.selected,
    this.onTap,
  });

  final bool filled;
  final double size;
  final String semanticLabel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      filled ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      // An empty star at 3:1, as a control's edge must be (2026-12-05; was
      // the timeline's pale rail).
      color: filled ? AppColors.accentGold : AppColors.inputOutline,
    );
    if (onTap == null) return icon;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: size * 0.7,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }
}
