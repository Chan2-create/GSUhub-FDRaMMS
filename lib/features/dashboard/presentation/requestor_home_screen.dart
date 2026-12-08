import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/enums/report_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/result.dart';
import '../../../shells/requestor/requestor_shell.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/mobile_report_overview.dart';
import '../../damage_reports/presentation/my_reports/my_reports_providers.dart';
import 'widgets/footer_card.dart';
import 'widgets/greeting_card.dart';
import 'widgets/recent_reports.dart';
import 'widgets/stats_grid.dart';
import 'widgets/status_banner.dart';

/// The faculty and staff home screen (Objective 7, Phase 3 redesign): a
/// greeting card, an urgent action banner, a 2×2 overview grid, the three
/// most recent reports, and a GSU footer. All figures are live (3.B).
///
/// **2026-11-26:** no Submit Damage Report or My Reports tiles and no
/// View All: the bar's + opens the report form and its Reports tab opens
/// My Reports.
class RequestorHomeScreen extends ConsumerWidget {
  const RequestorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(myReportsProvider);
    final reports = switch (reportsAsync.value) {
      Success(:final value) => value,
      _ => null,
    };

    return ListView(
      // No negative top padding (2026-12-07): a list refuses one, and the
      // -44 here and the card's +44 cancelled out anyway.
      padding: EdgeInsets.only(bottom: requestorBottomInset(context)),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: GreetingCard(),
        ),
        // The banner and the counts once the reports are in; while they
        // load, or if the read fails, Recent reports below says so.
        if (reports != null) ...[
          _statusBanner(context, reports),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: StatsGrid(overview: MobileReportOverview.of(reports)),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: RecentReportsSection(
            reports: reportsAsync,
            onRetry: () => ref.invalidate(myReportsProvider),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: FooterCard(),
        ),
      ],
    );
  }

  Widget _statusBanner(BuildContext context, List<DamageReport> reports) {
    final urgentAction = findUrgentAction(reports);
    if (urgentAction == null) return const SizedBox.shrink();

    final status = switch (urgentAction) {
      UrgentAction.confirmFixed ||
      UrgentAction.rateWork => ReportStatus.forReview,
      UrgentAction.viewOnHold => ReportStatus.onHold,
    };
    final reportId = reports.firstWhere((r) => r.status == status).id;

    return StatusBanner(
      action: urgentAction,
      reportId: reportId,
      onTap: () => context.push(RoutePaths.staffReportDetailFor(reportId)),
    );
  }
}
