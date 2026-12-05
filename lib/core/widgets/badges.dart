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
          // Gives way, with an ellipsis, in a narrow table column.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caps.copyWith(color: ink),
            ),
          ),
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
    this.fill,
    this.ink,
    this.compact = false,
  });

  final int count;

  /// The gold of something waiting on the person; neutral otherwise.
  final bool emphasis;

  final bool showZero;

  /// Colours of its own, over [emphasis]'s: a status's fill and ink on a
  /// board column, the alert red on a bell.
  final Color? fill;
  final Color? ink;

  /// 16 tall, for a badge sitting on an icon.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (count == 0 && !showZero) return const SizedBox.shrink();
    final size = compact ? 16.0 : 22.0;
    return Container(
      constraints: BoxConstraints(minWidth: size),
      height: size,
      padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            fill ??
            (emphasis ? AppColors.accentGold : AppColors.surfaceControl),
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: AppType.caps.copyWith(
          fontSize: compact ? 10 : null,
          height: compact ? 1.3 : null,
          letterSpacing: 0,
          color:
              ink ?? (emphasis ? AppColors.indigo950 : AppColors.textSecondary),
        ),
      ),
    );
  }
}
