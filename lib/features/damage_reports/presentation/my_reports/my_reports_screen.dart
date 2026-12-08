import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/photo_thumbnail.dart';
import '../../../../core/widgets/search_field.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../shells/mobile/mobile_title_row.dart';
import '../../../../shells/requestor/requestor_shell.dart';
import '../../data/models/damage_report.dart';
import 'my_reports_providers.dart';
import 'widgets/report_pills.dart';

/// Feed — the signed-in requestor's reports still under way, searchable
/// and filtered by stage (Figma `169:1251`, Objective 3.A; renamed from My
/// Reports 2026-12-08). Finished reports — closed, merged, rejected,
/// archived — are on History instead ([isFinishedReport]).
///
/// Only their own: the query asks for the requestor's reports, and the
/// security rules refuse anything else. Live (3.B): a status change moves a
/// card between filters without a refresh. A card opens its detail page.
class MyReportsScreen extends ConsumerWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(myReportsProvider);
    final view = ref.watch(myReportsViewProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: 'Feed',
          onBack: () => context.go(RoutePaths.staffHome),
        ),
        Expanded(
          child: ListView(
            // The phone pages' one gutter, 16 (was 24 here alone; §39).
            padding: EdgeInsets.fromLTRB(
              16,
              22,
              16,
              requestorBottomInset(context),
            ),
            children: [
              _SearchBox(
                initial: view.search,
                onChanged: ref.read(myReportsViewProvider.notifier).setSearch,
              ),
              const SizedBox(height: 16),
              _Filters(
                selected: view.progress,
                onSelected: ref
                    .read(myReportsViewProvider.notifier)
                    .setProgress,
              ),
              const SizedBox(height: 24),
              AsyncValueView<List<DamageReport>>(
                value: reports,
                isEmpty: (list) => list.isEmpty,
                emptyIcon: Icons.assignment_rounded,
                emptyMessage:
                    'You have not filed any reports yet. Tap + to report '
                    'facility damage.',
                onRetry: () => ref.invalidate(myReportsProvider),
                loading: Skeleton.cards(height: 180),
                data: (list) {
                  final shown = list.where(view.matches).toList();
                  if (shown.isEmpty) {
                    final filtering =
                        view.progress != null || view.search.trim().isNotEmpty;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        filtering
                            ? 'No reports match your search or filter.'
                            : 'No reports under way. Your finished reports '
                                  'are in History.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.placeholderBody,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final report in shown)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _ReportCard(report: report),
                        ),
                    ],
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

/// "Search your reports..." on sand, with a gold magnifier (`169:842`).
class _SearchBox extends StatefulWidget {
  const _SearchBox({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // The shared search box (2026-12-05), as in the console; 48 tall for a
  // thumb.
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: SearchField(
      controller: _controller,
      hint: 'Search your reports...',
      onChanged: widget.onChanged,
    ),
  );
}

/// All · Pending · In Progress · Completed (`169:847`), scrolling sideways
/// as drawn.
///
/// The selected filter is filled — gold for All, as drawn, and the stage's
/// own colour otherwise. The others are outlined in neutral grey: the
/// home screen's yellow, which these stages now share, cannot carry text
/// on this background.
class _Filters extends StatelessWidget {
  const _Filters({required this.selected, required this.onSelected});

  final ReportProgress? selected;
  final ValueChanged<ReportProgress?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      children: [
        _FilterChip(
          label: 'All',
          color: AppColors.accentGold,
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        for (final progress in MyReportsView.filters) ...[
          const SizedBox(width: 8),
          _FilterChip(
            label: progress.label,
            // The stage's colour on every chip and pill (2026-12-01).
            color: StatusLook.ofProgress(
              progress == ReportProgress.closedOut
                  ? ReportProgress.completed
                  : progress,
            ).ink,
            selected: selected == progress,
            onTap: () => onSelected(progress),
          ),
        ],
      ],
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? color : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? color : AppColors.warmMuted,
          width: 1.5,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
          child: Text(
            label,
            style: AppTextStyles.myReportsFilter.copyWith(
              color: selected ? Colors.white : AppColors.warmText,
            ),
          ),
        ),
      ),
    ),
  );
}

/// One report on the Feed, after SmartMati's feed (2026-12-08): its
/// number and filing date with its status, then the title, the place and
/// the damage type, the first photo, and a note from GSU when there is
/// something to say — the new date of rescheduled work, or that a finished
/// repair waits for the requestor. The whole card opens the report; the
/// photo opens full size.
class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final DamageReport report;

  static final DateFormat _date = DateFormat('MMM d, y');

  @override
  Widget build(BuildContext context) {
    final category = shownCategoryOf(report);
    final place = reportPlaceOf(report);
    final title = report.title.trim();
    final note = _FeedNote.of(report);

    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.large,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: const Color(0x33000000),
      child: InkWell(
        onTap: () => context.push(RoutePaths.staffReportDetailFor(report.id)),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppColors.accentGold, width: 4),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${DisplayId.report(report.id)} · '
                        '${_date.format(report.submittedAt.toLocal())}',
                        style: AppTextStyles.myReportsSubmitted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusChip.requestor(
                      report.status,
                      rescheduled: report.isRescheduled,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (title.isNotEmpty && title != place) ...[
                  Text(
                    title,
                    style: AppTextStyles.myReportsLocation.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.place_outlined,
                          size: 16,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        place,
                        style: AppTextStyles.myReportsSubmitted,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (category != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: MyReportsCategoryPill(category: category),
                  ),
                ],
                if (report.photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) => PhotoThumbnail(
                      url: report.photoUrls.first,
                      width: constraints.maxWidth,
                      height: 160,
                      semanticLabel: report.photoUrls.length > 1
                          ? 'Photo 1 of ${report.photoUrls.length}'
                          : 'Photo',
                    ),
                  ),
                ],
                if (note != null) ...[const SizedBox(height: 12), note],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A note from GSU on a Feed card: what the requestor should know, or do,
/// without opening the report.
class _FeedNote extends StatelessWidget {
  const _FeedNote({required this.heading, required this.body});

  final String heading;
  final String body;

  static final DateFormat _day = DateFormat('EEE, MMM d');

  /// The note [report] calls for, or null when there is nothing to say.
  static _FeedNote? of(DamageReport report) {
    if (report.isRescheduled) {
      return _FeedNote(
        heading:
            'GSU moved the work to '
            '${_day.format(report.rescheduledTo!.toLocal())}',
        body: report.rescheduleReason ?? 'GSU did not give a reason.',
      );
    }
    if (report.awaitsConfirmation) {
      return const _FeedNote(
        heading: 'The work is done',
        body: 'Open the report and tell GSU whether it is fixed.',
      );
    }
    if (report.status == ReportStatus.completed &&
        report.requestorConfirmation == RepairConfirmation.fixed) {
      return const _FeedNote(
        heading: 'Rate the repair',
        body: 'Your rating closes the report and moves it to History.',
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.infoFill,
      borderRadius: AppRadius.medium,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.info,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                style: AppTextStyles.myReportsSubmitted.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.warmHeading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: AppTextStyles.myReportsSubmitted.copyWith(
                  color: AppColors.warmHeading,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
