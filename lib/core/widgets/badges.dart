import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import 'feedback_states.dart';

/// A small label (2026-12-05; merging the private pills): a role, an
/// account state, a request's state. Report statuses and priorities have
/// their own chips (`StatusChip`, `PriorityChip`).
class AppBadge extends StatelessWidget {
  const AppBadge({
    required this.label,
    super.key,
    this.tone = NoticeTone.neutral,
    this.icon,
    this.color,
  });

  final String label;
  final NoticeTone tone;
  final IconData? icon;

  /// An ink of its own (a role's colour), over [tone]'s.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink =
        color ??
        switch (tone) {
          NoticeTone.info => AppColors.info,
          NoticeTone.success => AppColors.success,
          NoticeTone.warning => AppColors.warning,
          NoticeTone.danger => AppColors.danger,
          NoticeTone.neutral => AppColors.textSecondary,
        };
    final fill = color != null
        ? ink.withValues(alpha: 0.12)
        : switch (tone) {
            NoticeTone.info => AppColors.infoFill,
            NoticeTone.success => AppColors.successFill,
            NoticeTone.warning => AppColors.warningFill,
            NoticeTone.danger => AppColors.dangerFill,
            NoticeTone.neutral => AppColors.surfaceControl,
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadius.pill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: 13, color: ink),
            const SizedBox(width: 4),
          ],
          Text(label, style: AppType.caps.copyWith(color: ink, fontSize: 11.5)),
        ],
      ),
    );
  }
}

/// A count in a small pill (2026-12-05; merging four copies): beside a
/// tab, a column's title, a nav item. Nothing shows for zero unless
/// [showZero].
class CountBadge extends StatelessWidget {
  const CountBadge({
    required this.count,
    super.key,
    this.emphasis = false,
    this.showZero = false,
  });

  final int count;

  /// The gold of something waiting on the person; neutral otherwise.
  final bool emphasis;

  final bool showZero;

  @override
  Widget build(BuildContext context) {
    if (count == 0 && !showZero) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: emphasis ? AppColors.accentGold : AppColors.surfaceControl,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: AppType.caps.copyWith(
          fontSize: 12,
          letterSpacing: 0,
          color: emphasis ? AppColors.indigo950 : AppColors.textSecondary,
        ),
      ),
    );
  }
}
