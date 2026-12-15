import '../../../core/enums/material_request_status.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/quantity_format.dart';
import '../../analytics/presentation/inventory_usage.dart';
import '../../dashboard/presentation/dashboard_period.dart';
import '../../inventory/data/models/inventory_item.dart';
import '../../inventory/data/models/inventory_transaction.dart';
import '../../inventory/data/models/material_request.dart';
import '../domain/printable_report.dart';
import 'report_words.dart';

/// The materials usage report of a period (2026-12-13, the GSU
/// Administrator's feedback): what was used on work orders and what it
/// cost, what technicians asked for, and the stock's value.
///
/// Use is what accomplishment reports recorded as consumed in the period;
/// requests are those filed in it. The stock and its value are as they
/// stand now: the store keeps no past balances to read them from.
abstract final class MaterialsUsageReport {
  static const String name = 'Materials Usage Report';

  static PrintableReport of({
    required DashboardPeriod period,
    required List<InventoryTransaction> movements,
    required List<InventoryItem> items,
    required List<MaterialRequest> requests,
    required DateTime now,
  }) {
    final byId = {for (final item in items) item.id: item};
    final used = InventoryUsage.mostUsed([
      for (final movement in movements)
        if (period.includes(movement.performedAt, now)) movement,
    ], byId);
    final filed =
        requests
            .where((request) => period.includes(request.createdAt, now))
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final stock = [...items]..sort((a, b) => a.name.compareTo(b.name));

    final valueUsed = used.fold<double>(
      0,
      (sum, use) => sum + (use.value ?? 0),
    );
    final unpricedUsed = used.where((use) => use.value == null).length;
    final stockValue = stock.fold<double>(
      0,
      (sum, item) => sum + (item.stockValue ?? 0),
    );
    final unpricedStock = stock.where((item) => item.unitCost == null).length;
    final pending = filed
        .where((request) => request.status == MaterialRequestStatus.pending)
        .length;

    String? unpriced(int count, String what) => count == 0
        ? null
        : '$count $what${count == 1 ? ' has' : 's have'} no unit cost, so '
              'no value is counted for ${count == 1 ? 'it' : 'them'}.';

    return PrintableReport(
      title: reportTitle(period, name),
      periodLabel: reportPeriodLabel(period, now),
      generatedAt: now,
      fileName: reportFileName('materials-usage', period, now),
      figures: [
        ReportFigure('Materials used', '${used.length}'),
        ReportFigure('Value used', QuantityFormat.pesos(valueUsed)),
        ReportFigure(
          'Material requests',
          pending == 0
              ? '${filed.length}'
              : '${filed.length} ($pending pending)',
        ),
        ReportFigure('Stock value now', QuantityFormat.pesos(stockValue)),
      ],
      tables: [
        ReportTable(
          title: 'Materials used',
          columns: const [
            ReportColumn('Material', flex: 2.4),
            ReportColumn('Used', width: 90, numeric: true),
            ReportColumn('Work orders', width: 70, numeric: true),
            ReportColumn('Unit cost', width: 80, numeric: true),
            ReportColumn('Value', width: 90, numeric: true),
          ],
          rows: [
            for (final use in used)
              [
                use.name,
                QuantityFormat.withUnit(use.quantity, use.unit),
                '${use.jobs}',
                switch (byId[use.itemId]?.unitCost) {
                  final cost? => QuantityFormat.pesos(cost),
                  null => '',
                },
                switch (use.value) {
                  final value? => QuantityFormat.pesos(value),
                  null => '',
                },
              ],
          ],
          empty: 'No material was recorded as used in this period.',
          note: unpriced(unpricedUsed, 'material used'),
        ),
        ReportTable(
          title: 'Material requests',
          columns: const [
            ReportColumn('Filed', width: 96),
            ReportColumn('Work order', width: 102),
            ReportColumn('Technician', flex: 1.4),
            ReportColumn('Materials asked for', flex: 3),
            ReportColumn('Status', width: 64),
          ],
          rows: [
            for (final request in filed)
              [
                reportMoment.format(request.createdAt.toLocal()),
                DisplayId.workOrder(request.workOrderId),
                request.requestedByName,
                [
                  for (final line in request.items)
                    '${line.itemName} × '
                        '${QuantityFormat.withUnit(line.quantity, line.unitOfMeasurement)}',
                ].join(', '),
                request.status.label,
              ],
          ],
          empty: 'No material request was filed in this period.',
        ),
        ReportTable(
          title: 'Stock on hand and its value',
          columns: const [
            ReportColumn('Material', flex: 2.4),
            ReportColumn('Category', flex: 1.2),
            ReportColumn('In stock', width: 90, numeric: true),
            ReportColumn('Unit cost', width: 80, numeric: true),
            ReportColumn('Stock value', width: 90, numeric: true),
            ReportColumn('Status', width: 72),
          ],
          rows: [
            for (final item in stock)
              [
                item.name,
                item.category,
                QuantityFormat.withUnit(
                  item.quantityAvailable,
                  item.unitOfMeasurement,
                ),
                switch (item.unitCost) {
                  final cost? => QuantityFormat.pesos(cost),
                  null => '',
                },
                switch (item.stockValue) {
                  final value? => QuantityFormat.pesos(value),
                  null => '',
                },
                item.isOutOfStock
                    ? 'Out of stock'
                    : item.isLowStock
                    ? 'Low stock'
                    : 'In stock',
              ],
          ],
          empty: 'There are no materials yet.',
          note: [
            'As the stock stands now, whatever the period.',
            ?unpriced(unpricedStock, 'material'),
          ].join(' '),
        ),
      ],
    );
  }
}
