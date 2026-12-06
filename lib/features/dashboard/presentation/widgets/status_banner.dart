import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/enums/report_status.dart';
import '../../data/models/damage_report.dart';

/// Which urgent action needs the faculty's attention on a report.
enum UrgentAction {
  confirmFixed('Is it fixed?', 'A completed report awaits confirmation', Icons.check_circle_outline_rounded),
  rateWork('Rate the work', 'A confirmed report needs your rating', Icons.star_outline_rounded),
  viewOnHold('On hold', 'A report is on hold - view the reason', Icons.pause_circle_outline_rounded);

  const UrgentAction(this.title, this.subtitle, this.icon);

  final String title;
  final String subtitle;
  final IconData icon;
}

/// Finds the most urgent action needed from a list of reports.
/// Returns null if there's nothing to do.
UrgentAction? findUrgentAction(List<DamageReport> reports) {
  // Priority order:
  // 1. forReview (needs confirmation/rating)
  // 2. onHold (needs attention/view reason)

  for (final report in reports) {
    if (report.status == ReportStatus.forReview) {
      // Check if it needs confirmation or rating based on workflow
      return UrgentAction.confirmFixed;
    }
  }

  for (final report in reports) {
    if (report.status == ReportStatus.onHold) {
      return UrgentAction.viewOnHold;
    }
  }

  return null;
}

/// A status banner showing the most urgent action needed (Objective 7, Phase 3).
/// Shown only when something requires immediate attention.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    required this.action,
    required this.reportId,
    required this.onTap,
    super.key,
  });

  final UrgentAction action;
  final String reportId;
  final VoidCallback onTap;

  Color get _backgroundColor => switch (action) {
    UrgentAction.confirmFixed => AppColors.infoFill,
    UrgentAction.rateWork => AppColors.warningFill,
    UrgentAction.viewOnHold => AppColors.warningFill,
  };

  Color get _foregroundColor => switch (action) {
    UrgentAction.confirmFixed => AppColors.info,
    UrgentAction.rateWork => AppColors.warning,
    UrgentAction.viewOnHold => AppColors.warning,
  };

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _backgroundColor,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      border: Border.all(
        color: _foregroundColor.withValues(alpha: 0.3),
      ),
    ),
    child: Row(
      children: [
        Icon(action.icon, color: _foregroundColor, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                action.title,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: _foregroundColor,
                  fontWeight: FontWeight.w600,
                ) ?? TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _foregroundColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                action.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _foregroundColor.withValues(alpha: 0.8),
                  fontSize: 12,
                ) ?? TextStyle(
                  fontSize: 12,
                  color: _foregroundColor.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        TextButton(
          onPressed: onTap,
          child: Text(
            'View',
            style: TextStyle(
              color: _foregroundColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
