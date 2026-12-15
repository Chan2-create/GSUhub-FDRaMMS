import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/breakpoints.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/console_tabs.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../tools/presentation/tool_providers.dart';
import '../../tools/presentation/tools_section.dart';
import 'desktop/inventory_desk_header.dart';
import 'desktop/inventory_desk_parts.dart';
import 'desktop/materials_desk_panel.dart';
import 'desktop/requests_desk_panel.dart';
import 'inventory_providers.dart';

/// The page's three tabs, under the key numbers.
enum InventoryTab {
  materials('Materials', 'materials', ShellIcons.inventory),
  requests('Requests', 'requests', ShellIcons.inbox),
  tools('Tools', 'tools', ShellIcons.tool);

  const InventoryTab(this.label, this.param, this.icon);

  final String label;

  /// Its name in the page's address: `/admin/inventory?tab=requests`
  /// opens on Requests, which is where a "Materials requested" notice
  /// leads.
  final String param;

  /// The tab's icon, one of the console frame's.
  final String icon;

  /// The tab named by a `tab` query parameter, or null for none or an
  /// unknown name.
  static InventoryTab? fromParam(String? param) {
    for (final tab in values) {
      if (tab.param == param) return tab;
    }
    return null;
  }
}

/// Inventory Management (Objectives 6.A–6.B).
///
/// Every number and row is read live from `inventory_items`, `tools`,
/// `tool_loans`, `tool_requests` and `material_requests`.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header with Scan QR, the four key numbers as a strip (each opens
/// what it counts), then Materials, Requests and Tools one at a time,
/// each a card holding the console's table or list. Every tab stays
/// built while another is open, so a search or a table's page survives a
/// look at another. Nothing about what is read or written changed: the
/// same providers, controllers and dialogs.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({this.initialTab, super.key});

  /// The tab to open on, from the page's address; Materials when null.
  final InventoryTab? initialTab;

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  late InventoryTab _open = widget.initialTab ?? InventoryTab.materials;

  /// The Materials tab's stock filter: kept here, so the Low stock key
  /// number can open the tab already narrowed.
  StockFilter _stock = StockFilter.all;

  /// The Tools tab's, for the same reason (2026-12-16).
  ToolFilter _tools = ToolFilter.all;

  @override
  void didUpdateWidget(covariant InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new address while the page is open (a second notice, say) opens
    // the tab it names; an address without one leaves the open tab be.
    final asked = widget.initialTab;
    if (asked != null && asked != oldWidget.initialTab) _open = asked;
  }

  void _show(InventoryTab tab, {StockFilter? stock, ToolFilter? tools}) =>
      setState(() {
        _open = tab;
        if (stock != null) _stock = stock;
        if (tools != null) _tools = tools;
      });

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingMaterialRequestCountProvider);
    // Tool requests waiting for a technician (2026-11-16).
    final waiting = switch (ref.watch(openToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => value.length,
      _ => 0,
    };
    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The sections come in one after another on a desktop, as on
          // Damage Reports; on a phone, as they are.
          final animate = constraints.maxWidth >= Breakpoints.compact;
          Widget reveal(int index, Widget child) => animate
              ? ReportsDesktopReveal(staggerIndex: index, child: child)
              : child;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              reveal(
                0,
                InventoryDeskHeader(toolsOpen: _open == InventoryTab.tools),
              ),
              const SizedBox(height: DashMetrics.gutter),
              reveal(
                1,
                InventoryDeskKpis(
                  onOpenMaterials: () =>
                      _show(InventoryTab.materials, stock: StockFilter.all),
                  onOpenLowStock: () =>
                      _show(InventoryTab.materials, stock: StockFilter.low),
                  onOpenLoans: () =>
                      _show(InventoryTab.tools, tools: ToolFilter.notReturned),
                  onOpenRepairs: () =>
                      _show(InventoryTab.tools, tools: ToolFilter.inRepair),
                ),
              ),
              const SizedBox(height: DashMetrics.gutter),
              reveal(
                2,
                InventoryDeskTabs<InventoryTab>(
                  tabs: InventoryTab.values,
                  selected: _open,
                  onSelected: _show,
                  labelOf: (tab) => tab.label,
                  iconOf: (tab) => tab.icon,
                  countOf: (tab) => switch (tab) {
                    InventoryTab.requests when pending > 0 => pending,
                    InventoryTab.tools when waiting > 0 => waiting,
                    _ => null,
                  },
                ),
              ),
              const SizedBox(height: DashMetrics.gutter),
              reveal(
                3,
                ConsoleTabPages<InventoryTab>(
                  tabs: InventoryTab.values,
                  open: _open,
                  pageOf: (tab) => switch (tab) {
                    InventoryTab.materials => MaterialsDeskPanel(
                      stock: _stock,
                      onStock: (stock) => setState(() => _stock = stock),
                    ),
                    InventoryTab.requests => const RequestsDeskPanel(),
                    InventoryTab.tools => ToolsSection(
                      filter: _tools,
                      onFilter: (filter) => setState(() => _tools = filter),
                    ),
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
