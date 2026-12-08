import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../../../damage_reports/presentation/my_reports/widgets/report_pills.dart';

/// One recent report: its photo, where it is, its damage type and stage,
/// and how long ago it was filed. Opens the report.
///
/// Where, not the title, as on the home screen before the redesign: the
/// place is what a requestor recognises a report by. The stage is in the
/// faculty app's own words ("Pending", "In Progress"), as on My Reports.
class RecentReportCard extends StatelessWidget {
  const RecentReportCard({required this.report, super.key});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final category = shownCategoryOf(report);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RoutePaths.staffReportDetailFor(report.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _Thumbnail(report: report),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            reportPlaceOf(report),
                            style: textTheme.labelMedium?.copyWith(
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
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (category != null)
                          HomeCategoryPill(category: category),
                        StatusChip.requestor(
                          report.status,
                          rescheduled: report.isRescheduled,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
            ],
          ),
        ),
      ),
    );
  }
}

/// The report's first photo, or a picture mark when it has none.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceMuted,
      child: Center(
        child: Icon(Icons.image_rounded, color: AppColors.textFaint),
      ),
    );
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      child: SizedBox.square(
        dimension: 56,
        child: report.photoUrls.isEmpty
            ? placeholder
            : Image.network(
                report.photoUrls.first,
                fit: BoxFit.cover,
                cacheWidth: 112,
                semanticLabel: 'Photo of the damage',
                errorBuilder: (_, _, _) => placeholder,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }
}

/// "Recent reports": the three latest, newest first (Objective 7, Phase 3).
///
/// While they load, placeholders; if the read fails, why and Try again;
/// with none, how to file one. No "See all": the bar's Reports tab is that
/// button already (2026-11-26).
class RecentReportsSection extends StatelessWidget {
  const RecentReportsSection({
    required this.reports,
    required this.onRetry,
    super.key,
  });

  final AsyncValue<Result<List<DamageReport>>> reports;
  final VoidCallback onRetry;

  /// How many recent reports the home screen lists.
  static const int recentCount = 3;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Recent reports',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 12),
        AsyncValueView<List<DamageReport>>(
          value: reports,
          isEmpty: (list) => list.isEmpty,
          emptyIcon: Icons.assignment_rounded,
          emptyMessage: 'No reports yet. Tap + Report to file damage.',
          onRetry: onRetry,
          loading: Skeleton.cards(height: 80, gap: 10),
          data: (list) => Column(
            children: [
              for (final report in list.take(recentCount))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: RecentReportCard(report: report),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
