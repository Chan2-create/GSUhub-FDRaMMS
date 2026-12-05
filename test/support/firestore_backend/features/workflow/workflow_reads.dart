import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/features/inventory/data/models/material_balance.dart';

/// Reads the workflow additions need before a transaction, which cannot
/// query (2026-12-05, mirroring 20261205120000_workflow_additions.sql).

/// The active administrators, to tell.
Future<List<String>> activeAdmins(FirebaseFirestore db) async {
  final found = await db
      .collection(TableNames.users)
      .where('role', isEqualTo: 'admin')
      .get();
  return [
    for (final doc in found.docs)
      if (doc.data()['accountStatus'] == 'active') doc.id,
  ];
}

/// As app.material_balance: issued and returned from the ledger; used from
/// the filed reports plus what is recorded now.
Future<({double issued, double used, double returned})> materialBalance(
  FirebaseFirestore db,
  String workOrderId,
  String itemId,
) async {
  final ledger = await db
      .collection(TableNames.inventoryTransactions)
      .where('workOrderId', isEqualTo: workOrderId)
      .get();
  var issued = 0.0;
  var returned = 0.0;
  for (final doc in ledger.docs) {
    final data = doc.data();
    if (data['inventoryItemId'] != itemId) continue;
    final quantity = (data['quantity'] as num?)?.toDouble() ?? 0;
    if (data['type'] == 'issuance') issued += quantity;
    if (data['type'] == 'returned') returned += quantity;
  }
  var used = 0.0;
  final filed = await db
      .collection(TableNames.accomplishmentReports)
      .where('workOrderId', isEqualTo: workOrderId)
      .get();
  for (final doc in filed.docs) {
    for (final line in (doc.data()['materialsUsed'] as List? ?? const [])) {
      final map = (line as Map).cast<String, dynamic>();
      if (map['inventoryItemId'] == itemId) {
        used += (map['quantityUsed'] as num?)?.toDouble() ?? 0;
      }
    }
  }
  final recorded = await db
      .collection(TableNames.workOrders)
      .doc(workOrderId)
      .collection(TableNames.materialsUsed)
      .doc(itemId)
      .get();
  used += (recorded.data()?['quantityUsed'] as num?)?.toDouble() ?? 0;
  return (issued: issued, used: used, returned: returned);
}

/// As app.material_reconciliation: every material pre-assigned to, issued
/// for or returned from [workOrderId].
Future<List<MaterialBalance>> materialReconciliation(
  FirebaseFirestore db,
  String workOrderId,
) async {
  final allocated = await db
      .collection(TableNames.workOrders)
      .doc(workOrderId)
      .collection(TableNames.materialsAllocated)
      .get();
  final ledger = await db
      .collection(TableNames.inventoryTransactions)
      .where('workOrderId', isEqualTo: workOrderId)
      .get();
  final ids = <String>{
    for (final doc in allocated.docs) doc.id,
    for (final doc in ledger.docs)
      if (doc.data()['type'] == 'issuance' || doc.data()['type'] == 'returned')
        doc.data()['inventoryItemId'] as String,
  };
  final balances = <MaterialBalance>[];
  for (final id in ids) {
    final item = await db.collection(TableNames.inventoryItems).doc(id).get();
    if (!item.exists) continue;
    final allocation = allocated.docs.where((doc) => doc.id == id).firstOrNull;
    final balance = await materialBalance(db, workOrderId, id);
    balances.add(
      MaterialBalance(
        inventoryItemId: id,
        itemName: item.data()?['name'] as String? ?? id,
        unitOfMeasurement:
            item.data()?['unitOfMeasurement'] as String? ?? 'units',
        allocated: (allocation?.data()['quantity'] as num?)?.toDouble() ?? 0,
        issued: balance.issued,
        used: balance.used,
        returned: balance.returned,
      ),
    );
  }
  return balances..sort(
    (a, b) => a.itemName.toLowerCase().compareTo(b.itemName.toLowerCase()),
  );
}
