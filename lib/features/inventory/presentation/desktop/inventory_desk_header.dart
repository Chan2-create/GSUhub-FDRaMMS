import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/enums/tool_status.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/utils/quantity_format.dart';
import '../../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../reports/presentation/report_providers.dart';
import '../../../reports/presentation/report_window.dart';
import '../../../tools/presentation/tool_providers.dart';
import '../../../tools/presentation/tools_section.dart';
import '../inventory_providers.dart';

/// "Inventory Management", what the page is for, Export Report and
/// Scan QR: a label read here opens its material or tool, whichever tab is
/// open.
///
/// Export Report (2026-12-16; View report since 2026-12-13): the
/// materials usage and tool usage reports of a period, in the report
/// window; it opens on the tools' report when [toolsOpen].
class InventoryDeskHeader extends ConsumerWidget {
  const InventoryDeskHeader({this.toolsOpen = false, super.key});

  final bool toolsOpen;

  static const Key reportKey = ValueKey('inventory-report');

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: ReportsDeskMetrics.sectionGap,
    runSpacing: ReportsDeskMetrics.toolbarGap * 2,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Inventory Management', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'The GSU store: its materials and their stock, the requests '
              'from the field, and the tools out on loan.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      Wrap(
        spacing: ReportsDeskMetrics.toolbarGap,
        runSpacing: ReportsDeskMetrics.toolbarGap,
        children: [
          Tooltip(
            message:
                'Materials used and requested, the stock’s value, and '
                'how often each tool was used, for any period',
            waitDuration: const Duration(milliseconds: 500),
            child: OutlinedButton.icon(
              key: reportKey,
              onPressed: () => showReportWindow(
                context,
                kinds: [materialsUsageReportKind, toolUsageReportKind],
                open: toolsOpen ? toolUsageReportKind : null,
              ),
              style: reportsDeskToolbarButtonStyle(),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('Export Report'),
            ),
          ),
          Tooltip(
            message:
                'Read a material’s or a tool’s QR label to open its record',
            waitDuration: const Duration(milliseconds: 500),
            child: OutlinedButton.icon(
              onPressed: () => scanInventoryLabel(context, ref),
              style: reportsDeskToolbarButtonStyle(),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: const Text('Scan QR'),
            ),
          ),
        ],
      ),
    ],
  );
}

/// The four key numbers, as the Dashboard draws its own: a strip on the
/// page, thin rules between. Each opens what it counts: the stock, the
/// materials below their minimum, the tools not yet returned, or those in
/// repair.
class InventoryDeskKpis extends ConsumerWidget {
  const InventoryDeskKpis({
    required this.onOpenMaterials,
    required this.onOpenLowStock,
    required this.onOpenLoans,
    required this.onOpenRepairs,
    super.key,
  });

  final VoidCallback onOpenMaterials;
  final VoidCallback onOpenLowStock;

  /// The tools not yet returned, and those in repair.
  final VoidCallback onOpenLoans;
  final VoidCallback onOpenRepairs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsValue = ref.watch(inventoryItemsProvider);
    final toolsValue = ref.watch(allToolsProvider);
    final loansValue = ref.watch(openLoansProvider);

    final items = itemsValue.value?.fold((items) => items, (_) => null);
    final tools = toolsValue.value?.fold((tools) => tools, (_) => null);
    final loans = loansValue.value?.fold((loans) => loans, (_) => null);

    bool failed(AsyncValue<Object?> value, bool isFailure) =>
        value.hasError || isFailure;
    final itemsFailed = failed(
      itemsValue,
      itemsValue.value?.isFailure ?? false,
    );
    final toolsFailed = failed(
      toolsValue,
      toolsValue.value?.isFailure ?? false,
    );
    final loansFailed = failed(
      loansValue,
      loansValue.value?.isFailure ?? false,
    );

    final priced = items?.where((item) => item.unitCost != null).toList();
    final unpriced = items == null ? 0 : items.length - priced!.length;
    final value = priced?.fold<double>(
      0,
      (sum, item) => sum + item.stockValue!,
    );
    final low = items?.where((item) => item.isLowStock).length;
    final out = items?.where((item) => item.isOutOfStock).length;

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final due = loans
        ?.where(
          (loan) => switch (loan.expectedReturnAt?.toLocal()) {
            final at? => !at.isBefore(startOfToday) && !at.isAfter(endOfToday),
            null => false,
          },
        )
        .length;
    final overdue = loans
        ?.where(
          (loan) =>
              loan.expectedReturnAt?.toLocal().isBefore(startOfToday) ?? false,
        )
        .length;
    final inRepair = tools
        ?.where((tool) => tool.status == ToolStatus.inRepair)
        .length;

    String plural(int count, String noun) =>
        '$count $noun${count == 1 ? '' : 's'}';

    final tiles = [
      KpiTile(
        label: 'Total stock value',
        valueText: value == null ? null : QuantityFormat.wholePesos(value),
        definition:
            'Quantity in stock × unit cost, for every material with a unit '
            'cost.',
        alert: unpriced > 0
            ? '${plural(unpriced, 'material')} without a unit cost'
            : null,
        footer: items == null || unpriced > 0
            ? null
            : KpiNote('Across ${plural(items.length, 'material')}'),
        isLoading: itemsValue.isLoading && items == null,
        hasError: itemsFailed,
        onTap: onOpenMaterials,
      ),
      KpiTile(
        label: 'Active tool loans',
        value: loans?.length,
        definition:
            'Tools out with a technician. Due today counts loans whose '
            'return date is today.',
        alert: (overdue ?? 0) > 0 ? '$overdue overdue' : null,
        footer: loans == null ? null : KpiNote('${due ?? 0} due today'),
        isLoading: loansValue.isLoading && loans == null,
        hasError: loansFailed,
        onTap: onOpenLoans,
      ),
      KpiTile(
        label: 'Low stock alerts',
        value: low,
        definition:
            'Materials at or below the minimum set for them. Each offers '
            'Order, which records the stock received.',
        alert: (low ?? 0) > 0
            ? (out ?? 0) > 0
                  ? '$out out of stock'
                  : 'Reorder soon'
            : null,
        footer: low == null || low > 0
            ? null
            : const KpiNote('Every material is above its minimum'),
        isLoading: itemsValue.isLoading && items == null,
        hasError: itemsFailed,
        onTap: onOpenLowStock,
      ),
      KpiTile(
        label: 'Tools in repair',
        value: inRepair,
        definition:
            'Tools sent to repair, including any that came back broken.',
        footer: tools == null
            ? null
            : KpiNote('Of ${plural(tools.length, 'tool')} in total'),
        isLoading: toolsValue.isLoading && tools == null,
        hasError: toolsFailed,
        onTap: onOpenRepairs,
      ),
    ];

    // Four numbers need 1,280 to sit in one row at the strip's own cell
    // width; narrower, two by two, as Damage Reports lays out its own;
    // on a phone, the strip's column.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 1280 || width < 560) return KpiStrip(children: tiles);
        final cell = (width - DashMetrics.kpiPaddingX) / 2;
        return Wrap(
          spacing: DashMetrics.kpiPaddingX,
          runSpacing: DashMetrics.kpiPaddingY * 3,
          children: [
            for (final tile in tiles) SizedBox(width: cell, child: tile),
          ],
        );
      },
    );
  }
}
