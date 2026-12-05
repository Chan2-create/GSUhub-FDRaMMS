import 'package:flutter/foundation.dart';

import '../../../../core/data/data_record.dart';
import '../../../../core/utils/record_converters.dart';

/// One material's account on a work order (2026-12-05, from GSU's
/// requisition and issue slip): pre-assigned, issued (handed over, so out
/// of the store), used, and returned unused. Used and returned together
/// never exceed what was issued; the database refuses it.
@immutable
class MaterialBalance {
  const MaterialBalance({
    required this.inventoryItemId,
    required this.itemName,
    required this.unitOfMeasurement,
    this.allocated = 0,
    this.issued = 0,
    this.used = 0,
    this.returned = 0,
  });

  factory MaterialBalance.fromRecord(DataRecord record) {
    final data = record.fields;
    double number(String key) => (data[key] as num?)?.toDouble() ?? 0;
    return MaterialBalance(
      inventoryItemId: record.id,
      itemName: RecordConverters.require<String>(data, 'itemName'),
      unitOfMeasurement: RecordConverters.require<String>(
        data,
        'unitOfMeasurement',
      ),
      allocated: number('allocated'),
      issued: number('issued'),
      used: number('used'),
      returned: number('returned'),
    );
  }

  final String inventoryItemId;
  final String itemName;
  final String unitOfMeasurement;
  final double allocated;
  final double issued;
  final double used;
  final double returned;

  /// Issued and neither used nor returned: what the technician still has.
  double get unused {
    final left = issued - used - returned;
    return left > 0 ? left : 0;
  }

  /// Pre-assigned and not yet handed over.
  double get toIssue {
    final left = allocated - issued;
    return left > 0 ? left : 0;
  }

  @override
  bool operator ==(Object other) =>
      other is MaterialBalance &&
      other.inventoryItemId == inventoryItemId &&
      other.itemName == itemName &&
      other.unitOfMeasurement == unitOfMeasurement &&
      other.allocated == allocated &&
      other.issued == issued &&
      other.used == used &&
      other.returned == returned;

  @override
  int get hashCode => Object.hash(
    inventoryItemId,
    itemName,
    unitOfMeasurement,
    allocated,
    issued,
    used,
    returned,
  );
}
