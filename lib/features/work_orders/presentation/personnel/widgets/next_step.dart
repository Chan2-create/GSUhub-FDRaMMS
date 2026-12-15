import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_typography.dart';
import 'personnel_widgets.dart';

/// A work order's steps for the technician (2026-12-16), so the page
/// always says what to do next: one button at the top, and a checklist
/// over Mark Complete. The database asks for the same three things before
/// it takes the work as finished.
enum WorkStep {
  start('Start work', Icons.play_arrow_rounded),
  findings('Record what you found', Icons.search_rounded),
  proof('Add a proof photo', Icons.add_a_photo_rounded),
  finish('Mark Complete', Icons.check_circle_rounded);

  const WorkStep(this.label, this.icon);

  final String label;
  final IconData icon;

  /// "NEXT STEP · 2 OF 4".
  String get caption => 'NEXT STEP · ${index + 1} OF ${values.length}';

  /// What comes next once the work has started.
  static WorkStep after({required bool diagnosed, required bool hasProof}) =>
      !diagnosed
      ? findings
      : !hasProof
      ? proof
      : finish;
}

/// The one thing to do next, as a caption and a full-width button.
class NextStepButton extends StatelessWidget {
  const NextStepButton({
    required this.step,
    required this.onPressed,
    this.label,
    this.icon,
    this.busy = false,
    super.key,
  });

  static const Key buttonKey = ValueKey('next-step');

  final WorkStep step;
  final VoidCallback onPressed;

  /// In place of the step's own: "Starting…", "Write what you did".
  final String? label;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(step.caption, style: AppType.caps),
      const SizedBox(height: 6),
      FilledButton.icon(
        key: buttonKey,
        onPressed: busy ? null : onPressed,
        icon: Icon(icon ?? step.icon),
        label: Text(label ?? step.label),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
    ],
  );
}

/// One line of the checklist: what is asked, whether it is done, and
/// where to do it.
class CompletionCheck {
  const CompletionCheck({
    required this.label,
    required this.done,
    required this.onDo,
    this.note,
    this.required = true,
  });

  final String label;
  final bool done;
  final VoidCallback onDo;

  /// Under the label while it is not done.
  final String? note;

  /// Whether the work can be marked complete without it.
  final bool required;
}

/// What the work still needs before Mark Complete (2026-12-16; found out
/// by pressing before): each line ticked as it is done, and pressed to go
/// and do it while it is not.
class CompletionChecklist extends StatelessWidget {
  const CompletionChecklist({required this.checks, super.key});

  final List<CompletionCheck> checks;

  @override
  Widget build(BuildContext context) {
    final missing = checks.where((c) => c.required && !c.done).length;
    return PersonnelCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(switch (missing) {
              0 => 'Ready to mark complete',
              1 => '1 thing left before you mark it complete',
              _ => '$missing things left before you mark it complete',
            }, style: AppType.title),
          ),
          const SizedBox(height: 6),
          for (final check in checks) _CheckLine(check: check),
        ],
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine({required this.check});

  final CompletionCheck check;

  @override
  Widget build(BuildContext context) {
    final done = check.done;
    final (icon, color) = done
        ? (Icons.check_circle_rounded, AppColors.success)
        : (
            Icons.radio_button_unchecked_rounded,
            check.required ? AppColors.warning : AppColors.textMuted,
          );
    return Semantics(
      button: !done,
      label: [
        check.label,
        if (done) 'done' else 'not done',
        if (!done) ?check.note,
      ].join(', '),
      excludeSemantics: true,
      onTap: done ? null : check.onDo,
      child: InkWell(
        onTap: done ? null : check.onDo,
        borderRadius: AppRadius.medium,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      check.label,
                      style: AppType.body.copyWith(
                        color: done
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                      ),
                    ),
                    if (!done)
                      if (check.note case final note?)
                        Text(note, style: AppType.bodySmall),
                  ],
                ),
              ),
              if (!done)
                Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
