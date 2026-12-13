import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_typography.dart';
import '../../../../../core/constants/damage_categories.dart';

/// The Work Order Form's "THINK SAFETY!!!" box, brought to the moment it
/// matters (2026-12-13): pressing Start work shows a short checklist first,
/// one line for the kind of job and the rest for every job, and the work
/// starts only on "I'm ready". Nothing is recorded; it is a reminder.
///
/// True when the technician is ready to start, false when they backed out.
Future<bool> confirmSafetyCheck(
  BuildContext context,
  DamageCategory category,
) async {
  // A message still showing would sit over the sheet.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final ready = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    // As tall as the list, scrolling on a short screen.
    isScrollControlled: true,
    // Over the whole app: from the page's own navigator the tab bar's
    // raised scan button covered "Not yet" (2026-12-13).
    useRootNavigator: true,
    builder: (sheet) => _SafetyCheckSheet(category: category),
  );
  return ready ?? false;
}

/// The one line for this kind of job, or null when the general lines
/// cover it.
String? safetyLineFor(DamageCategory category) => switch (category) {
  DamageCategory.electrical =>
    'Switch off the power at the breaker and check the line is dead before '
        'you touch any wiring.',
  DamageCategory.plumbing =>
    'Close the water valve before you open any pipe or fitting.',
  DamageCategory.structural =>
    'Check that the ceiling, wall or floor is stable before you work near '
        'it.',
  DamageCategory.carpentry =>
    'Keep blades guarded, and unplug power tools before you change a bit or '
        'blade.',
  DamageCategory.airConditioning =>
    'Switch off the unit at the breaker before you open it.',
  DamageCategory.cleaningAndSanitation =>
    'Read the label on each chemical, never mix them, and keep the room '
        'aired.',
  DamageCategory.generalMaintenance => null,
};

/// The lines for every job.
const List<(IconData, String)> generalSafetyLines = [
  (
    Icons.back_hand_rounded,
    'Wear the right gear: gloves, safety shoes, and goggles where needed.',
  ),
  (Icons.stairs_rounded, 'Check that ladders are steady before you climb.'),
  (
    Icons.do_not_step_rounded,
    'Keep people out of the work area. Put up a sign if you need to.',
  ),
  (Icons.front_hand_rounded, 'If something looks unsafe, stop and tell GSU.'),
];

class _SafetyCheckSheet extends StatelessWidget {
  const _SafetyCheckSheet({required this.category});

  final DamageCategory category;

  @override
  Widget build(BuildContext context) {
    final forThisJob = safetyLineFor(category);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.health_and_safety_rounded,
                  color: AppColors.warning,
                  size: 28,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Semantics(
                    header: true,
                    // The form's own words, as printed on it.
                    child: Text('THINK SAFETY!!!', style: AppType.title),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Check these before you start the work.', style: AppType.body),
            const SizedBox(height: AppSpacing.md),
            if (forThisJob != null)
              _SafetyLine(
                icon: Icons.warning_amber_rounded,
                text: forThisJob,
                emphasis: true,
              ),
            for (final (icon, text) in generalSafetyLines)
              _SafetyLine(icon: icon, text: text),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text("I'm ready, start work"),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Not yet'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of the checklist: an icon and a sentence. The job's own line
/// sits on a pale warning ground so it is read first.
class _SafetyLine extends StatelessWidget {
  const _SafetyLine({
    required this.icon,
    required this.text,
    this.emphasis = false,
  });

  final IconData icon;
  final String text;
  final bool emphasis;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
    padding: emphasis
        ? const EdgeInsets.all(AppSpacing.sm)
        : const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    decoration: emphasis
        ? BoxDecoration(
            color: AppColors.warningFill,
            borderRadius: AppRadius.medium,
          )
        : null,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: 22,
            color: emphasis ? AppColors.warning : AppColors.textMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: emphasis
                ? AppType.body.copyWith(fontWeight: FontWeight.w600)
                : AppType.body,
          ),
        ),
      ],
    ),
  );
}
