import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import 'scroll_when_narrow.dart';

/// One column in an [AppDataTable].
class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cell,
    this.flex = 1,
    this.width,
    this.alignment = Alignment.centerLeft,
    this.sortKey,
  });

  /// Header text. Rendered uppercase with the design's tracking.
  final String label;

  /// Builds the cell for one row.
  final Widget Function(T row) cell;

  /// Share of the remaining width, when [width] is null.
  final int flex;

  /// Fixed width, for columns that should not stretch (identifiers,
  /// action buttons).
  final double? width;

  final Alignment alignment;

  /// What the table sorts by when this header is pressed (2026-12-01);
  /// null for a column that does not sort.
  final Object? sortKey;
}

/// Which rows can be ticked, which are, and what ticking does
/// (2026-12-01): a checkbox column first, and select-all in the header for
/// the rows shown.
class AppTableSelection<T> {
  const AppTableSelection({
    required this.keyOf,
    required this.selected,
    required this.canSelect,
    required this.onChanged,
    this.reasonUnselectable,
  });

  /// The row's identity in [selected].
  final Object Function(T row) keyOf;

  final Set<Object> selected;

  final bool Function(T row) canSelect;

  /// The new selection, after a tick, an untick or select-all.
  final ValueChanged<Set<Object>> onChanged;

  /// Why a row cannot be ticked, as its checkbox's tooltip.
  final String? Function(T row)? reasonUnselectable;
}

/// Bordered table matching the dashboard's Recent Reports styling
/// (Figma `196:661`).
///
/// Built on Row/Column rather than Flutter's `DataTable`: the design needs
/// two-line cells with a caption beneath the primary text, per-row
/// heights that follow content, and a chip column — all of which fight
/// `DataTable`'s fixed row model.
///
/// Empty and error states are the caller's responsibility via
/// `AsyncValueView`; this renders rows it is given.
///
/// Narrower than its columns need (a tablet or a phone), the table keeps
/// its columns and scrolls sideways inside its card, so no cell is
/// clipped and the page itself never scrolls sideways.
///
/// Since 2026-12-01 a table may also sort by its headers ([sortKey],
/// [onSort]), open a row when it is pressed ([onRowTap]: the row lights
/// under the pointer, with a hand cursor), and tick rows ([selection]).
class AppDataTable<T> extends StatelessWidget {
  const AppDataTable({
    required this.columns,
    required this.rows,
    super.key,
    this.rowPadding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.xlSm,
      vertical: 16,
    ),
    this.scrollable = true,
    this.sortKey,
    this.ascending = true,
    this.onSort,
    this.onRowTap,
    this.rowLabel,
    this.selection,
  });

  final List<AppTableColumn<T>> columns;
  final List<T> rows;
  final EdgeInsets rowPadding;

  /// False where the table always has its room and sits in an
  /// IntrinsicHeight (the dashboard's wide layout): measuring the room,
  /// to scroll when narrow, cannot report an intrinsic height.
  final bool scrollable;

  /// The column sorted by, and which way: its header shows an arrow.
  final Object? sortKey;
  final bool ascending;

  /// A sortable header was pressed.
  final ValueChanged<Object>? onSort;

  /// A row was pressed.
  final ValueChanged<T>? onRowTap;

  /// What a screen reader says a pressable row opens ("Open report
  /// #DR-0012").
  final String Function(T row)? rowLabel;

  final AppTableSelection<T>? selection;

  /// The least a stretching column is given (per unit of flex) before the
  /// table scrolls. Small enough that every table fits as drawn at the
  /// design's 1440 width.
  static const double minFlexibleWidth = 64;

  static const double _checkboxWidth = 44;

  double get _minWidth =>
      minWidthOf(columns, rowPadding: rowPadding) +
      (selection == null ? 0 : _checkboxWidth);

  /// The least width [columns] fit in before the table scrolls: for a
  /// caller choosing which columns to show (the dashboard's Recent
  /// Reports, 2026-12-01).
  static double minWidthOf<T>(
    List<AppTableColumn<T>> columns, {
    EdgeInsets rowPadding = const EdgeInsets.symmetric(horizontal: 24),
  }) =>
      rowPadding.horizontal +
      columns.fold<double>(
        0,
        (sum, column) => sum + (column.width ?? minFlexibleWidth * column.flex),
      );

  @override
  Widget build(BuildContext context) {
    final table = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(),
        for (var i = 0; i < rows.length; i++)
          _row(rows[i], isFirst: i == 0, isStriped: i.isOdd),
      ],
    );
    return scrollable
        ? ScrollWhenNarrow(minWidth: _minWidth, child: table)
        : table;
  }

  Widget _header() => Container(
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
    ),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xlSm,
      vertical: 18,
    ),
    child: Row(
      children: [
        if (selection case final selection?) _selectAll(selection),
        for (final column in columns)
          _sized(
            column,
            Align(alignment: column.alignment, child: _headerCell(column)),
          ),
      ],
    ),
  );

  Widget _headerCell(AppTableColumn<T> column) {
    final label = Text(column.label.toUpperCase(), style: AppType.caps);
    final key = column.sortKey;
    final sort = onSort;
    if (key == null || sort == null) return label;
    final active = key == sortKey;
    final direction = ascending ? 'ascending' : 'descending';
    return Semantics(
      button: true,
      label:
          'Sort by ${column.label}'
          '${active ? ', sorted $direction' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => sort(key),
        borderRadius: AppRadius.small,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: label),
              const SizedBox(width: 4),
              Icon(
                active
                    ? (ascending
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded)
                    : Icons.unfold_more_rounded,
                size: 14,
                color: active ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectAll(AppTableSelection<T> selection) {
    final selectable = rows.where(selection.canSelect).toList();
    final ticked = selectable
        .where((row) => selection.selected.contains(selection.keyOf(row)))
        .length;
    final value = ticked == 0
        ? false
        : ticked == selectable.length
        ? true
        : null;
    return SizedBox(
      width: _checkboxWidth,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Checkbox(
          tristate: true,
          value: value,
          semanticLabel: 'Select every row on this page that can be selected',
          onChanged: selectable.isEmpty
              ? null
              : (_) {
                  final keys = {...selection.selected};
                  final pageKeys = selectable.map(selection.keyOf);
                  if (value == true) {
                    keys.removeAll(pageKeys);
                  } else {
                    keys.addAll(pageKeys);
                  }
                  selection.onChanged(keys);
                },
        ),
      ),
    );
  }

  Widget _checkbox(AppTableSelection<T> selection, T row) {
    final key = selection.keyOf(row);
    final allowed = selection.canSelect(row);
    final box = Checkbox(
      value: selection.selected.contains(key),
      semanticLabel: rowLabel == null
          ? 'Select row'
          : 'Select ${rowLabel!(row)}',
      onChanged: allowed
          ? (ticked) {
              final keys = {...selection.selected};
              ticked == true ? keys.add(key) : keys.remove(key);
              selection.onChanged(keys);
            }
          : null,
    );
    final reason = allowed ? null : selection.reasonUnselectable?.call(row);
    return SizedBox(
      width: _checkboxWidth,
      child: Align(
        alignment: Alignment.centerLeft,
        child: reason == null ? box : Tooltip(message: reason, child: box),
      ),
    );
  }

  Widget _row(T row, {required bool isFirst, required bool isStriped}) {
    final rowSelection = selection;
    final selected =
        rowSelection != null &&
        rowSelection.selected.contains(rowSelection.keyOf(row));
    final content = Container(
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.08)
            : isStriped
            ? AppColors.tableStripe
            : AppColors.surface,
        border: isFirst
            ? null
            : Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      padding: rowPadding,
      child: Row(
        children: [
          if (selection case final selection?) _checkbox(selection, row),
          for (final column in columns)
            _sized(
              column,
              Align(alignment: column.alignment, child: column.cell(row)),
            ),
        ],
      ),
    );
    final tap = onRowTap;
    if (tap == null) return content;
    return Semantics(
      button: true,
      label: rowLabel?.call(row),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => tap(row),
          mouseCursor: SystemMouseCursors.click,
          hoverColor: AppColors.primary.withValues(alpha: 0.04),
          child: content,
        ),
      ),
    );
  }

  Widget _sized(AppTableColumn<T> column, Widget child) => column.width != null
      ? SizedBox(width: column.width, child: child)
      : Expanded(flex: column.flex, child: child);
}
