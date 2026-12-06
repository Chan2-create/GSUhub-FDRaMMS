import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../damage_reports/data/models/damage_report.dart';

/// One recent report card: photo, title, location, status, and timestamp.
class RecentReportCard extends StatelessWidget {
  const RecentReportCard({
    required this.report,
    super.key,
  });

  final DamageReport report;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => context.push(RoutePaths.staffReportDetailFor(report.id)),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          // Photo thumbnail
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: const BorderRadius.all(Radius.circular(8)),
            ),
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            child: report.photoUrls.isNotEmpty
                ? Image.network(
                  report.photoUrls.first,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  cacheWidth: 112,
                  semanticLabel: 'Photo of the damage',
                  errorBuilder: (_, _, _) => Icon(
                    Icons.broken_image_rounded,
                    color: AppColors.textFaint,
                  ),
                )
                : Icon(
                  Icons.image_rounded,
                  color: AppColors.textFaint,
                ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title and timestamp
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        report.title ?? report.locationDescription ?? 'Report',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ) ?? TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      RelativeTime.stamp(report.submittedAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ) ?? TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Location
                Text(
                  report.locationDescription ?? 'On campus',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ) ?? TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                // Status chip
                StatusChip.report(report.status),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Recent reports section: the 3 latest reports plus a "See all" link
/// (Objective 7, Phase 3). Empty state points to + Report.
class RecentReportsSection extends StatelessWidget {
  const RecentReportsSection({
    required this.reports,
    required this.onEmpty,
    super.key,
  });

  final List<DamageReport> reports;
  final VoidCallback onEmpty;

  static const int _maxRecent = 3;

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent reports',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ) ?? const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.assignment_rounded,
                    size: 32,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No reports yet',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap + Report to file damage',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
              Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent reports',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ) ?? TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextButton(
                onPressed: () => context.go(RoutePaths.staffMyReports),
                child: const Text('See all'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: [
              for (final report in reports.take(_maxRecent))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: RecentReportCard(report: report),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
