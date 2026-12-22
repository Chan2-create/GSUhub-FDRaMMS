import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/di/service_providers.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/services/photo_picker_service.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/person_avatar.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../core/widgets/text_entry_sheet.dart';
import '../../../../shells/mobile/mobile_title_row.dart';
import '../../../../shells/requestor/requestor_shell.dart';
import '../../../classification/presentation/classification_providers.dart';
import '../../../feedback/presentation/rating_controller.dart';
import '../../../feedback/presentation/widgets/rating_summary.dart';
import '../../../work_orders/presentation/workflow_controller.dart';
import '../../data/models/damage_report.dart';
import '../../data/models/report_work_details.dart';
import '../../data/models/status_change.dart';
import '../submission/report_form_controller.dart';
import '../widgets/gold_edge_card.dart';
import 'my_reports_providers.dart';
import 'report_timeline.dart';
import 'widgets/report_pills.dart';

part 'my_report_confirmation.dart';

/// One of the requestor's reports and how it is progressing, live
/// (Figma `169:1355`, Objective 3.B): its number and stage, the three-step
/// progress, the report, who is assigned, and the updates timeline.
///
/// The design draws a work order ("Work Order Details", "WO-2023-0892",
/// "Linked Report"). A report has no work order until it is assigned, so
/// until then the page is the report's own; from assignment on it reads
/// as drawn. What the requestor submitted — description, photos, their
/// urgency and suggested type — is not in the frame and follows the
/// timeline, in the 3.A detail page's style.
class MyReportDetailScreen extends ConsumerWidget {
  const MyReportDetailScreen({required this.reportId, super.key});

  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(myReportProvider(reportId));
    final hasWorkOrder = report.value?.fold(
      (report) => report.workOrderId != null,
      (_) => false,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: hasWorkOrder ?? false
              ? 'Work Order Details'
              : 'Report Details',
          onBack: () => context.canPop()
              ? context.pop()
              : context.go(RoutePaths.staffMyReports),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              requestorBottomInset(context),
            ),
            children: [
              AsyncValueView<DamageReport>(
                value: report,
                onRetry: () => ref
                  ..invalidate(myReportProvider(reportId))
                  ..invalidate(myReportHistoryProvider(reportId))
                  ..invalidate(myReportWorkProvider(reportId)),
                data: (report) => _Tracking(report: report),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tracking extends ConsumerWidget {
  const _Tracking({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(myReportHistoryProvider(report.id));
    final stages = StageProgress.of(report.status);
    // Extra, not needed to follow the report: while it loads, or if it
    // cannot be read, the page is as it was without it.
    final work = switch (ref.watch(myReportWorkProvider(report.id)).value) {
      Success(:final value) => value,
      _ => ReportWorkDetails.none,
    };
    final planned = work.plannedFor;
    final done = work.workDone;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The report's own number, assigned or not (2026-12-19). The app
        // cannot read work orders (they follow their report), so a work
        // order's number was never learned here and showed as made up,
        // #WO- and the first letters of its id, found nowhere else.
        Text(
          DisplayId.report(report.id),
          textAlign: TextAlign.center,
          style: AppTextStyles.trackingNumber,
        ),
        const SizedBox(height: 8),
        Center(
          child: _StatusPill(
            status: report.status,
            rescheduled: report.isRescheduled,
          ),
        ),
        if (report.isRescheduled) ...[
          const SizedBox(height: 16),
          _RescheduledCard(report: report),
        ],
        if (report.status == ReportStatus.onHold) ...[
          const SizedBox(height: 16),
          _OnHoldCard(report: report),
        ],
        const SizedBox(height: 24),
        if (stages == null)
          _ClosedNotice(report: report)
        else
          _ProgressSteps(progress: stages),
        // The planned day while the work is still to be done (2026-12-22).
        if (planned != null &&
            (report.status == ReportStatus.assigned ||
                report.status == ReportStatus.inProgress)) ...[
          const SizedBox(height: 24),
          _PlannedDayCard(day: planned),
        ],
        // What the technician did, read before "Is it fixed?" is asked
        // (2026-12-22).
        if (done != null &&
            (report.status == ReportStatus.forReview ||
                report.status == ReportStatus.completed ||
                report.status == ReportStatus.closed)) ...[
          const SizedBox(height: 24),
          _WorkDoneCard(done: done),
        ],
        // What the requestor has to do ("Is it fixed?", then the rating)
        // comes first, not three screens down (2026-12-05).
        _ConfirmationSection(report: report),
        _RatingSection(report: report),
        const SizedBox(height: 24),
        _ReportCard(report: report),
        AsyncValueView<List<StatusChange>>(
          value: history,
          loading: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Skeleton.lines(lines: 4),
          ),
          onRetry: () => ref.invalidate(myReportHistoryProvider(report.id)),
          data: (changes) {
            final timeline = ReportTimeline.of(report, changes);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (timeline.assignment case final assignment?) ...[
                  const SizedBox(height: 24),
                  _StaffCard(assignment: assignment),
                ],
                const SizedBox(height: 24),
                _UpdatesTimeline(report: report, timeline: timeline),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        _SubmittedCard(report: report),
        const SizedBox(height: 24),
        _ReviewCard(report: report),
      ],
    );
  }
}

/// "In Progress" in navy, under the number (`169:995`).
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, this.rescheduled = false});

  final ReportStatus status;

  /// Approved and moved to a later date (2026-11-26).
  final bool rescheduled;

  @override
  Widget build(BuildContext context) {
    final label = StatusChip.requestorLabelOf(status, rescheduled: rescheduled);
    // The colour and icon of the word, as on its chip (2026-12-01). On the
    // ink: white in the light theme, and the status's own fill in the dark
    // one, where the ink is light (2026-12-05). Both at 4.5:1 or more.
    final look = StatusLook.ofRequestor(status, rescheduled: rescheduled);
    final icon = look.icon;
    final onInk = AppColors.brightness == Brightness.dark
        ? look.fill
        : Colors.white;

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: look.ink,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.resting,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: onInk),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.trackingStatus.copyWith(color: onInk),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// The new date and why, for a report GSU has rescheduled because nobody,
/// or no equipment, is free to do the work yet (2026-11-26).
class _RescheduledCard extends StatelessWidget {
  const _RescheduledCard({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) => _NoteCard(
    label:
        'Scheduled for '
        '${DateFormat('EEE, MMM d, y').format(report.rescheduledTo!.toLocal())}',
    body: report.rescheduleReason ?? 'GSU did not give a reason.',
    quoted: report.rescheduleReason != null,
  );
}

/// Received, Reviewed, Assigned, Being fixed, Done (2026-12-22): where the
/// report is, gold up to there. A stage still under way — GSU reviewing,
/// a technician being chosen, the work being done — is ringed rather than
/// filled. In place of the design's three steps (`169:1000`), which read
/// "Active" from approval to sign-off.
class _ProgressSteps extends StatelessWidget {
  const _ProgressSteps({required this.progress});

  final StageProgress progress;

  static IconData _iconOf(ReportStage stage) => switch (stage) {
    ReportStage.received => Icons.inbox_rounded,
    ReportStage.reviewed => Icons.fact_check_rounded,
    ReportStage.assigned => Icons.engineering_rounded,
    ReportStage.beingFixed => Icons.handyman_rounded,
    ReportStage.done => Icons.done_all_rounded,
  };

  @override
  Widget build(BuildContext context) {
    const stages = ReportStage.values;
    final current = progress.stage.index;

    // Its own node, read as one line, apart from the pill above.
    return Semantics(
      container: true,
      label:
          'Stage ${current + 1} of ${stages.length}: ${progress.stage.label}'
          '${progress.underway ? ', under way' : ''}',
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final stage in stages)
              Expanded(
                child: _Step(
                  label: stage.label,
                  icon: _iconOf(stage),
                  look: switch (stage.index) {
                    final i when i < current => _StepLook.done,
                    final i when i > current => _StepLook.upcoming,
                    _ when progress.underway => _StepLook.underway,
                    _ => _StepLook.done,
                  },
                  isCurrent: stage.index == current,
                  // The rail into a stage is gold once the report has
                  // reached it, the rail out once it is past it.
                  railIn: stage.index == 0
                      ? null
                      : stage.index <= current
                      ? AppColors.accentGold
                      : AppColors.trackingRail,
                  railOut: stage.index == stages.length - 1
                      ? null
                      : stage.index < current
                      ? AppColors.accentGold
                      : AppColors.trackingRail,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _StepLook { done, underway, upcoming }

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.icon,
    required this.look,
    required this.isCurrent,
    this.railIn,
    this.railOut,
  });

  final String label;
  final IconData icon;
  final _StepLook look;
  final bool isCurrent;

  /// The rails either side of the dot; none before the first or after the
  /// last.
  final Color? railIn;
  final Color? railOut;

  @override
  Widget build(BuildContext context) {
    Widget rail(Color? color) => Expanded(
      child: color == null
          ? const SizedBox.shrink()
          : Container(height: 4, color: color),
    );
    final (fill, border, iconColor) = switch (look) {
      _StepLook.done => (AppColors.accentGold, null, Colors.white),
      _StepLook.underway => (
        AppColors.surface,
        Border.all(color: AppColors.accentGold, width: 2),
        AppColors.accentGold,
      ),
      _StepLook.upcoming => (
        AppColors.trackingUpcomingFill,
        Border.all(color: AppColors.trackingRail),
        AppColors.trackingUpcomingIcon,
      ),
    };

    return Column(
      children: [
        SizedBox(
          height: 32,
          child: Row(
            children: [
              rail(railIn),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: border,
                  boxShadow: look == _StepLook.upcoming
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                ),
                child: Icon(
                  look == _StepLook.done ? Icons.check_rounded : icon,
                  size: 16,
                  color: iconColor,
                ),
              ),
              rail(railOut),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: isCurrent
              ? AppTextStyles.trackingStep.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.trackingAccentText,
                )
              : AppTextStyles.trackingStep,
        ),
      ],
    );
  }
}

/// The day GSU set for the work, while it is still to be done
/// (2026-12-22): the work order's scheduled day, which the requestor
/// cannot read for themselves.
class _PlannedDayCard extends StatelessWidget {
  const _PlannedDayCard({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final local = day.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final shown = DateFormat(
      local.year == now.year ? 'EEE, MMM d' : 'EEE, MMM d, y',
    ).format(local);
    final ahead = !DateTime(local.year, local.month, local.day).isBefore(today);

    return _NoteCard(
      label: 'Planned work day',
      body: ahead
          ? 'GSU plans to do the work on $shown.'
          : 'GSU planned the work for $shown.',
      quoted: false,
    );
  }
}

/// What the technician did (2026-12-22): their work description and the
/// photos they sent with it, from the report they filed when they finished.
/// Shown once the work is sent in, so the requestor can see it before
/// they are asked whether it is fixed.
class _WorkDoneCard extends StatelessWidget {
  const _WorkDoneCard({required this.done});

  final WorkDone done;

  static final DateFormat _when = DateFormat('MMM d, y · h:mm a');

  @override
  Widget build(BuildContext context) => GoldEdgeCard(
    children: [
      Text('What was done', style: AppTextStyles.trackingSectionTitle),
      const SizedBox(height: 4),
      Text(
        '${done.technicianName ?? 'Utility personnel'} · '
        '${_when.format(done.submittedAt.toLocal())}',
        style: AppTextStyles.trackingMeta,
      ),
      const SizedBox(height: 12),
      _Field(label: 'WORK DESCRIPTION', value: done.description),
      if (done.photoUrls.isNotEmpty) ...[
        Text('AFTER THE WORK', style: AppTextStyles.signUpLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final url in done.photoUrls)
              _PhotoThumb(url: url, label: 'Photo of the finished work'),
          ],
        ),
      ],
    ],
  );
}

/// A photo on the page, small and square: what the requestor sent, and
/// what the technician sent back.
class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.url, required this.label});

  final String url;
  final String label;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: AppRadius.large,
    child: Image.network(
      url,
      width: 88,
      height: 88,
      fit: BoxFit.cover,
      semanticLabel: label,
      errorBuilder: (_, _, _) => SizedBox.square(
        dimension: 88,
        child: ColoredBox(
          color: AppColors.reportThumbPlaceholder,
          child: const Icon(Icons.broken_image_rounded, color: Colors.white),
        ),
      ),
    ),
  );
}

/// In place of the steps, for a report that ended without the work being
/// done. Not drawn in the design; it borrows the timeline's note card.
class _ClosedNotice extends StatelessWidget {
  const _ClosedNotice({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final reason = report.rejectionReason;
    final parent = report.duplicateOf;
    final (body, quoted) = switch (report.status) {
      ReportStatus.rejected when reason != null && reason.isNotEmpty => (
        reason,
        true,
      ),
      ReportStatus.rejected => ('GSU did not give a reason.', false),
      // Not "filed earlier": GSU may keep the later report, the one with
      // work already under way (2026-12-13).
      ReportStatus.merged when parent != null => (
        'GSU is tracking this damage under report '
            '${DisplayId.report(parent)}.',
        false,
      ),
      ReportStatus.merged => (
        'GSU is tracking this damage under another report.',
        false,
      ),
      _ => ('GSU closed this report without further work.', false),
    };

    return _NoteCard(
      label: report.status.timelineLabel,
      body: body,
      quoted: quoted,
    );
  }
}

/// The report in brief (`169:1025`): title, priority, where, and type.
class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final building = report.facilityName;
    final room = roomOf(report);
    final category = confirmedCategoryOf(report);

    return GoldEdgeCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.workOrderId == null
                        ? 'Your Report'
                        : 'Linked Report',
                    style: AppTextStyles.trackingCardLabel,
                  ),
                  Text(report.title, style: AppTextStyles.trackingTitle),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PriorityBadge(report: report),
          ],
        ),
        if (building != null || room != null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: building == null
                    ? const SizedBox.shrink()
                    : _Place(icon: Icons.apartment_rounded, text: building),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: room == null
                    ? const SizedBox.shrink()
                    : _Place(icon: Icons.meeting_room_rounded, text: room),
              ),
            ],
          ),
        ],
        if (category != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.warmFill,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppColors.trackingRail),
            ),
            child: Text(category.label, style: AppTextStyles.trackingCategory),
          ),
        ],
      ],
    );
  }
}

/// "HIGH PRIORITY" once an administrator has set the official priority;
/// before that, while the report is still with GSU for review, a neutral
/// "AWAITING REVIEW" — so the requestor's own urgency is never shown as
/// GSU's decision. Nothing once a review ended without a priority (turned
/// down, merged, archived): there is nothing left to await. The design
/// draws only HIGH, in red; the other levels take the admin console's
/// priority colours.
class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final level = report.officialPriority;
    if (level == null && report.status.progress != ReportProgress.pending) {
      return const SizedBox.shrink();
    }
    final (background, foreground, text) = switch (level) {
      null => (AppColors.warmFill, AppColors.warmText, 'AWAITING REVIEW'),
      PriorityLevel.high => (
        AppColors.error,
        Colors.white,
        '${level.label} PRIORITY',
      ),
      _ => (
        PriorityChip.paletteFor(level).$1,
        PriorityChip.paletteFor(level).$2,
        '${level.label} PRIORITY',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        text,
        style: AppTextStyles.trackingBadge.copyWith(color: foreground),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: AppColors.warmText),
      const SizedBox(width: 8),
      Flexible(child: Text(text, style: AppTextStyles.trackingBody)),
    ],
  );
}

/// "Assigned Maintenance Personnel" (`169:1048`). The design shows a photo;
/// accounts carry none, so the shared avatar shows initials.
class _StaffCard extends StatelessWidget {
  const _StaffCard({required this.assignment});

  final TimelineEntry assignment;

  static final DateFormat _sameYear = DateFormat('MMM d');
  static final DateFormat _otherYear = DateFormat('MMM d, y');

  @override
  Widget build(BuildContext context) {
    final name = assignment.personnelName ?? 'GSU utility personnel';
    final trade = assignment.personnelSpecialization;
    final assignedOn = assignment.at.toLocal();
    final format = assignedOn.year == DateTime.now().year
        ? _sameYear
        : _otherYear;

    return _PlainCard(
      children: [
        Text(
          'Assigned Utility Personnel',
          style: AppTextStyles.trackingCardLabel,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            PersonAvatar(
              fullName: name,
              size: 48,
              ringColor: AppColors.accentGold,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AppTextStyles.trackingPersonName),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (trade != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryFill,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Text(
                            trade.label.toUpperCase(),
                            style: AppTextStyles.trackingBadge,
                          ),
                        ),
                      Text(
                        'Assigned ${format.format(assignedOn)}',
                        style: AppTextStyles.trackingMeta,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Updates Timeline" (`169:1064`): one entry per status change, newest
/// first, on a rail.
class _UpdatesTimeline extends StatelessWidget {
  const _UpdatesTimeline({required this.report, required this.timeline});

  final DamageReport report;
  final ReportTimeline timeline;

  /// The entry whose reason a card at the top of the page already gives
  /// (2026-12-16): why the report was not accepted, why it is on hold or
  /// was scheduled, the answer to "Is it fixed?". Its step stays on the
  /// timeline, without the reason a second time.
  TimelineEntry? get _saidAbove {
    bool given(String? reason) => reason != null && reason.isNotEmpty;
    final bool Function(TimelineEntry entry) above;
    if (report.status == ReportStatus.rejected) {
      if (!given(report.rejectionReason)) return null;
      above = (entry) => entry.status == ReportStatus.rejected;
    } else if (report.status == ReportStatus.onHold) {
      above = (entry) =>
          entry.event == null && entry.status == ReportStatus.onHold;
    } else if (report.isRescheduled) {
      if (!given(report.rescheduleReason)) return null;
      above = (entry) => entry.rescheduledTo != null;
    } else if (report.confirmedAutomatically) {
      above = (entry) => entry.event == TimelineEvent.confirmed;
    } else if (report.requestorConfirmation == RepairConfirmation.notFixed) {
      if (!given(report.confirmationNote)) return null;
      above = (entry) => entry.event == TimelineEvent.notFixed;
    } else {
      return null;
    }
    // Newest first: the one the card is about.
    return timeline.entries.where(above).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final entries = timeline.entries;
    final saidAbove = _saidAbove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.history_rounded,
              size: 20,
              color: AppColors.accentGold,
            ),
            const SizedBox(width: 8),
            Text('Updates Timeline', style: AppTextStyles.trackingSectionTitle),
          ],
        ),
        const SizedBox(height: 16),
        Stack(
          children: [
            Positioned(
              left: 12,
              top: 8,
              bottom: 0,
              child: Container(width: 2, color: AppColors.trackingRail),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < entries.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == entries.length - 1 ? 0 : 24,
                    ),
                    child: _TimelineItem(
                      report: report,
                      entry: entries[i],
                      showNote: !identical(entries[i], saidAbove),
                      // The design greys the oldest dot: where it began.
                      isOldest: i == entries.length - 1,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.report,
    required this.entry,
    required this.isOldest,
    this.showNote = true,
  });

  final DamageReport report;
  final TimelineEntry entry;
  final bool isOldest;

  /// Off for the entry whose reason the page gives above.
  final bool showNote;

  /// The step's name: its status, or for a rescheduling the new date
  /// (2026-11-26).
  /// The step's name: its status; or, for an entry that did not move the
  /// report (2026-11-26), what it did: the date the report was scheduled
  /// for, before it was assigned; the date its work was rescheduled to,
  /// after; or who the work was reassigned to. The note says why.
  String get _label {
    // A step, not a move: its own name (2026-12-22, a material step may
    // carry Assigned as its status).
    if (entry.event != null) return entry.label;
    final moved = entry.rescheduledTo;
    final when = moved == null
        ? ''
        : DateFormat('MMM d, y').format(moved.toLocal());
    final person = entry.personnelName;
    return switch (entry.status) {
      ReportStatus.approved when moved != null => 'Scheduled for $when',
      _ when moved != null => 'Rescheduled to $when',
      ReportStatus.assigned when person != null && entry.note != null =>
        'Reassigned to $person',
      final status when status != ReportStatus.assigned && person != null =>
        'Reassigned to $person',
      _ => entry.label,
    };
  }

  String get _text {
    final label = _label;
    final parent = report.duplicateOf;
    return switch (entry.status) {
      ReportStatus.assigned when entry.personnelName != null =>
        '$label: ${entry.personnelName}',
      ReportStatus.merged when parent != null =>
        '$label (${DisplayId.report(parent)})',
      _ => label,
    };
  }

  @override
  Widget build(BuildContext context) {
    // A material step's note is for older apps; its label says it all.
    final note = showNote && !entry.isMaterialStep ? entry.note : null;
    final by = entry.actorFor(report.reporterId);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                RelativeTime.dayAndTime(entry.at),
                style: AppTextStyles.trackingWhen,
              ),
              const SizedBox(height: 4),
              if (note != null && note.isNotEmpty)
                _NoteCard(label: _label, body: note, by: by)
              else
                _PlainCard(
                  children: [
                    Text(_text, style: AppTextStyles.trackingBody),
                    if (by != null) ...[
                      const SizedBox(height: 6),
                      _ByLine(by: by),
                    ],
                  ],
                ),
            ],
          ),
        ),
        Positioned(
          left: 5,
          top: 0,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOldest ? AppColors.trackingRail : AppColors.accentGold,
              border: Border.all(color: AppColors.surface, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x1F000000), blurRadius: 2),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// What GSU has made official, under what the requestor reported
/// (2026-11-16): the damage type and the priority an administrator
/// confirmed, or that the report is still awaiting that review. The
/// requestor's own choices stay in the card above, as given; the two are
/// never shown as one. Not in the design frame: it takes the form of the
/// card above.
///
/// The same rule as the console's report page
/// ([DamageReport.officialCategory], [DamageReport.officialPriority]), so
/// the phone and the console say the same thing about the same report.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final category = confirmedCategoryOf(report);
    final priority = report.officialPriority;
    final pending = report.awaitsAssessment ? 'Awaiting GSU review' : 'Not set';

    return GoldEdgeCard(
      children: [
        Text("GSU's review", style: AppTextStyles.trackingSectionTitle),
        const SizedBox(height: 12),
        _Field(
          label: 'OFFICIAL DAMAGE TYPE',
          value: category?.label ?? pending,
        ),
        _Field(label: 'OFFICIAL PRIORITY', value: priority?.title ?? pending),
        Text(
          'Set by a GSU administrator. What you reported above stays as you '
          'gave it.',
          style: AppTextStyles.signUpLabel,
        ),
      ],
    );
  }
}

/// What the requestor filed, beyond the title and place above: not in the
/// design frame, kept from the 3.A detail page.
class _SubmittedCard extends StatelessWidget {
  const _SubmittedCard({required this.report});

  final DamageReport report;

  static final DateFormat _when = DateFormat('MMM d, y · h:mm a');

  @override
  Widget build(BuildContext context) {
    final coordinates = report.coordinates;
    final suggested = report.requestorCategory;

    return GoldEdgeCard(
      children: [
        Text('What you reported', style: AppTextStyles.trackingSectionTitle),
        const SizedBox(height: 12),
        _Field(
          label: 'SUBMITTED',
          value: _when.format(report.submittedAt.toLocal()),
        ),
        // The Work Order Form's word for it (2026-12-13).
        _Field(label: 'PROBLEM', value: report.description),
        _Field(
          label: 'URGENCY YOU GAVE',
          value: _sentence(report.requestorPriority.label),
        ),
        if (report.dateNeeded case final needed?)
          _Field(
            label: 'DATE NEEDED',
            value: DateFormat('EEE, MMM d, y').format(needed),
          ),
        if (suggested != null)
          _Field(label: 'DAMAGE TYPE YOU SUGGESTED', value: suggested.label),
        if (coordinates != null)
          _Field(
            label: 'GPS LOCATION',
            value:
                'Lat: ${coordinates.latitude.toStringAsFixed(4)}, '
                'Long: ${coordinates.longitude.toStringAsFixed(4)}',
          ),
        if (report.photoUrls.isNotEmpty) ...[
          Text('PHOTO EVIDENCE', style: AppTextStyles.signUpLabel),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final url in report.photoUrls)
                _PhotoThumb(url: url, label: 'Photo of the damage'),
            ],
          ),
        ],
      ],
    );
  }

  static String _sentence(String text) =>
      text[0] + text.substring(1).toLowerCase();
}

/// The rating, once given; until then, on a completed report, the button
/// that opens the Ratings screen (Objective 3.C).
class _RatingSection extends ConsumerWidget {
  const _RatingSection({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = switch (ref.watch(reportFeedbackProvider(report.id)).value) {
      Success(:final value) => value,
      _ => null,
    };
    if (rating != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: GoldEdgeCard(
          children: [
            Text('Your rating', style: AppTextStyles.trackingSectionTitle),
            const SizedBox(height: 12),
            RatingSummary(rating: rating),
          ],
        ),
      );
    }
    // Rating follows "fixed" (2026-12-05): the database refuses it before.
    if (report.status != ReportStatus.completed ||
        report.requestorConfirmation != RepairConfirmation.fixed) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _RateButton(reportId: report.id),
    );
  }
}

/// "Rate this Service" (`169:1094`), on a completed report: opens the
/// Ratings screen (Figma `169:1797`).
class _RateButton extends StatelessWidget {
  const _RateButton({required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: AppRadius.large,
      boxShadow: [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 8,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: FilledButton.icon(
      onPressed: () => context.push(RoutePaths.staffRateReportFor(reportId)),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accentGold,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
      ),
      icon: const Icon(Icons.star_border_rounded, size: 22),
      label: Text('Rate this Service', style: AppTextStyles.trackingAction),
    ),
  );
}

/// A note from GSU on the timeline (`169:1081`, "ADMIN FOLLOW-UP"): pale
/// gold behind, a gold edge, the label above, the note quoted.
class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.label,
    required this.body,
    this.quoted = true,
    this.by,
  });

  final String label;
  final String body;

  /// Whether [body] is the administrator's own words, shown in quotes.
  final bool quoted;

  /// Who wrote it, on the timeline ([TimelineEntry.actorFor]).
  final String? by;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: AppRadius.large,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.trackingNoteFill,
        border: const Border(
          left: BorderSide(color: AppColors.accentGold, width: 4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: AppTextStyles.trackingNoteLabel),
            const SizedBox(height: 4),
            Text(
              quoted ? '"$body"' : body,
              style: quoted
                  ? AppTextStyles.trackingNote
                  : AppTextStyles.trackingBody,
            ),
            if (by case final by?) ...[
              const SizedBox(height: 6),
              _ByLine(by: by),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Who made a step on the timeline (2026-12-22): "By you", "By GSU", the
/// technician by name, "By GSUhub".
class _ByLine extends StatelessWidget {
  const _ByLine({required this.by});

  final String by;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.person_outline_rounded, size: 14, color: AppColors.warmText),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          by == 'You' ? 'By you' : 'By $by',
          style: AppTextStyles.trackingMeta,
        ),
      ),
    ],
  );
}

/// White, rounded, softly lifted — the staff card and timeline entries.
class _PlainCard extends StatelessWidget {
  const _PlainCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadius.large,
      boxShadow: AppShadows.resting,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.signUpLabel),
        const SizedBox(height: 2),
        Text(value, style: AppTextStyles.myReportsSearch),
      ],
    ),
  );
}
