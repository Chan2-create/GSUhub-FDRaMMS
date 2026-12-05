import '../../../../core/data/row_record.dart';
import '../../../../core/data/supabase_repository.dart';
import '../../../../core/utils/result.dart';
import '../../../audit/data/models/audit_actor.dart';
import '../models/allocated_material.dart';
import '../models/material_balance.dart';
import 'material_allocation_repository.dart';

/// Supabase-backed [MaterialAllocationRepository] (Objective 1): what GSU
/// sets aside for a work order, directly or by approving a request (6.B).
/// Setting materials aside moves no stock.
class MaterialAllocationRepositoryImpl extends SupabaseRepository
    implements MaterialAllocationRepository {
  const MaterialAllocationRepositoryImpl({
    required super.client,
    required super.guard,
    super.live,
  });

  static const String _table = 'work_order_materials_allocated';

  @override
  Stream<Result<List<AllocatedMaterial>>> watchForWorkOrder(
    String workOrderId,
  ) => guard.stream(
    liveRows(_table, (rows) => rows.eq('work_order_id', workOrderId)).map(
      (rows) =>
          [
            for (final row in rows)
              AllocatedMaterial.fromRecord(
                RowRecord.fromKeyedRow(row, idColumn: 'inventory_item_id'),
              ),
          ]..sort(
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
  }) => rpc('allocate_material', {
    'work_order_id': workOrderId,
    'inventory_item_id': inventoryItemId,
    'quantity': quantity,
  });

  @override
  Future<Result<void>> remove({
    required String workOrderId,
    required String inventoryItemId,
    required AuditActor actor,
  }) => rpc('remove_allocation', {
    'work_order_id': workOrderId,
    'inventory_item_id': inventoryItemId,
  });

  @override
  Future<Result<void>> issue({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    required AuditActor actor,
  }) => rpc('issue_material', {
    'work_order_id': workOrderId,
    'inventory_item_id': inventoryItemId,
    'quantity': quantity,
  });

  @override
  Future<Result<void>> returnUnused({
    required String workOrderId,
    required String inventoryItemId,
    required double quantity,
    required AuditActor actor,
    String? note,
  }) => rpc('return_unused_material', {
    'work_order_id': workOrderId,
    'inventory_item_id': inventoryItemId,
    'quantity': quantity,
    'note': note?.trim(),
  });

  @override
  Future<Result<List<MaterialBalance>>> reconciliation(String workOrderId) =>
      rpcFor<List<dynamic>>('material_reconciliation', {
        'work_order_id': workOrderId,
      }, changesData: false).then(
        (result) => result.map(
          (rows) => [
            for (final row in rows.cast<Map<String, dynamic>>())
              MaterialBalance.fromRecord(
                RowRecord.fromKeyedRow(row, idColumn: 'inventory_item_id'),
              ),
          ],
        ),
      );
}
