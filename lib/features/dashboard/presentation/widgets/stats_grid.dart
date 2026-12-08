import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../damage_reports/presentation/mobile_report_overview.dart';

/// A single stat tile in the 2×2 grid: icon in a tinted circle, big number,
/// label, and gray helper line. Tappable to filter My Reports by that group.
class _StatTile extends StatelessWidget {
  const _StatTile({required this.group, required this.count});

  final MobileReportGroup group;
  final int count;

  @override
  Widget build(BuildContext context) {
    void open() => context.go(RoutePaths.staffMyReports);
    // One button to a screen reader: "2 Pending" (2026-12-08).
    return Semantics(
      container: true,
      button: true,
      label: '$count ${group.label}',
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(onTap: open, child: _tile(context)),
    );
  }

  Widget _tile(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Icon in tinted circle
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryTintStrong,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
          alignment: Alignment.center,
          child: Icon(group.icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(height: 10),
        // Big number
        Text(
          '$count',
          style:
              Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ) ??
              TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
        ),
        const SizedBox(height: 2),
        // Label
        Text(
          group.label,
          style:
              Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ) ??
              TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
        ),
        const SizedBox(height: 4),
        // Helper line
        Container(
          height: 2,
          width: 24,
          decoration: BoxDecoration(
            color: AppColors.accentGold,
            borderRadius: const BorderRadius.all(Radius.circular(1)),
          ),
        ),
      ],
    ),
  );
}

/// The 2×2 grid of report status overview on the home screen (Objective 7,
/// Phase 3): Pending, In Progress, For Confirmation, Completed. Each shows
/// an icon in a tinted circle, the count, and a label. Tappable to filter
/// My Reports. The numbers must add up to the active report count.
class StatsGrid extends StatelessWidget {
  const StatsGrid({required this.overview, super.key});

  final MobileReportOverview overview;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Header with Live indicator
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'My reports overview · ',
              style:
                  Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ) ??
                  TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
            ),
            Text(
              'Live',
              style:
                  Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ) ??
                  TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      // 2×2 grid
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: GridView.count(
          // None of the screen's safe-area padding, which a grid takes by
          // default: it left a gap below the tiles (2026-12-08).
          padding: EdgeInsets.zero,
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: [
            _StatTile(
              group: MobileReportGroup.pending,
              count: overview.pending,
            ),
            _StatTile(
              group: MobileReportGroup.inProgress,
              count: overview.inProgress,
            ),
            _StatTile(
              group: MobileReportGroup.forConfirmation,
              count: overview.forConfirmation,
            ),
            _StatTile(
              group: MobileReportGroup.completed,
              count: overview.completed,
            ),
          ],
        ),
      ),
    ],
  );
}
