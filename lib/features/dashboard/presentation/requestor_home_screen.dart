import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../shells/requestor/requestor_shell.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/my_reports/my_reports_providers.dart';
import '../../damage_reports/presentation/my_reports/widgets/report_pills.dart';
import '../../damage_reports/presentation/mobile_report_overview.dart';
import '../../user_management/presentation/profile_providers.dart';
import 'widgets/footer_card.dart';
import 'widgets/greeting_card.dart';
import 'widgets/recent_reports.dart';
import 'widgets/stats_grid.dart';
import 'widgets/status_banner.dart';

/// The faculty and staff home screen (Objective 7, Phase 3 redesign): a
/// greeting card overlapping the curved header, an urgent action banner,
/// a 2×2 overview grid, recent reports, and a GSU footer. All figures are
/// live (3.B).
class RequestorHomeScreen extends ConsumerWidget {
  const RequestorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(myReportsProvider);

    return ListView(
      // No negative top padding (2026-12-07): a list refuses one, and the
      // -44 here and the card's +44 cancelled out anyway.
      padding: EdgeInsets.only(bottom: requestorBottomInset(context)),
      children: [
        // Greeting card
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GreetingCard(),
        ),
        // Status banner (if needed)
        switch (reportsAsync.value) {
          Success(:final value) => _buildStatusBanner(context, ref, value),
          _ => const SizedBox.shrink(),
        },
        // Stats grid
        switch (reportsAsync.value) {
          Success(:final value) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: StatsGrid(
              overview: MobileReportOverview.of(value),
            ),
          ),
          _ => const SizedBox.shrink(),
        },
        // Recent reports
        switch (reportsAsync.value) {
          Success(:final value) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: RecentReportsSection(
              reports: value,
              onEmpty: () {},
            ),
          ),
          _ => const SizedBox.shrink(),
        },
        // Footer
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: FooterCard(),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(
    BuildContext context,
    WidgetRef ref,
    List<DamageReport> reports,
  ) {
    final urgentAction = findUrgentAction(reports);
    if (urgentAction == null) return const SizedBox.shrink();

    // Find the first report with this urgent action
    final reportId = reports.firstWhere(
      (r) => switch (urgentAction) {
        UrgentAction.confirmFixed => r.status == ReportStatus.forReview,
        UrgentAction.rateWork => r.status == ReportStatus.forReview,
        UrgentAction.viewOnHold => r.status == ReportStatus.onHold,
      },
    ).id;

    return StatusBanner(
      action: urgentAction,
      reportId: reportId,
      onTap: () {
        switch (urgentAction) {
          case UrgentAction.confirmFixed:
          case UrgentAction.rateWork:
            context.push(RoutePaths.staffReportDetailFor(reportId));
          case UrgentAction.viewOnHold:
            context.push(RoutePaths.staffReportDetailFor(reportId));
        }
      },
    );
  }
}


/// "Hello, Maria Santos", their department, and their reports by stage:
/// the brand's indigo with a gold rule, the one coloured card on the page.
///
/// Accounts do not record faculty versus staff, so the second line is the
/// person's department, or "Faculty & Staff" when there is none.
class _HomeHero extends ConsumerWidget {
  const _HomeHero({required this.reports});

  final AsyncValue<Result<List<DamageReport>>> reports;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = switch (ref.watch(signedInProfileProvider).value) {
      Success(:final value) => value,
      _ => null,
    };
    final name = person?.fullName;
    final department = person?.department?.trim();
    final overview = switch (reports.value) {
      Success(:final value) => ReportOverview.of(value),
      _ => null,
    };
    final failed = reports.value is Error;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.indigo800,
        borderRadius: AppRadius.xLarge,
        boxShadow: AppShadows.raised,
      ),
      child: Stack(
        children: [
          // A soft light circle in the corner, for depth.
          Positioned(
            right: -40,
            top: -60,
            child: Container(
              width: 180,
              height: 180,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x0FFFFFFF),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null ? 'Hello' : 'Hello, $name',
                  style: AppType.title.copyWith(
                    color: AppColors.onPrimary,
                    fontSize: 20,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  department == null || department.isEmpty
                      ? 'Faculty & Staff'
                      : department,
                  style: AppType.bodySmall.copyWith(
                    color: AppColors.sidebarMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 14,
                      color: AppColors.accentGold,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Reports Overview',
                      style: AppType.caps.copyWith(
                        color: AppColors.sidebarMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                // The counts as three tiles; the sentence they make is
                // what a screen reader hears.
                Semantics(
                  container: true,
                  label:
                      overview?.summary ??
                      (failed ? 'Counts unavailable' : 'Loading your reports'),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      for (final (label, count) in [
                        ('Active', overview?.active),
                        ('In progress', overview?.inProgress),
                        ('Completed', overview?.completed),
                      ]) ...[
                        if (label != 'Active')
                          const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _CountTile(
                            label: label,
                            count: failed ? null : count,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (failed) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Counts unavailable — pull down to try again.',
                    style: AppType.bodySmall.copyWith(
                      color: AppColors.sidebarMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One stage's count on the hero.
class _CountTile extends StatelessWidget {
  const _CountTile({required this.label, required this.count});

  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0x1AFFFFFF),
      borderRadius: AppRadius.large,
      border: Border.all(color: AppColors.sidebarDivider),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          count == null ? '—' : '$count',
          style: AppType.display.copyWith(
            color: AppColors.onPrimary,
            fontSize: 24,
            height: 30 / 24,
          ),
        ),
        Text(
          label,
          style: AppType.bodySmall.copyWith(color: AppColors.sidebarMuted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

/// One recent report: its photo, where it is, its damage type and stage,
/// and how long ago it was filed. Opens the report.
class _RecentReportRow extends StatelessWidget {
  const _RecentReportRow({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final category = shownCategoryOf(report);

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(RoutePaths.staffReportDetailFor(report.id)),
      child: Row(
        children: [
          _Thumbnail(report: report),
          const SizedBox(width: AppSpacing.md),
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
                        style: AppType.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      RelativeTime.stamp(report.submittedAt),
                      style: AppType.caps.copyWith(
                        fontSize: 11,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (category != null) HomeCategoryPill(category: category),
                    StatusChip.requestor(
                      report.status,
                      rescheduled: report.isRescheduled,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
        ],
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
    // A faint picture mark, so a report with no photo (or one still
    // loading) does not read as a blank hole in the row.
    final placeholder = ColoredBox(
      color: AppColors.primaryTint,
      child: Center(
        child: Icon(
          Icons.image_rounded,
          size: 22,
          color: AppColors.primary.withValues(alpha: 0.55),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: AppRadius.medium,
      child: SizedBox.square(
        dimension: 52,
        child: report.photoUrls.isEmpty
            ? placeholder
            : Image.network(
                report.photoUrls.first,
                fit: BoxFit.cover,
                cacheWidth: 104,
                semanticLabel: 'Photo of the damage',
                errorBuilder: (_, _, _) => placeholder,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }
}
