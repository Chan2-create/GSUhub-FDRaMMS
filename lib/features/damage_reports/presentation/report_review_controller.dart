import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/utils/result.dart';
import '../../audit/data/models/audit_actor.dart';
import '../../audit/data/models/audit_log_entry.dart';
import '../../audit/presentation/current_actor_provider.dart';
import '../data/models/report_assessment.dart';
import 'report_providers.dart';

/// The recorded history of one report, for the detail view's timeline.
///
/// Read again whenever the report itself changes, whoever changed it: a
/// decision another administrator makes shows in the history here as it
/// does in the report above it (2026-11-16).
final reportHistoryProvider =
    FutureProvider.family<Result<List<AuditLogEntry>>, String>((
      ref,
      reportId,
    ) async {
      ref.watch(
        reportByIdProvider(reportId).select(
          (report) => switch (report.value) {
            Success(:final value) => value.updatedAt,
            _ => null,
          },
        ),
      );
      // With its work order's history (2026-12-05): the diagnosis, a hold
      // and its resumption, the filing, the sign-off and any rework are
      // the work order's, and belong on the report's timeline too.
      final audit = ref.watch(auditLogRepositoryProvider);
      final workOrderId = ref.watch(
        reportByIdProvider(reportId).select(
          (report) => switch (report.value) {
            Success(:final value) => value.workOrderId,
            _ => null,
          },
        ),
      );
      final own = await audit.getForEntity(
        entityType: 'damage_reports',
        entityId: reportId,
      );
      if (workOrderId == null) return own;
      final work = await audit.getForEntity(
        entityType: 'work_orders',
        entityId: workOrderId,
      );
      return switch ((own, work)) {
        (Success(value: final a), Success(value: final b)) => Result.success(
          [...a, ...b]..sort((x, y) => y.timestamp.compareTo(x.timestamp)),
        ),
        // The report's own history still shows without its work order's.
        (Success(), Error()) => own,
        _ => own,
      };
    });

/// Applies the administrator's review decisions.
///
/// Thin on purpose: the rules — which moves are legal, that a rejection
/// needs a reason, that every move is audited — live in the repository,
/// where a second caller cannot skip them. This resolves who is acting and
/// refreshes the history afterwards.
class ReportReviewController {
  const ReportReviewController(this._ref);

  final Ref _ref;

  Future<Result<void>> startReview(String reportId) =>
      _transition(reportId, ReportStatus.underReview);

  Future<Result<void>> approve(String reportId) =>
      _transition(reportId, ReportStatus.approved);

  /// Step 2 back to step 1 (2026-12-10): Under Review back to Pending, a
  /// review started by mistake.
  Future<Result<void>> backToPending(String reportId) =>
      _transition(reportId, ReportStatus.submitted);

  /// Step 3 back to step 2 (2026-12-10): the approval undone, so the type
  /// or priority can change before anyone is assigned.
  Future<Result<void>> undoApproval(String reportId) =>
      _transition(reportId, ReportStatus.underReview);

  Future<Result<void>> reject(String reportId, String reason) =>
      _transition(reportId, ReportStatus.rejected, reason: reason);

  /// Saves the administrator's classification and priority (Objectives
  /// 4.A–4.C).
  ///
  /// [basedOnUpdate] is when the report on the page was last changed, so a
  /// review made over someone else's newer change is refused instead of
  /// replacing it.
  Future<Result<void>> recordAssessment(
    String reportId,
    ReportAssessment assessment, {
    DateTime? basedOnUpdate,
  }) => _act(
    [reportId],
    (actor) => _ref
        .read(damageReportRepositoryProvider)
        .recordAssessment(
          reportId: reportId,
          assessment: assessment,
          actor: actor,
          basedOnUpdate: basedOnUpdate,
        ),
  );

  /// Closes [duplicateId] as a duplicate of [parentId] (Objective 4.C).
  Future<Result<void>> merge({
    required String parentId,
    required String duplicateId,
  }) => _act(
    [parentId, duplicateId],
    (actor) => _ref
        .read(damageReportRepositoryProvider)
        .mergeDuplicates(
          parentReportId: parentId,
          duplicateReportIds: [duplicateId],
          actor: actor,
        ),
  );

  /// Records that the two reports are separate requests, not duplicates
  /// (Objective 4.C).
  Future<Result<void>> keepSeparate(String reportId, String otherReportId) =>
      _act(
        [reportId, otherReportId],
        (actor) => _ref
            .read(damageReportRepositoryProvider)
            .keepSeparate(
              reportId: reportId,
              otherReportId: otherReportId,
              actor: actor,
            ),
      );

  /// Moves the work on an approved report nobody can take yet to
  /// [rescheduledTo], with [reason] (2026-11-26): both reach the
  /// requestor.
  Future<Result<void>> reschedule(
    String reportId, {
    required String reason,
    required DateTime rescheduledTo,
  }) => _act(
    [reportId],
    (actor) => _ref
        .read(damageReportRepositoryProvider)
        .reschedule(
          reportId: reportId,
          reason: reason,
          rescheduledTo: rescheduledTo,
          actor: actor,
        ),
  );

  /// Takes a finished report out of the console's lists, or back
  /// (2026-11-08). Reports are archived, never deleted.
  Future<Result<void>> setArchived(String reportId, {required bool archived}) =>
      _act(
        [reportId],
        (actor) => _ref
            .read(damageReportRepositoryProvider)
            .setArchived(reportId: reportId, archived: archived, actor: actor),
      );

  Future<Result<void>> _transition(
    String reportId,
    ReportStatus to, {
    String? reason,
  }) => _act(
    [reportId],
    (actor) => _ref
        .read(damageReportRepositoryProvider)
        .transitionStatus(
          reportId: reportId,
          to: to,
          actor: actor,
          reason: reason,
        ),
  );

  /// Runs [action] as the signed-in administrator, then refreshes the
  /// history of every report it touched.
  Future<Result<void>> _act(
    List<String> reportIds,
    Future<Result<void>> Function(AuditActor actor) action,
  ) async {
    final actor = await _ref.read(currentActorProvider.future);
    if (actor == null) {
      return const Result.failure(
        PermissionFailure('Your session has expired. Please sign in again.'),
      );
    }

    final result = await action(actor);
    // Their audit trails are one-shot reads, so they need telling: after a
    // refusal too, which may be about a change someone else just made.
    for (final id in reportIds) {
      _ref.invalidate(reportHistoryProvider(id));
    }
    return result;
  }
}

final reportReviewControllerProvider = Provider(ReportReviewController.new);
