import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/inventory_transaction_type.dart';
import 'package:gsuhub/core/enums/item_condition.dart';
import 'package:gsuhub/core/enums/material_request_status.dart';
import 'package:gsuhub/core/enums/tool_status.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/features/dashboard/presentation/dashboard_period.dart';
import 'package:gsuhub/features/inventory/data/models/inventory_item.dart';
import 'package:gsuhub/features/inventory/data/models/inventory_transaction.dart';
import 'package:gsuhub/features/inventory/data/models/material_line.dart';
import 'package:gsuhub/features/inventory/data/models/material_request.dart';
import 'package:gsuhub/features/reports/presentation/materials_usage_report.dart';
import 'package:gsuhub/features/reports/presentation/printable_report_pdf.dart';
import 'package:gsuhub/features/reports/presentation/report_words.dart';
import 'package:gsuhub/features/reports/presentation/tool_usage_report.dart';
import 'package:gsuhub/features/tools/data/models/tool.dart';
import 'package:gsuhub/features/tools/data/models/tool_loan.dart';

/// Inventory's Export Report (2026-12-13, the GSU Administrator's feedback):
/// how many times each tool was used in a period, and the materials used,
/// asked for and in stock, with their value.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 13, 15);
  const december = DashboardPeriod(DashboardRange.monthly);

  Tool tool(String id, String code, String name) => Tool(
    id: id,
    toolCode: code,
    name: name,
    status: ToolStatus.available,
    condition: ItemCondition.good,
    qrCode: 'TOOL-$code',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  ToolLoan loan(
    String id,
    String toolId,
    String toolName, {
    required DateTime borrowed,
    DateTime? returned,
    String by = 'tech-1',
    ItemCondition? back,
  }) => ToolLoan(
    id: id,
    toolId: toolId,
    toolName: toolName,
    borrowedBy: by,
    borrowedAt: borrowed,
    returnedAt: returned,
    conditionOnBorrow: ItemCondition.good,
    conditionOnReturn: returned == null ? null : back ?? ItemCondition.good,
    workOrderId: 'wo-$id',
  );

  group('tool usage', () {
    final tools = [
      tool('t-drill', 'TL-0001', 'Cordless Drill'),
      tool('t-meter', 'TL-0002', 'Fluke Multimeter'),
      tool('t-ladder', 'TL-0003', 'Ladder'),
      tool('t-saw', 'TL-0004', 'Hand Saw'),
      tool('t-vise', 'TL-0005', 'Vise'),
    ];
    final loans = [
      loan(
        'l1',
        't-drill',
        'Cordless Drill',
        borrowed: DateTime(2026, 12, 1, 8),
        returned: DateTime(2026, 12, 1, 12),
      ),
      loan(
        'l2',
        't-drill',
        'Cordless Drill',
        borrowed: DateTime(2026, 12, 3, 8),
        returned: DateTime(2026, 12, 3, 10),
        by: 'tech-2',
        back: ItemCondition.broken,
      ),
      loan(
        'l3',
        't-meter',
        'Fluke Multimeter',
        borrowed: DateTime(2026, 12, 13, 9),
      ),
      // Out since October: not a December checkout, but not returned.
      loan('l-1', 't-saw', 'Hand Saw', borrowed: DateTime(2026, 10, 2, 8)),
      // November's: not December's.
      loan(
        'l0',
        't-ladder',
        'Ladder',
        borrowed: DateTime(2026, 11, 28, 9),
        returned: DateTime(2026, 11, 28, 11),
      ),
    ];

    test('counts the times each tool was used, every tool listed', () {
      final report = ToolUsageReport.of(
        period: december,
        loans: loans,
        tools: tools,
        now: now,
        technicianNames: const {
          'tech-1': 'Marcus Wright',
          'tech-2': 'Ana Cruz',
        },
      );

      expect(report.title, 'Monthly Tool Usage Report');
      expect(report.periodLabel, 'December 2026');
      expect(report.fileName, 'gsuhub-tool-usage-monthly-2026-12-01.pdf');
      expect(
        {for (final f in report.figures) f.label: f.value},
        {
          'Times borrowed': '3',
          'Tools borrowed': '2 of 5',
          'Technicians': '2',
          // The multimeter, and the saw out since October.
          'Not yet returned': '2',
          'Came back broken': '1',
        },
      );

      final usage = report.tables.first;
      expect(usage.title, 'Times each tool was borrowed');
      expect(usage.columns.map((c) => c.label), [
        'Tool',
        'Code',
        'Times borrowed',
        'Last time out',
        'Borrowed by',
        'Total time out',
      ]);
      expect(usage.rows, [
        [
          'Cordless Drill',
          'TL-0001',
          '2',
          'Dec 3, 2026',
          'Marcus Wright, Ana Cruz',
          '6 h',
        ],
        [
          'Fluke Multimeter',
          'TL-0002',
          '1',
          'Dec 13, 2026',
          'Marcus Wright',
          '6 h',
        ],
        // Not borrowed in December: when they last were.
        ['Hand Saw', 'TL-0004', '0', 'Oct 2, 2026', '', ''],
        ['Ladder', 'TL-0003', '0', 'Nov 28, 2026', '', ''],
        ['Vise', 'TL-0005', '0', 'Never', '', ''],
      ]);

      // Longest out first, with the job each is for.
      final out = report.tables[1];
      expect(out.title, 'Not yet returned');
      expect(out.rows.map((row) => row.take(4)), [
        ['Hand Saw', 'TL-0004', 'Marcus Wright', DisplayId.workOrder('wo-l-1')],
        [
          'Fluke Multimeter',
          'TL-0002',
          'Marcus Wright',
          DisplayId.workOrder('wo-l3'),
        ],
      ]);

      final checkouts = report.tables.last;
      expect(checkouts.rows, hasLength(3));
      expect(checkouts.rows.first[1], 'Cordless Drill');
      expect(checkouts.rows.last[5], 'Not yet');
      expect(checkouts.rows[1][6], 'Broken');
    });

    test('a month that has ended reads as it stood when it ended', () {
      final november = ToolUsageReport.of(
        period: DashboardPeriod(
          DashboardRange.monthly,
          anchor: DateTime(2026, 11),
        ),
        loans: [
          ...loans,
          // Out over the month's end, and back since.
          loan(
            'l9',
            't-vise',
            'Vise',
            borrowed: DateTime(2026, 11, 29),
            returned: DateTime(2026, 12, 2),
          ),
        ],
        tools: tools,
        now: now,
      );
      expect(november.tables[1].rows.map((row) => row.first), [
        'Hand Saw',
        'Vise',
      ]);
      expect(november.tables.last.rows.last[5], 'Not yet');
      // Two days to the end of November, not three to its return.
      expect(
        november.tables.first.rows.firstWhere((row) => row[0] == 'Vise').last,
        '2 days',
      );
      // December's checkouts are not November's last time out.
      expect(
        november.tables.first.rows.firstWhere((row) => row[1] == 'TL-0001')[3],
        'Never',
      );
    });

    test('a week, and a period with no checkouts', () {
      final week = ToolUsageReport.of(
        period: DashboardPeriod(
          DashboardRange.weekly,
          anchor: DateTime(2026, 12, 2),
        ),
        loans: loans,
        tools: tools,
        now: now,
      );
      expect(week.tables.first.rows.first.take(3), [
        'Cordless Drill',
        'TL-0001',
        '2',
      ]);
      expect(week.tables.first.rows.first[4], 'A technician');

      final empty = ToolUsageReport.of(
        period: DashboardPeriod(
          DashboardRange.monthly,
          anchor: DateTime(2026, 9),
        ),
        loans: loans,
        tools: tools,
        now: now,
      );
      expect(empty.tables[1].rows, isEmpty);
      expect(empty.tables.last.rows, isEmpty);
      expect(empty.tables.first.rows.map((row) => row[2]), everyElement('0'));
    });
  });

  group('materials usage', () {
    InventoryItem item(
      String id,
      String name, {
      required double stock,
      double? cost,
    }) => InventoryItem(
      id: id,
      name: name,
      category: 'Electrical',
      quantityAvailable: stock,
      unitOfMeasurement: 'pcs',
      storageLocation: 'GSU store',
      qrCode: 'INV-$id',
      minimumThreshold: 5,
      unitCost: cost,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

    InventoryTransaction used(
      String id,
      String itemId,
      String name,
      double quantity,
      DateTime at, {
      String workOrderId = 'wo-1',
    }) => InventoryTransaction(
      id: id,
      inventoryItemId: itemId,
      itemName: name,
      type: InventoryTransactionType.consumption,
      quantity: quantity,
      quantityBefore: 100,
      quantityAfter: 100 - quantity,
      performedBy: 'tech-1',
      performedAt: at,
      workOrderId: workOrderId,
    );

    final items = [
      item('led', 'LED bulb', stock: 40, cost: 120),
      item('wire', 'Electrical wire', stock: 3, cost: 25),
      item('tape', 'Electrical tape', stock: 10),
    ];
    final movements = [
      used('m1', 'led', 'LED bulb', 4, DateTime(2026, 12, 2)),
      used(
        'm2',
        'led',
        'LED bulb',
        2,
        DateTime(2026, 12, 5),
        workOrderId: 'wo-2',
      ),
      used('m3', 'tape', 'Electrical tape', 1, DateTime(2026, 12, 6)),
      used('m4', 'wire', 'Electrical wire', 9, DateTime(2026, 11, 30)),
    ];
    final requests = [
      MaterialRequest(
        id: 'r1',
        workOrderId: 'wo-1',
        requestedBy: 'tech-1',
        requestedByName: 'Marcus Wright',
        items: [
          MaterialLine(
            inventoryItemId: 'led',
            itemName: 'LED bulb',
            quantity: 4,
            unitOfMeasurement: 'pcs',
          ),
        ],
        status: MaterialRequestStatus.pending,
        createdAt: DateTime(2026, 12, 4),
        updatedAt: DateTime(2026, 12, 4),
      ),
    ];

    test('what was used and its value, what was asked for, the stock', () {
      final report = MaterialsUsageReport.of(
        period: december,
        movements: movements,
        items: items,
        requests: requests,
        now: now,
      );

      expect(report.title, 'Monthly Materials Usage Report');
      expect(
        {for (final f in report.figures) f.label: f.value},
        {
          'Materials used': '2',
          'Value used': '₱720.00',
          'Material requests': '1 (1 pending)',
          'Stock value now': '₱4,875.00',
        },
      );

      final [usedTable, requestsTable, stockTable] = report.tables;
      expect(usedTable.rows, [
        ['LED bulb', '6 pcs', '2', '₱120.00', '₱720.00'],
        ['Electrical tape', '1 pc', '1', '', ''],
      ]);
      expect(usedTable.note, contains('1 material used has no unit cost'));
      expect(requestsTable.rows.single.sublist(1), [
        DisplayId.workOrder('wo-1'),
        'Marcus Wright',
        'LED bulb × 4 pcs',
        'Pending',
      ]);
      expect(stockTable.rows.map((row) => row.first), [
        'Electrical tape',
        'Electrical wire',
        'LED bulb',
      ]);
      expect(stockTable.rows[1].last, 'Low stock');
      expect(stockTable.note, startsWith('As the stock stands now'));
    });
  });

  test('durations read plainly', () {
    expect(reportDuration(const Duration(minutes: 45)), '45 min');
    expect(reportDuration(const Duration(hours: 6, minutes: 30)), '6.5 h');
    expect(reportDuration(const Duration(days: 3, hours: 5)), '3.2 days');
  });

  test('both print, with rows and without', () async {
    for (final report in [
      ToolUsageReport.of(
        period: december,
        loans: const [],
        tools: const [],
        now: now,
      ),
      MaterialsUsageReport.of(
        period: december,
        movements: const [],
        items: [
          InventoryItem(
            id: 'led',
            name: 'LED bulb',
            category: 'Electrical',
            quantityAvailable: 40,
            unitOfMeasurement: 'pcs',
            storageLocation: 'GSU store',
            qrCode: 'INV-led',
            minimumThreshold: 5,
            unitCost: 120,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ],
        requests: const [],
        now: now,
      ),
    ]) {
      final bytes = await PrintableReportPdf.build(report);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });
}
