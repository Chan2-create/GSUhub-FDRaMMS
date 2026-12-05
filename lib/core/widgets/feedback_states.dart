import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';

/// Nothing to show yet (2026-12-05; merging five private copies): an
/// icon, a sentence that says what to do next, and optionally the action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.message,
    super.key,
    this.icon = Icons.inbox_rounded,
    this.title,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final String message;
  final IconData icon;

  /// A short heading above [message]; most lists need none.
  final String? title;

  final String? actionLabel;
  final VoidCallback? onAction;

  /// Less padding, for a small card.
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      vertical: compact ? AppSpacing.lg : AppSpacing.xxl,
      horizontal: AppSpacing.lg,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.surfaceSunken,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 24, color: AppColors.textFaint),
        ),
        const SizedBox(height: AppSpacing.md),
        if (title case final title?) ...[
          Text(title, textAlign: TextAlign.center, style: AppType.subtitle),
          const SizedBox(height: AppSpacing.xs),
        ],
        Text(message, textAlign: TextAlign.center, style: AppType.bodySmall),
        if (actionLabel case final label?) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(onPressed: onAction, child: Text(label)),
        ],
      ],
    ),
  );
}

/// Something could not be read (2026-12-05): what happened in plain words,
/// and Try again where it can be.
class ErrorState extends StatelessWidget {
  const ErrorState({required this.message, super.key, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      vertical: AppSpacing.xxl,
      horizontal: AppSpacing.lg,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.dangerFill,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.error_outline_rounded,
            size: 24,
            color: AppColors.danger,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(message, textAlign: TextAlign.center, style: AppType.bodySmall),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.md),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ],
    ),
  );
}

/// What an [InlineNotice] says, which sets its colour and icon.
enum NoticeTone { info, success, warning, danger, neutral }

/// A sentence the page wants noticed (2026-12-05; merging seven private
/// notes): an icon and text on a tinted ground, never colour alone.
class InlineNotice extends StatelessWidget {
  const InlineNotice({
    required this.message,
    super.key,
    this.tone = NoticeTone.info,
    this.title,
    this.icon,
    this.action,
  });

  final String message;
  final NoticeTone tone;
  final String? title;
  final IconData? icon;

  /// A button at the end: "Review now".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (fill, ink, defaultIcon) = switch (tone) {
      NoticeTone.info => (
        AppColors.infoFill,
        AppColors.info,
        Icons.info_outline_rounded,
      ),
      NoticeTone.success => (
        AppColors.successFill,
        AppColors.success,
        Icons.check_circle_outline_rounded,
      ),
      NoticeTone.warning => (
        AppColors.warningFill,
        AppColors.warning,
        Icons.warning_amber_rounded,
      ),
      NoticeTone.danger => (
        AppColors.dangerFill,
        AppColors.danger,
        Icons.error_outline_rounded,
      ),
      NoticeTone.neutral => (
        AppColors.surfaceSunken,
        AppColors.textSecondary,
        Icons.info_outline_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadius.medium,
        border: Border.all(color: ink.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 20, color: ink),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title case final title?)
                  Text(title, style: AppType.label.copyWith(color: ink)),
                Text(
                  message,
                  style: AppType.bodySmall.copyWith(
                    color: tone == NoticeTone.neutral
                        ? AppColors.textSecondary
                        : ink,
                  ),
                ),
              ],
            ),
          ),
          if (action case final action?) ...[
            const SizedBox(width: AppSpacing.sm),
            action,
          ],
        ],
      ),
    );
  }
}
