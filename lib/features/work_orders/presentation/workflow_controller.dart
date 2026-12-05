import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/storage_paths.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/errors/failures.dart';
import '../../../core/services/photo_picker_service.dart';
import '../../../core/utils/result.dart';
import '../../audit/data/models/audit_actor.dart';
import '../../audit/presentation/current_actor_provider.dart';
import '../../damage_reports/presentation/report_review_controller.dart';
import '../../inventory/data/models/material_balance.dart';
import 'personnel/personnel_providers.dart';

/// A work order's material account (2026-12-05): pre-assigned, issued,
/// used and returned, per material. Read again whenever what is
/// pre-assigned or recorded changes, and after each issue or return.
final materialReconciliationProvider = FutureProvider.autoDispose
    .family<Result<List<MaterialBalance>>, String>((ref, workOrderId) {
      ref
        ..watch(allocatedMaterialsProvider(workOrderId))
        ..watch(recordedMaterialsProvider(workOrderId));
      return ref
          .watch(materialAllocationRepositoryProvider)
          .reconciliation(workOrderId);
    });

/// The steps GSU's paper forms add to the workflow (2026-12-05), for all
/// three apps: the technician's diagnosis, putting work on hold and
/// resuming it, issuing material and returning what is unused, the
/// requestor's "is it fixed?", and GSU reopening work for rework. The
/// database checks who may do each; this names the signed-in person and
/// reads again what each change touches.
class WorkflowController {
  const WorkflowController(this._ref);

  final Ref _ref;

  Future<Result<void>> recordDiagnosis(String workOrderId, String diagnosis) =>
      _act(
        (actor) => _ref
            .read(workOrderRepositoryProvider)
            .recordDiagnosis(
              workOrderId: workOrderId,
              diagnosis: diagnosis,
              actor: actor,
            ),
      );

  Future<Result<void>> hold(String workOrderId, String reason) => _act(
    (actor) => _ref
        .read(workOrderRepositoryProvider)
        .hold(workOrderId: workOrderId, reason: reason, actor: actor),
  );

  Future<Result<void>> resume(String workOrderId) => _act(
    (actor) => _ref
        .read(workOrderRepositoryProvider)
        .resume(workOrderId: workOrderId, actor: actor),
  );

  Future<Result<void>> issueMaterial({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
  }) async {
    final result = await _act(
      (actor) => _ref
          .read(materialAllocationRepositoryProvider)
          .issue(
            workOrderId: workOrderId,
            inventoryItemId: inventoryItemId,
            quantity: quantity,
            actor: actor,
          ),
    );
    _ref.invalidate(materialReconciliationProvider(workOrderId));
    return result;
  }

  Future<Result<void>> returnUnused({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    String? note,
  }) async {
    final result = await _act(
      (actor) => _ref
          .read(materialAllocationRepositoryProvider)
          .returnUnused(
            workOrderId: workOrderId,
            inventoryItemId: inventoryItemId,
            quantity: quantity,
            note: note,
            actor: actor,
          ),
    );
    _ref.invalidate(materialReconciliationProvider(workOrderId));
    return result;
  }

  /// The requestor's answer; a photo, when given, is uploaded first under
  /// the report.
  Future<Result<void>> confirmRepair({
    required String reportId,
    required bool fixed,
    String? reason,
    PickedPhoto? photo,
  }) => _act((actor) async {
    String? photoUrl;
    if (photo != null) {
      final uploaded = await _ref
          .read(storageServiceProvider)
          .uploadFile(
            path: StoragePaths.damageReportPhoto(
              reportId,
              'not-fixed-${DateTime.now().millisecondsSinceEpoch}'
              '${photo.mimeType == 'image/png' ? '.png' : '.jpg'}',
            ),
            bytes: photo.bytes,
            contentType: photo.mimeType,
          );
      switch (uploaded) {
        case Success(:final value):
          photoUrl = value;
        case Error(:final failure):
          return Result.failure(failure);
      }
    }
    return _ref
        .read(damageReportRepositoryProvider)
        .confirmRepair(
          reportId: reportId,
          fixed: fixed,
          reason: reason,
          photoUrl: photoUrl,
          actor: actor,
        );
  });

  Future<Result<void>> reopenForRework(String reportId, {String? note}) async {
    final result = await _act(
      (actor) => _ref
          .read(damageReportRepositoryProvider)
          .reopenForRework(reportId: reportId, note: note, actor: actor),
    );
    _ref.invalidate(reportHistoryProvider(reportId));
    return result;
  }

  Future<Result<void>> _act(
    Future<Result<void>> Function(AuditActor actor) action,
  ) async {
    final actor = await _ref.read(currentActorProvider.future);
    if (actor == null) {
      return const Result.failure(
        PermissionFailure('Your session has expired. Please sign in again.'),
      );
    }
    return action(actor);
  }
}

final workflowControllerProvider = Provider(WorkflowController.new);
