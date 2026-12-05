import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/audit_action.dart';
import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/quantity_format.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/inventory/data/models/allocated_material.dart';
import 'package:gsuhub/features/inventory/data/models/inventory_item.dart';
import 'package:gsuhub/features/inventory/data/models/material_balance.dart';
import 'package:gsuhub/features/inventory/data/models/material_line.dart';
import 'package:gsuhub/features/inventory/data/repositories/material_allocation_repository.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

import '../../../../core/data/firestore_records.dart';
import '../../../../core/data/firestore_repository.dart';
import '../../../audit/data/repositories/audit_writes.dart';
import '../../../notifications/data/repositories/notification_writes.dart';
import '../../../workflow/workflow_reads.dart';

/// Firestore-backed [MaterialAllocationRepository], over each work order's
/// `materials_allocated` subcollection.
/// Objective 1 moved this data to Supabase; the app uses [MaterialAllocationRepositoryImpl]. This
/// Firestore version stays only as the backend of the widget-test harnesses
/// (test/support) until they are converted, and is not wired into the app.
class FirestoreMaterialAllocationRepository extends FirestoreRepository
    implements MaterialAllocationRepository {
  const FirestoreMaterialAllocationRepository({
    required super.db,
    required super.guard,
  });

  CollectionReference<Map<String, dynamic>> _allocated(String workOrderId) =>
      allocatedMaterials(db.raw, workOrderId);

  /// `work_orders/{workOrderId}/materials_allocated`, for the request
  /// repository's approval, which writes here too.
  static CollectionReference<Map<String, dynamic>> allocatedMaterials(
    FirebaseFirestore firestore,
    String workOrderId,
  ) => firestore
      .collection(TableNames.workOrders)
      .doc(workOrderId)
      .collection(TableNames.materialsAllocated);

  /// Reads [workOrderId] in [transaction] and refuses unless it can still
  /// take materials: pending or in progress.
  static Future<WorkOrder> readOpenWorkOrder(
    Transaction transaction,
    FirebaseFirestore firestore,
    String workOrderId,
  ) async {
    final snapshot = await transaction.get(
      firestore.collection(TableNames.workOrders).doc(workOrderId),
    );
    if (!snapshot.exists) {
      throw FirestoreRepository.notFound('No work order $workOrderId');
    }
    final workOrder = fromDoc(WorkOrder.fromRecord)(snapshot);
    if (workOrder.status != WorkOrderStatus.pending &&
        workOrder.status != WorkOrderStatus.inProgress) {
      throw FirestoreRepository.precondition(
        '${DisplayId.workOrder(workOrderId)} is '
        '${workOrder.status.title}; materials can no longer be assigned to '
        'it.',
      );
    }
    return workOrder;
  }

  @override
  Stream<Result<List<AllocatedMaterial>>> watchForWorkOrder(
    String workOrderId,
  ) =>
      watchMany(
        query: _allocated(workOrderId),
        convert: fromDoc(AllocatedMaterial.fromRecord),
      ).map(
        (result) => result.map(
          (materials) => [...materials]
            ..sort(
              (a, b) => a.line.itemName.toLowerCase().compareTo(
                b.line.itemName.toLowerCase(),
              ),
            ),
        ),
      );

  @override
  Future<Result<void>> allocate({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    required AuditActor actor,
  }) async {
    if (quantity <= 0) {
      return const Result.failure(
        ValidationFailure('Enter how much to set aside.'),
      );
    }

    return db.runTransaction<void>((transaction) async {
      await readOpenWorkOrder(transaction, db.raw, workOrderId);
      final itemSnapshot = await transaction.get(
        collection(TableNames.inventoryItems).doc(inventoryItemId),
      );
      if (!itemSnapshot.exists) {
        throw FirestoreRepository.notFound(
          'This material is no longer in the inventory.',
        );
      }
      final item = fromDoc(InventoryItem.fromRecord)(itemSnapshot);
      if (quantity > item.quantityAvailable) {
        throw FirestoreRepository.precondition(
          'Only ${QuantityFormat.withUnit(item.quantityAvailable, item.unitOfMeasurement)} '
          'of ${item.name} in stock.',
        );
      }

      transaction.set(
        _allocated(workOrderId).doc(inventoryItemId),
        AllocatedMaterial(
            line: MaterialLine(
              inventoryItemId: inventoryItemId,
              itemName: item.name,
              quantity: quantity,
              unitOfMeasurement: item.unitOfMeasurement,
            ),
            allocatedBy: actor.id,
            allocatedAt: DateTime.now().toUtc(),
          ).toFields().forFirestore
          ..['allocatedAt'] = FirestoreRepository.serverNow,
      );
      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.updated,
        entityType: TableNames.workOrders,
        entityId: workOrderId,
        description:
            'Pre-assigned '
            '${QuantityFormat.withUnit(quantity, item.unitOfMeasurement)} of '
            '${item.name} to ${DisplayId.workOrder(workOrderId)}',
        changes: {'inventoryItemId': inventoryItemId, 'quantity': quantity},
      );
    });
  }

  @override
  Future<Result<void>> remove({
    required String workOrderId,
    required String inventoryItemId,
    required AuditActor actor,
  }) => db.runTransaction<void>((transaction) async {
    await readOpenWorkOrder(transaction, db.raw, workOrderId);
    final reference = _allocated(workOrderId).doc(inventoryItemId);
    final snapshot = await transaction.get(reference);
    if (!snapshot.exists) return;
    final allocated = fromDoc(AllocatedMaterial.fromRecord)(snapshot);

    transaction.delete(reference);
    stageAuditEntry(
      transaction,
      db.raw,
      actor: actor,
      action: AuditAction.updated,
      entityType: TableNames.workOrders,
      entityId: workOrderId,
      description:
          'Took ${allocated.line.itemName} off '
          '${DisplayId.workOrder(workOrderId)}’s pre-assigned materials',
      changes: {'inventoryItemId': inventoryItemId},
    );
  });

  /// As app.issue_material: pre-assigned material handed over, out of the
  /// store now.
  @override
  Future<Result<void>> issue({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    required AuditActor actor,
  }) async {
    if (quantity <= 0) {
      return const Result.failure(
        ValidationFailure('Enter how much to issue.'),
      );
    }
    final balance = await materialBalance(db.raw, workOrderId, inventoryItemId);
    return db.runTransaction<void>((transaction) async {
      final orderSnapshot = await transaction.get(
        collection(TableNames.workOrders).doc(workOrderId),
      );
      if (!orderSnapshot.exists) {
        throw FirestoreRepository.notFound('No work order $workOrderId');
      }
      final order = fromDoc(WorkOrder.fromRecord)(orderSnapshot);
      if (order.status != WorkOrderStatus.pending &&
          order.status != WorkOrderStatus.inProgress &&
          order.status != WorkOrderStatus.onHold) {
        throw FirestoreRepository.precondition(
          '${DisplayId.workOrder(workOrderId)} is ${order.status.title}; '
          'materials can no longer be issued for it.',
        );
      }
      final allocation = await transaction.get(
        _allocated(workOrderId).doc(inventoryItemId),
      );
      if (!allocation.exists) {
        throw FirestoreRepository.precondition(
          'Pre-assign the material to the work order before issuing it.',
        );
      }
      final allocated =
          (allocation.data()?['quantity'] as num?)?.toDouble() ?? 0;
      final unit = allocation.data()?['unitOfMeasurement'] as String? ?? '';
      final name = allocation.data()?['itemName'] as String? ?? '';
      if (balance.issued + quantity > allocated) {
        throw FirestoreRepository.precondition(
          'Only ${QuantityFormat.withUnit(allocated - balance.issued, unit)} '
          'of $name is pre-assigned and not yet issued.',
        );
      }
      final itemReference = collection(TableNames.inventoryItems)
          .doc(inventoryItemId);
      final item = await transaction.get(itemReference);
      final before =
          (item.data()?['quantityAvailable'] as num?)?.toDouble() ?? 0;
      if (before < quantity) {
        throw FirestoreRepository.precondition(
          'Only ${QuantityFormat.withUnit(before, unit)} of $name in stock.',
        );
      }
      transaction
        ..update(itemReference, {
          'quantityAvailable': before - quantity,
          'updatedAt': FirestoreRepository.serverNow,
        })
        ..set(collection(TableNames.inventoryTransactions).doc(), {
          'inventoryItemId': inventoryItemId,
          'itemName': name,
          'type': 'issuance',
          'quantity': quantity,
          'quantityBefore': before,
          'quantityAfter': before - quantity,
          'workOrderId': workOrderId,
          'notes': 'Issued for ${DisplayId.workOrder(workOrderId)}',
          'performedBy': actor.id,
          'performedByName': actor.name,
          'performedAt': FirestoreRepository.serverNow,
        });
      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.updated,
        entityType: TableNames.workOrders,
        entityId: workOrderId,
        description:
            'Issued ${QuantityFormat.withUnit(quantity, unit)} of $name for '
            '${DisplayId.workOrder(workOrderId)}',
        changes: {'inventoryItemId': inventoryItemId, 'issued': quantity},
      );
    });
  }

  /// As app.return_unused_material.
  @override
  Future<Result<void>> returnUnused({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    required AuditActor actor,
    String? note,
  }) async {
    if (quantity <= 0) {
      return const Result.failure(
        ValidationFailure('Enter how much you are returning.'),
      );
    }
    final clean = note?.trim();
    final balance = await materialBalance(db.raw, workOrderId, inventoryItemId);
    final admins = await activeAdmins(db.raw);
    return db.runTransaction<void>((transaction) async {
      final orderSnapshot = await transaction.get(
        collection(TableNames.workOrders).doc(workOrderId),
      );
      if (!orderSnapshot.exists) {
        throw FirestoreRepository.notFound('No work order $workOrderId');
      }
      final order = fromDoc(WorkOrder.fromRecord)(orderSnapshot);
      if (order.status == WorkOrderStatus.pending) {
        throw FirestoreRepository.precondition(
          'Start the work before returning materials from it.',
        );
      }
      final itemReference = collection(TableNames.inventoryItems)
          .doc(inventoryItemId);
      final itemSnapshot = await transaction.get(itemReference);
      if (!itemSnapshot.exists) {
        throw FirestoreRepository.notFound(
          'This material is no longer in the inventory.',
        );
      }
      final item = fromDoc(InventoryItem.fromRecord)(itemSnapshot);
      final leftOver = balance.issued - balance.used - balance.returned;
      if (quantity > leftOver) {
        throw FirestoreRepository.precondition(
          balance.issued == 0
              ? 'No ${item.name} was issued for this work order.'
              : 'Only ${QuantityFormat.withUnit(leftOver > 0 ? leftOver : 0, item.unitOfMeasurement)} '
                    'of ${item.name} is unused: '
                    '${QuantityFormat.amount(balance.issued)} issued, '
                    '${QuantityFormat.amount(balance.used)} used, '
                    '${QuantityFormat.amount(balance.returned)} returned.',
        );
      }
      final before = item.quantityAvailable;
      transaction
        ..update(itemReference, {
          'quantityAvailable': before + quantity,
          'updatedAt': FirestoreRepository.serverNow,
        })
        ..set(collection(TableNames.inventoryTransactions).doc(), {
          'inventoryItemId': inventoryItemId,
          'itemName': item.name,
          'type': 'returned',
          'quantity': quantity,
          'quantityBefore': before,
          'quantityAfter': before + quantity,
          'workOrderId': workOrderId,
          'notes': clean == null || clean.isEmpty
              ? 'Unused, returned from ${DisplayId.workOrder(workOrderId)}'
              : clean,
          'performedBy': actor.id,
          'performedByName': actor.name,
          'performedAt': FirestoreRepository.serverNow,
        });
      for (final admin in admins) {
        stageNotification(
          transaction,
          db.raw,
          recipientId: admin,
          type: NotificationType.materialsReturned,
          title: 'Returned: ${item.name}',
          body:
              '${actor.name} returned '
              '${QuantityFormat.withUnit(quantity, item.unitOfMeasurement)} of '
              '${item.name} unused from ${DisplayId.workOrder(workOrderId)}.',
          relatedEntityType: TableNames.workOrders,
          relatedEntityId: workOrderId,
        );
      }
      stageAuditEntry(
        transaction,
        db.raw,
        actor: actor,
        action: AuditAction.updated,
        entityType: TableNames.workOrders,
        entityId: workOrderId,
        description:
            'Returned ${QuantityFormat.withUnit(quantity, item.unitOfMeasurement)} '
            'of ${item.name} unused from ${DisplayId.workOrder(workOrderId)}',
        changes: {'inventoryItemId': inventoryItemId, 'returned': quantity},
      );
    });
  }

  @override
  Future<Result<List<MaterialBalance>>> reconciliation(
    String workOrderId,
  ) async => Result.success(await materialReconciliation(db.raw, workOrderId));
}
