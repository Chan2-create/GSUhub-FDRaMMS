import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_assessment.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_submission.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_work_details.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';
import 'package:gsuhub/features/damage_reports/data/repositories/damage_report_repository.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

import '../../../../core/data/firestore_records.dart';
import '../../../../core/data/firestore_repository.dart';
import '../../../audit/data/repositories/audit_writes.dart';
import '../../../notifications/data/repositories/notification_writes.dart';
import '../../../work_orders/data/repositories/work_order_moves.dart';
import '../../../workflow/workflow_reads.dart';
import 'status_history_writes.dart';

/// Firestore-backed [DamageReportRepository]. Persistence only: the
/// classification, scoring and duplicate rules (Objective 4) live in
/// `features/classification/domain`, and this stores what they decide.
/// Objective 1 moved this data to Supabase; the app uses [DamageReportRepositoryImpl]. This
/// Firestore version stays only as the backend of the widget-test harnesses
/// (test/support) until they are converted, and is not wired into the app.
class FirestoreDamageReportRepository extends FirestoreRepository
    implements DamageReportRepository {
  const FirestoreDamageReportRepository({
    required super.db,
    required super.guard,
  });

  static const String _path = TableNames.damageReports;

  @override
  Future<Result<DamageReport>> getById(String id) =>
      getOne(path: _path, id: id, convert: fromDoc(DamageReport.fromRecord));

  @override
  Stream<Result<DamageReport>> watchById(String id) =>
      watchOne(path: _path, id: id, convert: fromDoc(DamageReport.fromRecord));

  @override
  Stream<Result<List<StatusChange>>> watchStatusHistory(String reportId) =>
      watchMany(
        query: collection(_path)
            .doc(reportId)
            .collection(TableNames.statusHistory)
            .orderBy('changedAt')
            // Far beyond any real report's history — even one sent back
            // for rework a few times has a dozen entries. A bound all the
            // same, so one malformed report cannot run up the reads.
            .limit(statusHistoryLimit),
        convert: fromDoc(StatusChange.fromRecord),
      );

  static const int statusHistoryLimit = 50;

  /// The Supabase database answers this (`report_work_details`,
  /// 2026-12-22); the Firestore backend never had it, and says nothing.
  @override
  Stream<Result<ReportWorkDetails>> watchWorkDetails(String reportId) =>
      Stream.value(const Result.success(ReportWorkDetails.none));

  /// Backed by the (reporterId, submittedAt desc) composite index. The
  /// limit is not optional: without it the rules refuse a requestor's query
  /// outright, which until 3.A left this unusable by the very people it was
  /// written for.
  @override
  Stream<Result<List<DamageReport>>> watchByReporter(String reporterId) =>
      watchMany(
        query: collection(_path)
            .where('reporterId', isEqualTo: reporterId)
            .orderBy('submittedAt', descending: true)
            .limit(DamageReportRepository.reporterQueryLimit),
        convert: fromDoc(DamageReport.fromRecord),
      );

  @override
  Stream<Result<List<DamageReport>>> watchAll({
    ReportStatus? status,
    PriorityLevel? priority,
    String? categoryId,
    bool excludeDuplicates = true,
  }) {
    Query<Map<String, dynamic>> query = collection(_path);

    if (excludeDuplicates) {
      // Merged duplicates carry a duplicateOf pointer; the parent keeps
      // null. Filtering on null is how Firestore expresses "has not been
      // merged into anything".
      query = query.where('duplicateOf', isNull: true);
    }
    if (status != null) query = query.where('status', isEqualTo: status.id);
    if (priority != null) {
      query = query.where('officialPriority', isEqualTo: priority.id);
    }
    if (categoryId != null) {
      query = query.where('category', isEqualTo: categoryId);
    }

    return watchMany(
      query: query.orderBy('submittedAt', descending: true),
      convert: fromDoc(DamageReport.fromRecord),
    );
  }

  @override
  Future<Result<String>> create(DamageReport report) =>
      add(path: _path, data: report.toFields().forFirestore);

  @override
  String newReportId() => collection(_path).doc().id;

  @override
  Future<Result<void>> submit({
    required String reportId,
    required ReportSubmission submission,
  }) => db.runTransaction<void>((transaction) async {
    final reference = collection(_path).doc(reportId);

    // A transaction rather than a plain write because of the call guard's
    // retry: a write that times out may still have reached the server, and
    // its retry would then be an update, which the rules refuse a
    // requestor. Reading first turns that retry into a no-op. A
    // transaction also needs the server, so a report is never shown as
    // submitted while it is only queued on the phone.
    final existing = await transaction.get(reference);
    if (existing.exists) {
      if (existing.data()?['reporterId'] == submission.reporter.id) return;
      throw FirestoreRepository.precondition(
        'This report could not be filed. Please try again.',
      );
    }

    final now = DateTime.now().toUtc();
    final coordinates = submission.coordinates;

    // Built through the model so its validation and field names stay the
    // single definition, then stamped with server time.
    final report = DamageReport(
      id: reportId,
      reporterId: submission.reporter.id,
      reporterName: submission.reporter.name,
      title: submission.title.trim(),
      description: submission.description.trim(),
      requestorPriority: submission.requestorPriority,
      requestorCategory: submission.requestorCategory,
      // The keyword classifier's match, made on the filing phone (4.A).
      // Marked automatic: GSU has not confirmed it yet (4.C).
      category: submission.classifiedCategory,
      classifiedAutomatically: submission.classifiedCategory != null,
      status: ReportStatus.submitted,
      facilityId: submission.facilityId,
      facilityName: submission.facilityName,
      locationDescription: submission.locationDescription,
      assetId: submission.assetId,
      coordinates: coordinates == null
          ? null
          : GeoCoordinates(
              latitude: coordinates.latitude,
              longitude: coordinates.longitude,
            ),
      photoUrls: submission.photoUrls,
      dateNeeded: submission.dateNeeded,
      submittedAt: now,
      updatedAt: now,
    );

    transaction.set(reference, {
      ...report.toFields().forFirestore,
      'submittedAt': FirestoreRepository.serverNow,
      'updatedAt': FirestoreRepository.serverNow,
    });

    // The first timeline entry and the requestor's "Report received".
    stageReportMove(
      transaction,
      db.raw,
      reportId: reportId,
      reporterId: submission.reporter.id,
      reportTitle: report.title,
      to: ReportStatus.submitted,
      changedBy: submission.reporter.id,
    );

    stageAuditEntry(
      transaction,
      db.raw,
      actor: submission.reporter,
      action: AuditAction.created,
      entityType: TableNames.damageReports,
      entityId: reportId,
      description: 'Submitted "${report.title}"',
      changes: {
        'facilityId': submission.facilityId,
        'photos': submission.photoUrls.length,
        'geoTagged': coordinates != null,
      },
    );
  });

  @override
  Future<Result<void>> update(DamageReport report) => updateDoc(
    path: _path,
    id: report.id,
    data: {
      ...report.toFields().forFirestore,
      'updatedAt': FirestoreRepository.serverNow,
    },
  );

  @override
  Future<Result<void>> recordAssessment({
    required String reportId,
    required ReportAssessment assessment,
    required AuditActor actor,
    DateTime? basedOnUpdate,
  }) => db.runTransaction<void>((transaction) async {
    final reference = collection(_path).doc(reportId);
    final snapshot = await transaction.get(reference);
    if (!snapshot.exists) {
      throw FirestoreRepository.notFound('No damage report $reportId');
    }

    // The stored report, not the caller's copy: a second administrator may
    // have merged it, or raised its work order, since the page loaded.
    final report = fromDoc(DamageReport.fromRecord)(snapshot);
    if (report.isDuplicate) {
      throw FirestoreRepository.precondition(
        'This report was merged into another. Assess that report instead.',
      );
    }
    if (!report.canBeAssessed) {
      throw FirestoreRepository.precondition(
        'This report is ${report.status.label}. Its damage type and priority '
        'are set before a work order is raised, and cannot change now.',
      );
    }

    // Already as asked: the same save sent twice is one decision. Checked
    // before the version, which the first one moved.
    if (assessment.reason == null &&
        report.category == assessment.category &&
        report.classifiedAutomatically == assessment.classifiedAutomatically &&
        report.severityRating == assessment.severityRating &&
        report.safetyRiskRating == assessment.safetyRiskRating &&
        report.frequencyRating == assessment.frequencyRating &&
        report.locationImportanceRating ==
            assessment.locationImportanceRating &&
        report.priorityScore == assessment.priorityScore &&
        report.recommendedPriority == assessment.recommendedPriority &&
        report.officialPriority == assessment.officialPriority) {
      return;
    }

    // Someone changed the report after the administrator's page read it:
    // refused, not saved over the change (2026-11-16). The database's
    // version names who, from the audit trail.
    if (basedOnUpdate != null &&
        report.updatedAt.isAfter(
          basedOnUpdate.add(const Duration(milliseconds: 1)),
        )) {
      throw FirestoreRepository.precondition(
        'This report was changed after you opened it here. The latest '
        'details are shown now: check them, then save again.',
      );
    }

    // What the requestor chose when filing is not among these: the review
    // is recorded beside it.
    transaction.update(reference, {
      'category': assessment.category.id,
      'classifiedAutomatically': assessment.classifiedAutomatically,
      'severityRating': assessment.severityRating,
      'safetyRiskRating': assessment.safetyRiskRating,
      'frequencyRating': assessment.frequencyRating,
      'locationImportanceRating': assessment.locationImportanceRating,
      'priorityScore': assessment.priorityScore,
      'recommendedPriority': assessment.recommendedPriority.id,
      'officialPriority': assessment.officialPriority.id,
      'reviewedBy': actor.id,
      'reviewedAt': FirestoreRepository.serverNow,
      'updatedAt': FirestoreRepository.serverNow,
    });

    stageAuditEntry(
      transaction,
      db.raw,
      actor: actor,
      action: AuditAction.updated,
      entityType: TableNames.damageReports,
      entityId: reportId,
      description: describeAssessment(assessment),
      changes: {
        'requestor': {
          'category': report.requestorCategory?.id,
          'priority': report.requestorPriority.id,
        },
        'category': {'from': report.category?.id, 'to': assessment.category.id},
        'classifiedAutomatically': assessment.classifiedAutomatically,
        'ratings': {
          'severity': assessment.severityRating,
          'safetyRisk': assessment.safetyRiskRating,
          'frequency': assessment.frequencyRating,
          'locationImportance': assessment.locationImportanceRating,
        },
        'priorityScore': assessment.priorityScore,
        'recommendedPriority': assessment.recommendedPriority.id,
        'officialPriority': {
          'from': report.officialPriority?.id,
          'to': assessment.officialPriority.id,
        },
        'firstReview': report.officialPriority == null,
        'reason': ?assessment.reason,
      },
    );
  });

  /// The audit trail's line for [assessment]: what was decided, and
  /// whether the official priority follows the recommendation or departs
  /// from it — the part an auditor most needs to see.
  static String describeAssessment(ReportAssessment assessment) {
    final official = assessment.officialPriority;
    final recommended = assessment.recommendedPriority;
    final score = assessment.priorityScore.toStringAsFixed(2);
    final priority = official == recommended
        ? 'official priority ${official.label} as recommended (score $score)'
        : 'official priority ${official.label}, '
              '${official.index > recommended.index ? 'raised' : 'lowered'} '
              'from the recommended ${recommended.label} (score $score)';
    final reason = assessment.reason;
    return 'Classified as ${assessment.category.label}; $priority'
        '${reason == null ? '' : '. Reason: $reason'}';
  }

  @override
  Future<Result<int>> countSimilarReports({
    required String facilityId,
    required DamageCategory category,
    required DateTime since,
  }) => guard.call(() async {
    // A count, not a read of the reports: the hint needs a number, and
    // an aggregate costs one read per thousand matches. Served by the
    // (facilityId, category, submittedAt) index.
    final snapshot = await collection(_path)
        .where('facilityId', isEqualTo: facilityId)
        .where('category', isEqualTo: category.id)
        .where(
          'submittedAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(since.toUtc()),
        )
        .count()
        .get();
    return snapshot.count ?? 0;
  });

  @override
  Future<Result<void>> transitionStatus({
    required String reportId,
    required ReportStatus to,
    required AuditActor actor,
    String? reason,
  }) async {
    if (!reviewTargets.contains(to)) {
      return Result.failure(
        ValidationFailure(
          'A report moves to ${to.label} with its work order, not on its '
          'own.',
        ),
      );
    }

    final trimmedReason = reason?.trim() ?? '';
    if (to == ReportStatus.rejected && trimmedReason.isEmpty) {
      return const Result.failure(
        ValidationFailure('Give a reason for rejecting this report.'),
      );
    }

    return db.runTransaction<void>((transaction) async {
      final reference = collection(_path).doc(reportId);
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'not-found',
          message: 'No damage report $reportId',
        );
      }

      // The stored status, not the caller's copy: a second administrator
      // may have acted on this report since the screen last refreshed.
      final stored = fromDoc(DamageReport.fromRecord)(snapshot);
      final current = stored.status;
      if (current == to) return;

      if (!current.canTransitionTo(to)) {
        throw FirebaseException(
          plugin: 'gsuhub',
          code: 'failed-precondition',
          message: 'A report cannot move from ${current.label} to ${to.label}.',
        );
      }

      final isDecision =
          to == ReportStatus.approved || to == ReportStatus.rejected;
      // A step back (2026-12-10) clears the decision, and is refused once
      // a work order exists, as app.transition_report does.
      final isStepBack =
          (current == ReportStatus.underReview &&
              to == ReportStatus.submitted) ||
          (current == ReportStatus.approved && to == ReportStatus.underReview);
      if (isStepBack && stored.workOrderId != null) {
        throw FirebaseException(
          plugin: 'gsuhub',
          code: 'failed-precondition',
          message:
              'This report has a work order, so its review cannot be '
              'undone.',
        );
      }

      transaction.update(reference, {
        'status': to.id,
        'updatedAt': FirestoreRepository.serverNow,
        if (isDecision) 'reviewedBy': actor.id,
        if (isDecision) 'reviewedAt': FirestoreRepository.serverNow,
        if (isStepBack) 'reviewedBy': null,
        if (isStepBack) 'reviewedAt': null,
        if (to == ReportStatus.rejected) 'rejectionReason': trimmedReason,
      });

      stageReportMove(
        transaction,
        db.raw,
        reportId: reportId,
        reporterId: stored.reporterId,
        reportTitle: stored.title,
        to: to,
        from: current,
        changedBy: actor.id,
        note: to == ReportStatus.rejected ? trimmedReason : null,
      );

      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.statusChanged,
        entityType: TableNames.damageReports,
        entityId: reportId,
        description: switch ((current, to)) {
          (_, ReportStatus.rejected) => 'Rejected: $trimmedReason',
          (ReportStatus.approved, ReportStatus.underReview) =>
            'Approval undone: back to ${to.label}',
          (ReportStatus.underReview, ReportStatus.submitted) =>
            'Review undone: back to ${to.label}',
          _ => 'Status changed from ${current.label} to ${to.label}',
        },
        changes: {
          'from': current.id,
          'to': to.id,
          if (to == ReportStatus.rejected) 'reason': trimmedReason,
        },
      );
    });
  }

  /// The statuses an administrator sets directly while reviewing. Every
  /// later stage is driven by the report's work order, so letting this
  /// method set `assigned` would create an assigned report with no work
  /// order behind it.
  static const Set<ReportStatus> reviewTargets = {
    ReportStatus.submitted,
    ReportStatus.underReview,
    ReportStatus.approved,
    ReportStatus.rejected,
  };

  @override
  Future<Result<void>> mergeDuplicates({
    required String parentReportId,
    required List<String> duplicateReportIds,
    required AuditActor actor,
  }) async {
    if (duplicateReportIds.isEmpty) {
      return const Result.failure(
        ValidationFailure('Choose the reports to merge.'),
      );
    }
    if (duplicateReportIds.contains(parentReportId)) {
      return const Result.failure(
        ValidationFailure('A report cannot be merged into itself.'),
      );
    }

    return db.runTransaction<void>((transaction) async {
      // One transaction so a partial merge cannot happen: reports pointing
      // at a parent that was never checked would be invisible in both the
      // active queue and the merged set. Every read before any write.
      final parentReference = collection(_path).doc(parentReportId);
      final parentSnapshot = await transaction.get(parentReference);
      if (!parentSnapshot.exists) {
        throw FirestoreRepository.notFound('No damage report $parentReportId');
      }
      final parent = fromDoc(DamageReport.fromRecord)(parentSnapshot);
      if (parent.isDuplicate || !parent.status.isOpen) {
        throw FirestoreRepository.precondition(
          'Report ${DisplayId.report(parent.id)} is '
          '${parent.isDuplicate ? 'itself merged' : parent.status.label}, so '
          'no report can be merged into it.',
        );
      }

      final duplicates = <DamageReport>[];
      for (final id in duplicateReportIds.toSet()) {
        final snapshot = await transaction.get(collection(_path).doc(id));
        if (!snapshot.exists) {
          throw FirestoreRepository.notFound('No damage report $id');
        }
        final duplicate = fromDoc(DamageReport.fromRecord)(snapshot);
        // Read from the stored report: the move is legal only from a
        // report still awaiting review, with no work order behind it.
        if (duplicate.isDuplicate ||
            duplicate.workOrderId != null ||
            !duplicate.status.canTransitionTo(ReportStatus.merged)) {
          throw FirestoreRepository.precondition(
            'Report ${DisplayId.report(duplicate.id)} is '
            '${duplicate.isDuplicate ? 'already merged' : duplicate.status.label}. '
            'Only a report still awaiting review can be merged.',
          );
        }
        duplicates.add(duplicate);
      }

      for (final duplicate in duplicates) {
        transaction.update(collection(_path).doc(duplicate.id), {
          'duplicateOf': parentReportId,
          'status': ReportStatus.merged.id,
          'reviewedBy': actor.id,
          'reviewedAt': FirestoreRepository.serverNow,
          'updatedAt': FirestoreRepository.serverNow,
        });
        stageReportMove(
          transaction,
          db.raw,
          reportId: duplicate.id,
          reporterId: duplicate.reporterId,
          reportTitle: duplicate.title,
          to: ReportStatus.merged,
          from: duplicate.status,
          changedBy: actor.id,
          mergedInto: parentReportId,
        );
        stageAuditEntry(
          transaction,
          db.raw,
          actor: actor,
          action: AuditAction.merged,
          entityType: TableNames.damageReports,
          entityId: duplicate.id,
          description:
              'Merged into ${DisplayId.report(parentReportId)} as a duplicate',
          changes: {
            'from': duplicate.status.id,
            'to': ReportStatus.merged.id,
            'parent': parentReportId,
          },
        );
      }
      transaction.update(parentReference, {
        'updatedAt': FirestoreRepository.serverNow,
      });
    });
  }

  /// Not part of the Firestore backend: rescheduling came after it
  /// (2026-11-26) and lives in the database function.
  @override
  Future<Result<void>> reschedule({
    required String reportId,
    required String reason,
    required DateTime rescheduledTo,
    required AuditActor actor,
  }) async => const Result.failure(
    UnknownFailure('Rescheduling is a database function.'),
  );

  @override
  Future<Result<void>> setArchived({
    required String reportId,
    required bool archived,
    required AuditActor actor,
  }) => db.runTransaction<void>((transaction) async {
    final reference = collection(_path).doc(reportId);
    final snapshot = await transaction.get(reference);
    if (!snapshot.exists) {
      throw FirestoreRepository.notFound('No report $reportId');
    }
    final report = fromDoc(DamageReport.fromRecord)(snapshot);
    if (report.isArchived == archived) return;
    final label = DisplayId.report(reportId);
    if (archived &&
        !const {
          ReportStatus.closed,
          ReportStatus.merged,
          ReportStatus.rejected,
          ReportStatus.archived,
        }.contains(report.status)) {
      throw FirestoreRepository.precondition(
        '$label is ${report.status.label.toLowerCase()}. Only a closed, '
        'merged or rejected report can be archived.',
      );
    }
    transaction.update(reference, {
      'archivedAt': archived ? FirestoreRepository.serverNow : null,
    });
    stageAuditEntry(
      transaction,
      db.raw,
      actor: actor,
      action: AuditAction.updated,
      entityType: _path,
      entityId: reportId,
      description: archived
          ? 'Archived report $label'
          : 'Restored report $label from the archive',
      changes: {
        'archived': {'from': !archived, 'to': archived},
      },
    );
  });

  @override
  Future<Result<void>> keepSeparate({
    required String reportId,
    required String otherReportId,
    required AuditActor actor,
  }) async {
    if (reportId == otherReportId) {
      return const Result.failure(
        ValidationFailure('A report cannot be compared with itself.'),
      );
    }

    return db.runTransaction<void>((transaction) async {
      final reference = collection(_path).doc(reportId);
      final otherReference = collection(_path).doc(otherReportId);
      for (final (id, ref) in [
        (reportId, reference),
        (otherReportId, otherReference),
      ]) {
        if (!(await transaction.get(ref)).exists) {
          throw FirestoreRepository.notFound('No damage report $id');
        }
      }

      // On both reports, so the pair is never flagged again whichever of
      // the two an administrator opens next.
      transaction
        ..update(reference, {
          'dismissedDuplicateIds': FieldValue.arrayUnion([otherReportId]),
          'updatedAt': FirestoreRepository.serverNow,
        })
        ..update(otherReference, {
          'dismissedDuplicateIds': FieldValue.arrayUnion([reportId]),
          'updatedAt': FirestoreRepository.serverNow,
        });

      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.updated,
        entityType: TableNames.damageReports,
        entityId: reportId,
        description:
            'Kept separate from ${DisplayId.report(otherReportId)}: not a '
            'duplicate',
        changes: {'notDuplicateOf': otherReportId},
      );
    });
  }

  /// As app.confirm_repair.
  @override
  Future<Result<void>> confirmRepair({
    required String reportId,
    required bool fixed,
    required AuditActor actor,
    String? reason,
    String? photoUrl,
  }) async {
    final clean = reason?.trim();
    if (!fixed && (clean == null || clean.isEmpty)) {
      return const Result.failure(
        ValidationFailure('Say what is still wrong, so GSU can fix it.'),
      );
    }
    final admins = await activeAdmins(db.raw);
    return db.runTransaction<void>((transaction) async {
      final reference = collection(TableNames.damageReports).doc(reportId);
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw FirestoreRepository.notFound('No damage report $reportId');
      }
      final report = fromDoc(DamageReport.fromRecord)(snapshot);
      if (report.reporterId != actor.id) {
        throw FirestoreRepository.precondition(
          'Only the person who filed this report can confirm the repair.',
        );
      }
      if (report.status != ReportStatus.completed) {
        throw FirestoreRepository.precondition(
          'Only completed work can be confirmed. This report is '
          '${report.status.timelineLabel.toLowerCase()}.',
        );
      }
      final answer = fixed
          ? RepairConfirmation.fixed
          : RepairConfirmation.notFixed;
      if (report.requestorConfirmation != null) {
        if (report.requestorConfirmation == answer) return;
        throw FirestoreRepository.precondition('You have answered already.');
      }
      transaction.update(reference, {
        'requestorConfirmation': answer.id,
        'confirmationNote': fixed ? null : clean,
        'confirmationPhotoUrl': photoUrl,
        'confirmedAt': FirestoreRepository.serverNow,
        'confirmedAutomatically': false,
        'updatedAt': FirestoreRepository.serverNow,
      });
      stageTimelineEvent(
        transaction,
        db.raw,
        reportId: reportId,
        event: fixed ? TimelineEvent.confirmed : TimelineEvent.notFixed,
        changedBy: actor.id,
        note: fixed ? null : clean,
      );
      for (final admin in admins) {
        stageNotification(
          transaction,
          db.raw,
          recipientId: admin,
          type: fixed
              ? NotificationType.repairConfirmed
              : NotificationType.reworkRequested,
          title: fixed
              ? 'Confirmed fixed: ${report.title}'
              : 'Not fixed: ${report.title}',
          body: fixed
              ? '${report.reporterName} confirmed that '
                    '${DisplayId.report(reportId)} (${report.title}) is fixed.'
              : '${report.reporterName} says ${DisplayId.report(reportId)} '
                    '(${report.title}) is not fixed: $clean',
          relatedEntityType: TableNames.damageReports,
          relatedEntityId: reportId,
        );
      }
      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.updated,
        entityType: TableNames.damageReports,
        entityId: reportId,
        description: fixed
            ? 'Requestor confirmed the repair'
            : 'Requestor says the repair did not fix it: $clean',
        changes: {'confirmation': answer.id},
      );
    });
  }

  /// As app.reopen_for_rework.
  @override
  Future<Result<void>> reopenForRework({
    required String reportId,
    required AuditActor actor,
    String? note,
  }) async {
    final clean = note?.trim();
    return db.runTransaction<void>((transaction) async {
      final reference = collection(TableNames.damageReports).doc(reportId);
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw FirestoreRepository.notFound('No damage report $reportId');
      }
      final report = fromDoc(DamageReport.fromRecord)(snapshot);
      if (report.status != ReportStatus.completed ||
          report.requestorConfirmation != RepairConfirmation.notFixed) {
        throw FirestoreRepository.precondition(
          'Only completed work the requestor says is not fixed can be '
          'reopened.',
        );
      }
      final workOrderId = report.workOrderId;
      if (workOrderId == null) {
        throw FirestoreRepository.notFound('No work order for this report.');
      }
      final orderReference = collection(TableNames.workOrders).doc(workOrderId);
      final orderSnapshot = await transaction.get(orderReference);
      if (!orderSnapshot.exists) {
        throw FirestoreRepository.notFound('No work order for this report.');
      }
      final order = fromDoc(WorkOrder.fromRecord)(orderSnapshot);
      final move = await WorkOrderMove.prepare(
        transaction,
        db.raw,
        workOrder: order,
        to: WorkOrderStatus.inProgress,
      );
      for (final linked in order.reportIds) {
        transaction.update(collection(TableNames.damageReports).doc(linked), {
          'requestorConfirmation': null,
          'confirmationNote': null,
          'confirmationPhotoUrl': null,
          'confirmedAt': null,
          'confirmedAutomatically': false,
        });
      }
      final message = clean == null || clean.isEmpty
          ? 'The requestor says it is not fixed: ${report.confirmationNote}'
          : clean;
      // Not signed off any more, as the database (2026-12-05).
      transaction.update(orderReference, {
        'adminNotes': message,
        'completedAt': null,
      });
      move.stage(transaction, db.raw, actor: actor);
      for (final technician in order.assignedPersonnelIds) {
        stageNotification(
          transaction,
          db.raw,
          recipientId: technician,
          type: NotificationType.statusUpdate,
          title: 'Rework needed',
          body:
              'GSU reopened "${order.title}": the requestor says it is not '
              'fixed. ${clean == null || clean.isEmpty ? report.confirmationNote : clean}',
          relatedEntityType: TableNames.workOrders,
          relatedEntityId: workOrderId,
        );
      }
      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.statusChanged,
        entityType: TableNames.workOrders,
        entityId: workOrderId,
        description: 'Reopened for rework: the requestor says it is not fixed',
        changes: {
          'from': 'completed',
          'to': 'inProgress',
          'reportId': reportId,
        },
      );
    });
  }
}
