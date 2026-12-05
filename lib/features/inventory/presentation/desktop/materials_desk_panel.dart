import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/quantity_format.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/photo_thumbnail.dart';
import '../../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../data/models/inventory_item.dart';
import '../inventory_providers.dart';
import '../widgets/material_dialogs.dart';
import 'inventory_desk_parts.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Which materials the list shows, by their stock.
enum StockFilter {
  all('All'),
  low('Low stock'),
  out('Out of stock');

  const StockFilter(this.label);

  final String label;

  bool admits(InventoryItem item) => switch (this) {
    StockFilter.all => true,
    StockFilter.low => item.isLowStock,
    StockFilter.out => item.isOutOfStock,
  };
}

/// A material's stock, as a tone and words: out of stock is red, low is
/// amber, the rest green.
(String, DashTone) stockState(InventoryItem item) => switch (item) {
  _ when item.isOutOfStock => ('Out of stock', DashTone.danger),
  _ when item.isLowStock => ('Low stock', DashTone.waiting),
  _ => ('In stock', DashTone.done),
};

/// The Materials tab (2026-12-05): one card, its search, category and
/// stock filters in the header, every material a row of the console's
/// table. A row opens the material; its buttons edit it, record a
/// delivery (Order, when low) and delete it, as the cards did.
class MaterialsDeskPanel extends ConsumerStatefulWidget {
  const MaterialsDeskPanel({
    required this.stock,
    required this.onStock,
    super.key,
  });

  /// Kept by the page, so the Low stock key number can set it.
  final StockFilter stock;
  final ValueChanged<StockFilter> onStock;

  @override
  ConsumerState<MaterialsDeskPanel> createState() => _MaterialsDeskPanelState();
}

class _MaterialsDeskPanelState extends ConsumerState<MaterialsDeskPanel> {
  static const int _pageSize = 10;

  final _search = TextEditingController();
  String? _category;
  int _page = 0;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Material', flex: 28),
    InventoryColumn('Category', flex: 12),
    InventoryColumn('In stock', flex: 12),
    InventoryColumn('Status', flex: 17),
    InventoryColumn('Stock value', flex: 15),
    InventoryColumn(
      '',
      width: 216 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  void didUpdateWidget(covariant MaterialsDeskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stock != widget.stock) _page = 0;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(inventoryItemsProvider);
    final items = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final categories = items == null
        ? const <String>[]
        : ({for (final item in items) item.category}.toList()..sort());

    final query = _search.text.trim().toLowerCase();
    bool matches(InventoryItem item) =>
        (_category == null || item.category == _category) &&
        (query.isEmpty ||
            item.name.toLowerCase().contains(query) ||
            item.category.toLowerCase().contains(query) ||
            item.qrCode.toLowerCase().contains(query) ||
            (item.specification?.toLowerCase().contains(query) ?? false));
    final searched = items?.where(matches).toList();
    final shown = searched?.where(widget.stock.admits).toList();

    final low = items?.where((item) => item.isLowStock).length;
    final subtitle = items == null
        ? 'Every material the store keeps, and how much is left.'
        : [
            '${items.length} material${items.length == 1 ? '' : 's'}',
            if ((low ?? 0) > 0) '$low at or below minimum',
          ].join(' · ');

    return DashboardCard(
      title: 'Consumable materials',
      subtitle: subtitle,
      contentPadding: EdgeInsets.zero,
      trailing: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InventorySearchField(
              controller: _search,
              hint: 'Search name, category or code',
              width: math.min(
                ReportsDeskMetrics.searchWidth,
                constraints.maxWidth,
              ),
              onChanged: (_) => setState(() => _page = 0),
            ),
            _CategoryMenu(
              categories: categories,
              value: _category,
              onChanged: (category) => setState(() {
                _category = category;
                _page = 0;
              }),
            ),
            FilledButton.icon(
              onPressed: () => showMaterialFormDialog(context),
              style: inventoryPrimaryButtonStyle(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add material'),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
            ),
            child: Wrap(
              spacing: DashMetrics.controlGap,
              runSpacing: DashMetrics.controlGap,
              children: [
                for (final filter in StockFilter.values)
                  InventoryFilterPill(
                    label: filter.label,
                    count: searched?.where(filter.admits).length,
                    tone: switch (filter) {
                      StockFilter.all => null,
                      StockFilter.low => DashTone.waiting,
                      StockFilter.out => DashTone.danger,
                    },
                    selected: widget.stock == filter,
                    onPressed: () => widget.onStock(filter),
                  ),
              ],
            ),
          ),
          _table(context, value, items, shown),
        ],
      ),
    );
  }

  Widget _table(
    BuildContext context,
    AsyncValue<Result<List<InventoryItem>>> value,
    List<InventoryItem>? items,
    List<InventoryItem>? shown,
  ) {
    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    if (failure != null) {
      return InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [
          InventoryTableState(
            message: failure,
            icon: ShellIcons.cancelled,
            danger: true,
            action: OutlinedButton(
              onPressed: () => ref.invalidate(inventoryItemsProvider),
              style: reportsDeskToolbarButtonStyle(),
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }
    if (items == null || shown == null) {
      return const InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [InventorySkeletonRows()],
      );
    }
    if (shown.isEmpty) {
      // Searched or narrowed to a category, as against only the stock
      // filter: "No material matches" is about the former.
      final narrowed = _category != null || _search.text.trim().isNotEmpty;
      final filtered = narrowed || widget.stock != StockFilter.all;
      return InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [
          InventoryTableState(
            icon: items.isEmpty ? ShellIcons.inventory : ShellIcons.noResults,
            message: items.isEmpty
                ? 'No materials yet. Add the store’s materials with Add '
                      'material.'
                : narrowed
                ? 'No material matches.'
                : widget.stock == StockFilter.low
                ? 'Every material is above its minimum.'
                : 'Nothing is out of stock.',
            action: filtered && items.isNotEmpty
                ? TextButton(
                    onPressed: () {
                      _search.clear();
                      setState(() {
                        _category = null;
                        _page = 0;
                      });
                      widget.onStock(StockFilter.all);
                    },
                    style: inventoryQuietButtonStyle(),
                    child: const Text('Clear filters'),
                  )
                : null,
          ),
        ],
      );
    }

    final pages = (shown.length / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final rows = shown.skip(page * _pageSize).take(_pageSize);
    return InventoryTable(
      columns: _columns,
      minWidth: 880,
      footer: InventoryPager(
        page: page,
        pageSize: _pageSize,
        total: shown.length,
        noun: 'material',
        onPage: (page) => setState(() => _page = page),
      ),
      children: [
        for (final item in rows)
          InventoryTableRow(
            key: ValueKey(item.id),
            columns: _columns,
            onTap: () => showMaterialDetailsDialog(context, item.id),
            highlight: item.isLowStock
                ? DashColors.toneDot(
                    item.isOutOfStock ? DashTone.danger : DashTone.waiting,
                  )
                : null,
            cells: _cells(context, item),
          ),
      ],
    );
  }

  List<Widget> _cells(BuildContext context, InventoryItem item) {
    final (stockLabel, tone) = stockState(item);
    final low = item.isLowStock;
    final quantityInk = item.isOutOfStock
        ? DashColors.toneInk(DashTone.danger)
        : low
        ? DashColors.toneInk(DashTone.waiting)
        : AppColors.textPrimary;
    final cost = item.unitCost;
    return [
      Row(
        children: [
          _MaterialThumb(item: item),
          const SizedBox(width: 12),
          Expanded(
            child: InventoryTwoLine(title: item.name, subtitle: item.qrCode),
          ),
        ],
      ),
      InventoryTwoLine(
        title: item.category,
        subtitle: item.specification,
        titleStyle: DashText.body,
      ),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: QuantityFormat.amount(item.quantityAvailable),
                  style: DashText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: quantityInk,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: ' ${item.unitOfMeasurement}',
                  style: DashText.caption,
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            'Min ${QuantityFormat.amount(item.minimumThreshold)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.caption.copyWith(
              color: DashColors.toneInk(DashTone.ended),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      ToneChip(label: stockLabel, tone: tone),
      InventoryTwoLine(
        title: switch (item.stockValue) {
          final value? => QuantityFormat.wholePesos(value),
          null => '—',
        },
        subtitle: cost == null
            ? 'No unit cost'
            : '${QuantityFormat.pesos(cost)} / ${item.unitOfMeasurement}',
        titleStyle: DashText.body.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (low)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Tooltip(
                message: 'Record stock received for ${item.name}',
                excludeFromSemantics: true,
                child: FilledButton(
                  onPressed: () => showDeliveryDialog(context, item),
                  style: inventoryPrimaryButtonStyle(compact: true),
                  child: Semantics(
                    label: 'Order more ${item.name}',
                    excludeSemantics: true,
                    child: const Text('Order'),
                  ),
                ),
              ),
            )
          else
            InventoryRowIconButton(
              tooltip: 'Record a delivery of ${item.name}',
              icon: Icons.add_shopping_cart_rounded,
              onPressed: () => showDeliveryDialog(context, item),
            ),
          InventoryRowIconButton(
            tooltip: 'Edit ${item.name}',
            icon: Icons.edit_outlined,
            onPressed: () => showMaterialFormDialog(context, item: item),
          ),
          InventoryRowIconButton(
            tooltip: 'Delete ${item.name}',
            icon: Icons.delete_outline_rounded,
            danger: true,
            onPressed: () => showDeleteMaterialDialog(context, item),
          ),
        ],
      ),
    ];
  }
}

/// A material's photo, 40px with rounded corners; the inventory icon on
/// the track's fill when it has none.
class _MaterialThumb extends StatelessWidget {
  const _MaterialThumb({required this.item});

  final InventoryItem item;

  static const double _size = 40 * _px;

  @override
  Widget build(BuildContext context) {
    final url = item.photoUrl;
    final radius = BorderRadius.circular(8);
    if (url == null) {
      return Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          color: ReportsDeskColors.inputFill,
          border: Border.all(color: ReportsDeskColors.divider),
          borderRadius: radius,
        ),
        alignment: Alignment.center,
        child: ShellIcon(
          ShellIcons.inventory,
          size: 18,
          color: DashColors.toneInk(DashTone.ended),
        ),
      );
    }
    return Container(
      width: _size,
      height: _size,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        border: Border.all(color: ReportsDeskColors.divider),
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: PhotoThumbnail(
          url: url,
          width: _size - 2,
          height: _size - 2,
          semanticLabel: 'Photo of ${item.name}',
        ),
      ),
    );
  }
}

/// "Category: All": the toolbar's button, its menu of the categories in
/// use, the chosen one ticked.
class _CategoryMenu extends StatelessWidget {
  const _CategoryMenu({
    required this.categories,
    required this.value,
    required this.onChanged,
  });

  final List<String> categories;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, String? category) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      leadingIcon: value == category
          ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
          : const SizedBox(width: 16),
      onPressed: () => onChanged(category),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 160),
        child: Text(label),
      ),
    );
    return MenuAnchor(
      style: barPopoverStyle(),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option('All categories', null),
              for (final category in categories) option(category, category),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'Filter by category',
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(selected: value != null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 16, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Text('Category: ${value ?? 'All'}'),
              const SizedBox(width: 6),
              ShellIcon(
                ShellIcons.chevronDown,
                size: 14,
                color: DashColors.toneInk(DashTone.ended),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
