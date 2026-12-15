import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/confirm_delete_dialog.dart';
import '../../data/models/damage_report.dart';
import '../report_review_controller.dart';

/// Reports are archived, never deleted (Chris, 2026-11-08): the console's
/// "delete" for a report takes it out of the lists and keeps everything.

/// The statuses a report can be archived in: it is finished.
const Set<ReportStatus> archivableReportStatuses = {
  ReportStatus.closed,
  ReportStatus.merged,
  ReportStatus.rejected,
  ReportStatus.archived,
};

extension ReportArchiving on DamageReport {
  bool get canBeArchived =>
      !isArchived && archivableReportStatuses.contains(status);
}

/// What has to happen before [report] can be archived: null when it can be
/// archived, or is archived and can be restored.
String? reportArchiveBlocker(DamageReport report) {
  if (report.isArchived || report.canBeArchived) return null;
  return switch (report.status) {
    ReportStatus.submitted =>
      'Start its review on its page. Once it is Under Review it can be '
          'rejected, or merged into another report, and then archived.',
    ReportStatus.underReview =>
      'Reject it, or merge it into another report, on its page. Then it '
          'can be archived.',
    ReportStatus.completed =>
      'It closes once the requestor rates the repair. Then it can be '
          'archived.',
    _ =>
      'Its work is still open. Once the work is completed and the '
          'requestor has rated it, the report is closed and can be archived.',
  };
}

/// Asks before archiving [report], or restoring it, and does it. True once
/// done.
///
/// One not yet finished cannot be archived (the database refuses it too):
/// Archive is still offered, so it can be pressed, and says why and what
/// to do (2026-12-09: a greyed-out Archive looked broken). [onReportPage]
/// leaves out the way to the report when it is already open.
Future<bool> confirmReportArchive(
  BuildContext context,
  DamageReport report, {
  bool onReportPage = false,
}) async {
  if (reportArchiveBlocker(report) case final blocker?) {
    await _showNotYetArchivable(
      context,
      report,
      blocker,
      onReportPage: onReportPage,
    );
    return false;
  }
  final controller = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(reportReviewControllerProvider);
  final label = DisplayId.report(report.id);
  final restoring = report.isArchived;
  return showConfirmDeleteDialog(
    context: context,
    title: restoring ? 'Restore report $label?' : 'Archive report $label?',
    message: restoring
        ? '“${report.title}” goes back into the Work Order Reports list.'
        : '“${report.title}” leaves the Work Order Reports list and goes to the '
              'archive (the Archived filter). Nothing is deleted: its status, '
              'timeline and audit trail stay, the requestor still sees it, '
              'and it can be restored.',
    doneMessage: restoring
        ? 'Restored report $label.'
        : 'Archived report $label.',
    confirmLabel: restoring ? 'Restore' : 'Archive',
    busyLabel: restoring ? 'Restoring…' : 'Archiving…',
    destructive: !restoring,
    onConfirm: () => controller.setArchived(report.id, archived: !restoring),
  );
}

Future<void> _showNotYetArchivable(
  BuildContext context,
  DamageReport report,
  String blocker, {
  required bool onReportPage,
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    key: const ValueKey('report-not-archivable'),
    title: Text('Report ${DisplayId.report(report.id)} can’t be archived yet'),
    content: SizedBox(
      width: 420,
      child: Text(
        '“${report.title}” is ${report.status.title}. Only a closed, merged '
        'or rejected report can be archived, so open work never leaves the '
        'lists.\n\n$blocker',
        style: AppTextStyles.bodyText,
      ),
    ),
    actions: [
      if (!onReportPage)
        TextButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            context.go(RoutePaths.adminReportDetailFor(report.id));
          },
          child: const Text('Open report'),
        ),
      FilledButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('OK'),
      ),
    ],
  ),
);
