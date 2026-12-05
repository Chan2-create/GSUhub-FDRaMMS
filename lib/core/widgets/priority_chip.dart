import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../enums/priority_level.dart';

/// Priority pill for reports and work orders (Figma `196:1371`).
///
/// **Filled** when the priority is confirmed and **outlined** when it is
/// not. Until an administrator confirms a report's official priority
/// (Objective 4.C), the only value there is to show is the requestor's
/// own selection — and manuscript §1.2 is explicit that this "does not
/// solely determine the official priority level". Drawing the two
/// identically would present a requestor's guess as a GSU decision.
class PriorityChip extends StatelessWidget {
  const PriorityChip({
    required this.level,
    super.key,
    this.confirmed = true,
    this.dense = false,
  });

  final PriorityLevel level;

  /// False for a requestor's initial priority awaiting confirmation.
  final bool confirmed;

  /// Smaller pill for Kanban cards and queue cards.
  final bool dense;

  static const String unconfirmedTooltip =
      'Initial priority — pending administrator confirmation';

  static (Color, Color) paletteFor(PriorityLevel level) => switch (level) {
    PriorityLevel.low => (
      AppColors.priorityLowBackground,
      AppColors.priorityLowForeground,
    ),
    PriorityLevel.medium => (
      AppColors.priorityMediumBackground,
      AppColors.priorityMediumForeground,
    ),
    PriorityLevel.high => (
      AppColors.priorityHighBackground,
      AppColors.priorityHighForeground,
    ),
    PriorityLevel.critical => (
      AppColors.priorityCriticalBackground,
      AppColors.priorityCriticalForeground,
    ),
  };

  /// The one colour that marks [level] on a light surface: an outlined
  /// chip's border and text, a chart's bar. The filled chip's text colour
  /// for every level but CRITICAL, whose text is white on red, so there
  /// the fill, lest it become white-on-white.
  static Color inkFor(PriorityLevel level) {
    final (background, foreground) = paletteFor(level);
    if (level != PriorityLevel.critical) return foreground;
    // The fill's deep red vanishes on the dark surface (2026-12-05).
    return AppColors.brightness == Brightness.dark
        ? AppColors.danger
        : background;
  }

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = paletteFor(level);
    final outlineColor = inkFor(level);

    final chip = Container(
      padding: dense
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: confirmed ? background : AppColors.surface,
        borderRadius: AppRadius.pill,
        border: Border.all(
          color: confirmed ? background : outlineColor,
          width: confirmed ? 1 : 1.2,
        ),
      ),
      // The scale's small capitals (2026-12-05); the word names the level,
      // so the colour is never alone.
      child: Text(
        confirmed ? level.label : '${level.label}*',
        style: AppType.caps
            .copyWith(fontSize: dense ? 11 : 12, letterSpacing: 0.4)
            .copyWith(color: confirmed ? foreground : outlineColor),
      ),
    );

    if (confirmed) return chip;
    return Tooltip(message: unconfirmedTooltip, child: chip);
  }
}
