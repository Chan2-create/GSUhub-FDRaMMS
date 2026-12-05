import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';
import 'package:gsuhub/features/notifications/data/models/report_notice.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';

import '../../../../core/data/firestore_records.dart';
import '../../../../core/data/firestore_repository.dart';
import '../../../notifications/data/repositories/notification_writes.dart';

/// Stages everything a report's move writes beside the report itself
/// (Objective 3.B): its status history entry and, for the moves the
/// requestor hears about, their notification. Every repository method
/// that moves a report calls this, so neither can be forgotten.
///
/// [reporterId] and [reportTitle] address and word the notice; [from] is
/// the status the report is leaving; [note], [personnel] and [mergedInto]
/// carry what the timeline and the notice say about the move.
void stageReportMove(
  Transaction transaction,
  FirebaseFirestore firestore, {
  required String reportId,
  required String reporterId,
  required String reportTitle,
  required ReportStatus to,
  required String changedBy,
  ReportStatus? from,
  String? note,
  AppUser? personnel,
  String? mergedInto,
}) {
  stageStatusChange(
    transaction,
    firestore,
    reportId: reportId,
    status: to,
    changedBy: changedBy,
    note: note,
    personnel: personnel,
  );

  final notice = ReportNotice.forMove(
    to: to,
    reportTitle: reportTitle,
    from: from,
    personnelName: personnel?.fullName,
    reason: note,
    mergedInto: mergedInto,
  );
  if (notice != null) {
    stageReportNotice(
      transaction,
      firestore,
      recipientId: reporterId,
      reportId: reportId,
      notice: notice,
    );
  }
}

/// Stages an entry of a report's status history inside the transaction
/// that changes its status (Objective 3.B).
///
/// Reached through [stageReportMove], beside the report's own update, so
/// the requestor's timeline gains an entry exactly when the status
/// changes — never for a move that failed, and never missing one that
/// succeeded. The entry is built through [StatusChange] so its field
/// names stay the single definition, then stamped with server time.
///
/// [personnel] is given for `assigned`, so the timeline can name who will
/// do the work.
void stageStatusChange(
  Transaction transaction,
  FirebaseFirestore firestore, {
  required String reportId,
  required ReportStatus status,
  required String changedBy,
  String? note,
  AppUser? personnel,
}) {
  final entry = StatusChange(
    id: 'pending',
    status: status,
    changedAt: DateTime.now().toUtc(),
    changedBy: changedBy,
    note: note,
    personnelName: personnel?.fullName,
    personnelSpecialization: personnel?.specialization,
  );

  transaction.set(
    firestore
        .collection(TableNames.damageReports)
        .doc(reportId)
        .collection(TableNames.statusHistory)
        .doc(),
    {
      ...entry.toFields().forFirestore,
      'changedAt': FirestoreRepository.serverNow,
    },
  );
}

/// A timeline step that is not a move (2026-12-05): the diagnosis, or the
/// requestor's answer to "is it fixed?". No notice goes with it.
void stageTimelineEvent(
  Transaction transaction,
  FirebaseFirestore firestore, {
  required String reportId,
  required TimelineEvent event,
  required String changedBy,
  String? note,
}) {
  final entry = StatusChange(
    id: 'pending',
    status: event.during,
    event: event,
    changedAt: DateTime.now().toUtc(),
    changedBy: changedBy,
    note: note,
  );
  transaction.set(
    firestore
        .collection(TableNames.damageReports)
        .doc(reportId)
        .collection(TableNames.statusHistory)
        .doc(),
    {
      ...entry.toFields().forFirestore,
      'changedAt': FirestoreRepository.serverNow,
    },
  );
}
