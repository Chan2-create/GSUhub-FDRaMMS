import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../constants/app_typography.dart';
import '../enums/report_status.dart';
import '../enums/work_order_status.dart';
import '../theme/web_look.dart';

/// How a status looks: a pale [fill], a dark [ink] for its words and
/// icon, and an [icon] of its own, so a status is never told by colour
/// alone (2026-12-01).
///
/// The one map from status to colour. Every place a status shows reads
/// it: the console's chips, the faculty app's chips and status pill, the
/// utility app's work-order status, the dashboard's breakdown. The same
/// word is the same colour everywhere: the faculty app's "In Progress"
/// is IN PROGRESS's amber, a work order's "Pending" is PENDING's slate.
@immutable
class StatusLook {
  const StatusLook({required this.fill, required this.ink, required this.icon});

  final Color fill;
  final Color ink;
  final IconData icon;

  /// A damage report's lifecycle status: each its own colour.
  static StatusLook of(ReportStatus status) => switch (status) {
    ReportStatus.submitted => StatusLook(
      fill: AppColors.statusSubmittedFill,
      ink: AppColors.statusSubmittedInk,
      icon: Icons.schedule_rounded,
    ),
    ReportStatus.underReview => StatusLook(
      fill: AppColors.statusUnderReviewFill,
      ink: AppColors.statusUnderReviewInk,
      icon: Icons.rate_review_rounded,
    ),
    ReportStatus.approved => StatusLook(
      fill: AppColors.statusApprovedFill,
      ink: AppColors.statusApprovedInk,
      icon: Icons.thumb_up_alt_rounded,
    ),
    ReportStatus.assigned => StatusLook(
      fill: AppColors.statusAssignedFill,
      ink: AppColors.statusAssignedInk,
      icon: Icons.assignment_ind_rounded,
    ),
    ReportStatus.inProgress => StatusLook(
      fill: AppColors.statusWorkingFill,
      ink: AppColors.statusWorkingInk,
      icon: Icons.construction_rounded,
    ),
    ReportStatus.onHold => StatusLook(
      fill: AppColors.statusOnHoldFill,
      ink: AppColors.statusOnHoldInk,
      icon: Icons.pause_circle_rounded,
    ),
    ReportStatus.forReview => StatusLook(
      fill: AppColors.statusForReviewFill,
      ink: AppColors.statusForReviewInk,
      icon: Icons.fact_check_rounded,
    ),
    ReportStatus.completed => StatusLook(
      fill: AppColors.statusCompletedFill,
      ink: AppColors.statusCompletedInk,
      icon: Icons.check_circle_outline_rounded,
    ),
    ReportStatus.closed => StatusLook(
      fill: AppColors.statusClosedFill,
      ink: AppColors.statusClosedInk,
      icon: Icons.task_alt_rounded,
    ),
    ReportStatus.rejected => StatusLook(
      fill: AppColors.statusRejectedFill,
      ink: AppColors.statusRejectedInk,
      icon: Icons.block_rounded,
    ),
    ReportStatus.merged => StatusLook(
      fill: AppColors.statusEndedFill,
      ink: AppColors.statusEndedInk,
      icon: Icons.call_merge_rounded,
    ),
    ReportStatus.archived => StatusLook(
      fill: AppColors.statusEndedFill,
      ink: AppColors.statusEndedInk,
      icon: Icons.archive_rounded,
    ),
  };

  /// A work order's status, in the colour of the report status of the
  /// same name; "Pending" is a work order nobody has started.
  static StatusLook ofWorkOrder(WorkOrderStatus status) => switch (status) {
    WorkOrderStatus.pending => of(ReportStatus.submitted),
    WorkOrderStatus.inProgress => of(ReportStatus.inProgress),
    WorkOrderStatus.onHold => of(ReportStatus.onHold),
    WorkOrderStatus.forReview => of(ReportStatus.forReview),
    WorkOrderStatus.completed => of(ReportStatus.completed),
  };

  /// What the faculty and staff app shows for [status]
  /// ([StatusChip.requestorLabelOf]), in the colour of that word:
  /// Scheduled in APPROVED's teal with a calendar, its "In Progress" in
  /// IN PROGRESS's amber, its "Completed" in COMPLETED's green.
  static StatusLook ofRequestor(
    ReportStatus status, {
    bool rescheduled = false,
  }) {
    if (rescheduled && status == ReportStatus.approved) {
      return StatusLook(
        fill: AppColors.statusApprovedFill,
        ink: AppColors.statusApprovedInk,
        icon: Icons.event_rounded,
      );
    }
    if (status == ReportStatus.onHold) return of(status);
    return switch (status.progress) {
      ReportProgress.pending => of(status),
      ReportProgress.inProgress => of(ReportStatus.inProgress),
      ReportProgress.completed => of(ReportStatus.completed),
      ReportProgress.closedOut => of(status),
    };
  }

  /// The faculty app's filter for a [progress] stage.
  static StatusLook ofProgress(ReportProgress progress) => switch (progress) {
    ReportProgress.pending => of(ReportStatus.submitted),
    ReportProgress.inProgress => of(ReportStatus.inProgress),
    ReportProgress.completed => of(ReportStatus.completed),
    ReportProgress.closedOut => of(ReportStatus.rejected),
  };
}

/// Coloured status pill: the console's tables, the report and work-order
/// pages, and the faculty app's lists. Its icon says the status too.
///
/// Takes a typed enum rather than a string: the Shared Backend Contract
/// (1.A, rule 4) requires status to travel as `ReportStatus`, and a widget
/// that accepted a raw string would be the obvious place for that to leak.
class StatusChip extends StatelessWidget {
  const StatusChip._({
    required this.label,
    required this.look,
    this.style,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    this.radius = 999,
    this.iconSize = 13,
  }) : subtle = false;

  /// The web console's chip (2026-12-05): a 14 radius, roomier, in the
  /// console's type; [subtle] softens the fill for a dense table.
  const StatusChip._web({
    required this.label,
    required this.look,
    this.subtle = false,
  }) : style = null,
       padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
       radius = 14,
       iconSize = 14;

  /// Chip for a damage report's lifecycle status.
  factory StatusChip.report(ReportStatus status, {bool subtle = false}) =>
      WebLook.on
      ? StatusChip._web(
          label: status.label,
          look: StatusLook.of(status),
          subtle: subtle,
        )
      : StatusChip._(label: status.label, look: StatusLook.of(status));

  /// Chip for a report in the faculty and staff app (Objective 3.A): what
  /// it calls the status ([requestorLabelOf]), in that word's colour.
  /// [large] is My Reports' size (`169:1251`); the default is the home
  /// screen's. [rescheduled] for an approved report moved to a later date
  /// ([DamageReport.isRescheduled]).
  factory StatusChip.requestor(
    ReportStatus status, {
    bool large = false,
    bool rescheduled = false,
  }) {
    return StatusChip._(
      label: requestorLabelOf(status, rescheduled: rescheduled),
      look: StatusLook.ofRequestor(status, rescheduled: rescheduled),
      style: large
          ? AppTextStyles.requestorChipLarge
          : AppTextStyles.requestorChip,
      padding: large
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      radius: large ? 16 : 11,
      iconSize: large ? 14 : 12,
    );
  }

  /// Chip for a work order's status.
  factory StatusChip.workOrder(WorkOrderStatus status) => WebLook.on
      ? StatusChip._web(
          label: status.label,
          look: StatusLook.ofWorkOrder(status),
        )
      : StatusChip._(label: status.label, look: StatusLook.ofWorkOrder(status));

  final String label;
  final StatusLook look;
  final TextStyle? style;
  final bool subtle;
  final EdgeInsets padding;
  final double radius;
  final double iconSize;

  /// The faculty and staff app's colour for [status] — the rule beside a
  /// report on the home screen. The ink of the word its chip shows.
  static Color requestorColorOf(
    ReportStatus status, {
    bool rescheduled = false,
  }) => StatusLook.ofRequestor(status, rescheduled: rescheduled).ink;

  static String _sentenceCase(String text) =>
      text[0] + text.substring(1).toLowerCase();

  /// What the faculty and staff app calls [status]: its stage, except a
  /// report under review, which says so (2026-11-26: "Pending" after Start
  /// review read as nothing having happened), one rescheduled, and one
  /// that ended without work, which says how it ended.
  static String requestorLabelOf(
    ReportStatus status, {
    bool rescheduled = false,
  }) {
    if (status == ReportStatus.underReview) return 'Under Review';
    // Paused, with a reason the page gives (2026-12-05): never "In
    // Progress" while nobody is working on it.
    if (status == ReportStatus.onHold) return 'On Hold';
    // Given its date on the report page (2026-11-26): a schedule.
    if (rescheduled && status == ReportStatus.approved) return 'Scheduled';
    final progress = status.progress;
    return progress == ReportProgress.closedOut
        ? _sentenceCase(status.label)
        : progress.label;
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: subtle ? look.fill.withValues(alpha: 0.55) : look.fill,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: Padding(
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The words already name the status; the icon is decoration
          // for screen readers.
          ExcludeSemantics(
            child: Icon(look.icon, size: iconSize, color: look.ink),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              // The scale's small capitals (2026-12-05).
              style:
                  (style ??
                          (WebLook.on
                              ? AppTextStyles.statusChip
                              : AppType.caps.copyWith(letterSpacing: 0.4)))
                      .copyWith(color: look.ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}
