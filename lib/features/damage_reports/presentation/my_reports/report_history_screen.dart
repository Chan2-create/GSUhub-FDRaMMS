import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../shells/mobile/mobile_title_row.dart';
import '../../../../shells/requestor/requestor_shell.dart';
import '../../data/models/damage_report.dart';
import 'my_reports_providers.dart';
import 'widgets/report_pills.dart';

/// History — the requestor's finished reports (2026-12-08): rated and
/// closed, merged into another report, not accepted, or archived. The
/// Feed keeps everything still moving, including a completed report that
/// waits for its rating, so a report is on exactly one of the two.
///
/// Newest finish first, grouped by the month it finished in. A row opens
/// the report's detail page, which still shows its whole timeline.
class ReportHistoryScreen extends ConsumerWidget {
  const ReportHistoryScreen({super.key});

  static final DateFormat _month = DateFormat('MMMM y');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(myReportsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: 'History',
          onBack: () => context.go(RoutePaths.staffHome),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              22,
              16,
              requestorBottomInset(context),
            ),
            children: [
              AsyncValueView<List<DamageReport>>(
                value: reports,
                isEmpty: (list) => !list.any(isFinishedReport),
                emptyIcon: Icons.history_rounded,
                emptyMessage:
                    'No finished reports yet. A report moves here once you '
                    'rate the repair, or when GSU closes it.',
                onRetry: () => ref.invalidate(myReportsProvider),
                loading: Skeleton.cards(),
                data: (list) {
                  final finished = list.where(isFinishedReport).toList()
                    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
                  final children = <Widget>[];
                  String? month;
                  for (final report in finished) {
                    final heading = _month.format(report.updatedAt.toLocal());
                    if (heading != month) {
                      month = heading;
                      children.add(_MonthHeading(heading));
                    }
                    children.add(
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _HistoryRow(report: report),
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthHeading extends StatelessWidget {
  const _MonthHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: AppTextStyles.myReportsTitle),
    ),
  );
}

/// One finished report: its number, title and place, how it ended, and
/// when it was filed and finished.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.report});

  final DamageReport report;

  static final DateFormat _date = DateFormat('MMM d, y');

  @override
  Widget build(BuildContext context) {
    final place = reportPlaceOf(report);
    final title = report.title.trim();

    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.large,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: const Color(0x33000000),
      child: InkWell(
        onTap: () => context.push(RoutePaths.staffReportDetailFor(report.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            DisplayId.report(report.id),
                            style: AppTextStyles.myReportsSubmitted,
                          ),
                        ),
                        StatusChip.requestor(report.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title.isEmpty ? place : title,
                      style: AppTextStyles.myReportsLocation,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (title.isNotEmpty && title != place) ...[
                      const SizedBox(height: 2),
                      Text(
                        place,
                        style: AppTextStyles.myReportsSubmitted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Filed ${_date.format(report.submittedAt.toLocal())}'
                      ' · Finished ${_date.format(report.updatedAt.toLocal())}',
                      style: AppTextStyles.myReportsSubmitted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.accentGold,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
