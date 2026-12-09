import '../../../../core/enums/notification_type.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/utils/display_id.dart';

/// What a requestor is told when their report moves (Objective 3.B): the
/// notification's type, title and body.
///
/// Manuscript §1.5 names the events — "report acknowledgment, work-order
/// and task assignment, status updates, and maintenance completion" — and
/// 3.B settled which moves they are: received, approved, assigned, work
/// started, completed, rejected and merged; and, since 2026-12-10, an
/// approval undone. Review, sign-off, closing and
/// archiving appear on the timeline only. The wording is DERIVED; the
/// sources give none.
///
/// Free of Flutter imports on purpose: tool/seed.dart runs on
/// plain Dart and seeds its notifications with this same wording.
class ReportNotice {
  const ReportNotice({
    required this.type,
    required this.title,
    required this.body,
  });

  final NotificationType type;
  final String title;
  final String body;

  /// The longest stretch of an administrator's reason a notice quotes.
  /// The full reason is on the report itself.
  static const int reasonLimit = 280;

  /// The notice for a report titled [reportTitle] moving to [to], or null
  /// when the requestor is not notified of that move.
  ///
  /// [from] tells work resumed after a send-back from work started;
  /// [personnelName] names who was assigned; [reason] is a rejection's;
  /// [mergedInto] is the report a duplicate was folded into.
  static ReportNotice? forMove({
    required ReportStatus to,
    required String reportTitle,
    ReportStatus? from,
    String? personnelName,
    String? reason,
    String? mergedInto,
  }) {
    final report = '"$reportTitle"';
    return switch (to) {
      // Stepped back to, not filed: they were told it was received
      // (2026-12-10).
      ReportStatus.submitted when from != null => null,
      ReportStatus.submitted => ReportNotice(
        type: NotificationType.reportAcknowledged,
        title: 'Report received',
        body:
            'The General Services Unit received your report $report. You '
            'will be notified as it moves along.',
      ),
      ReportStatus.approved => ReportNotice(
        type: NotificationType.statusUpdate,
        title: 'Report approved',
        body:
            'Your report $report was approved and will be assigned to '
            'utility personnel.',
      ),
      ReportStatus.assigned => ReportNotice(
        type: NotificationType.workOrderAssigned,
        title: 'Personnel assigned',
        body: personnelName == null
            ? 'Utility personnel were assigned to your report $report.'
            : '$personnelName was assigned to your report $report.',
      ),
      ReportStatus.inProgress
          when from == ReportStatus.forReview || from == ReportStatus.onHold =>
        ReportNotice(
          type: NotificationType.statusUpdate,
          title: 'Work resumed',
          body: 'Work on your report $report has resumed.',
        ),
      // Rework (2026-12-05), when the requestor said it is not fixed.
      ReportStatus.inProgress when from == ReportStatus.completed =>
        ReportNotice(
          type: NotificationType.statusUpdate,
          title: 'Repair reopened',
          body:
              'GSU reopened the work on your report $report to fix what is '
              'still wrong.',
        ),
      ReportStatus.inProgress => ReportNotice(
        type: NotificationType.statusUpdate,
        title: 'Work started',
        body: 'Work has started on your report $report.',
      ),
      ReportStatus.onHold => ReportNotice(
        type: NotificationType.statusUpdate,
        title: 'Work on hold',
        body: reason == null || reason.trim().isEmpty
            ? 'Work on your report $report is on hold.'
            : 'Work on your report $report is on hold: ${_clip(reason.trim())}',
      ),
      ReportStatus.completed => ReportNotice(
        type: NotificationType.maintenanceCompleted,
        title: 'Work completed',
        body:
            'The work on your report $report is complete. Open it to confirm '
            'it is fixed, then rate the service.',
      ),
      ReportStatus.rejected => ReportNotice(
        type: NotificationType.statusUpdate,
        title: 'Report not accepted',
        body: reason == null || reason.trim().isEmpty
            ? 'Your report $report was not accepted.'
            : 'Your report $report was not accepted: ${_clip(reason.trim())}',
      ),
      ReportStatus.merged => ReportNotice(
        type: NotificationType.statusUpdate,
        title: 'Report merged',
        body: mergedInto == null
            ? 'Your report $report was merged with an earlier report of the '
                  'same damage.'
            : 'Your report $report was merged with report '
                  '${DisplayId.report(mergedInto)}, which reported the same '
                  'damage.',
      ),
      // The approval undone (2026-12-10): they were told it was approved.
      ReportStatus.underReview when from == ReportStatus.approved =>
        ReportNotice(
          type: NotificationType.statusUpdate,
          title: 'Report being reviewed again',
          body:
              'Your report $report is being reviewed again before anyone is '
              'assigned. You will be told once it is approved.',
        ),
      ReportStatus.underReview ||
      ReportStatus.forReview ||
      ReportStatus.closed ||
      ReportStatus.archived => null,
    };
  }

  static String _clip(String text) => text.length <= reasonLimit
      ? text
      : '${text.substring(0, reasonLimit).trimRight()}…';
}
