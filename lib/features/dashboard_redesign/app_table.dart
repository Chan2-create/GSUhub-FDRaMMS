import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Which side of its column a cell keeps to. Numbers keep to the end.
enum CellAlign { start, end }

/// One column of an [AppTable]: a share of the width ([flex]) or a fixed
/// [width], never both.
@immutable
class AppTableColumn {
  const AppTableColumn({
    required this.label,
    this.flex = 1,
    this.width,
    this.align = CellAlign.start,
  });

  final String label;
  final int flex;

  /// A fixed width in pixels; when set, [flex] is not used.
  final double? width;
  final CellAlign align;
}

/// One row of an [AppTable]: a cell per column, and the two lines it
/// becomes on a narrow screen.
@immutable
class AppTableRow {
  const AppTableRow({
    required this.cells,
    required this.compactTitle,
    this.compactMeta,
    this.onTap,
  });

  final List<Widget> cells;

  /// The first line in the compact list: what the row is.
  final Widget compactTitle;

  /// The second line: the rest of the row, briefly.
  final Widget? compactMeta;
  final VoidCallback? onTap;
}

/// The dashboard's table, in place of [DataTable]: a 12px muted header
/// over a 1px rule, rows at least 48px high with 1px rules between them, a
/// quiet hover, and every column the same width in every row. Below
/// [DashboardBreakpoints.compact] it becomes a list of two-line rows.
class AppTable extends StatelessWidget {
  const AppTable({
    required this.columns,
    required this.rows,
    required this.emptyText,
    super.key,
  });

  final List<AppTableColumn> columns;
  final List<AppTableRow> rows;

  /// What it says when there are no rows.
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        child: Text(
          emptyText,
          style: text.bodySmall,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (DashboardBreakpoints.isCompact(context)) {
      return _CompactList(rows: rows);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DashboardMetrics.rowPadding,
            vertical: 10,
          ),
          child: _Cells(
            columns: columns,
            cells: [
              for (final column in columns)
                Text(
                  column.label,
                  style: text.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        const Divider(),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(),
          _RowTile(
            onTap: rows[i].onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DashboardMetrics.rowPadding,
                vertical: 8,
              ),
              child: _Cells(columns: columns, cells: rows[i].cells),
            ),
          ),
        ],
      ],
    );
  }
}

/// A row's cells laid out by the columns, so every row lines up.
class _Cells extends StatelessWidget {
  const _Cells({required this.columns, required this.cells});

  final List<AppTableColumn> columns;
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) {
    assert(cells.length == columns.length, 'A cell for every column.');
    return Row(
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          if (i > 0) const SizedBox(width: DashboardMetrics.cellGap),
          _sized(
            columns[i],
            Align(
              alignment: columns[i].align == CellAlign.end
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: cells[i],
            ),
          ),
        ],
      ],
    );
  }

  static Widget _sized(AppTableColumn column, Widget child) {
    final width = column.width;
    return width != null
        ? SizedBox(width: width, child: child)
        : Expanded(flex: column.flex, child: child);
  }
}

/// A row at least 48px high, with the theme's hover when it can be
/// pressed.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: DashboardMetrics.rowMinHeight,
      ),
      child: Align(alignment: AlignmentDirectional.centerStart, child: child),
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        hoverColor: Theme.of(context).hoverColor,
        child: row,
      ),
    );
  }
}

/// The table on a narrow screen: each row two lines, title over meta.
class _CompactList extends StatelessWidget {
  const _CompactList({required this.rows});

  final List<AppTableRow> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const Divider(),
        _RowTile(
          onTap: rows[i].onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DashboardMetrics.rowPadding,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                rows[i].compactTitle,
                if (rows[i].compactMeta != null) ...[
                  const SizedBox(height: 4),
                  rows[i].compactMeta!,
                ],
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

/// Text in a cell: up to two lines, wrapping rather than cut short, and
/// tabular figures for numbers, IDs and dates.
class CellText extends StatelessWidget {
  const CellText(
    this.text, {
    this.numeric = false,
    this.muted = false,
    this.emphasis = false,
    this.maxLines = 2,
    super.key,
  });

  final String text;

  /// Figures that should line up: tabular, and aligned to the end.
  final bool numeric;
  final bool muted;

  /// Medium weight, for what the row is about.
  final bool emphasis;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    var style =
        (muted
            ? textTheme.bodySmall
            : emphasis
            ? textTheme.labelLarge
            : textTheme.bodyMedium) ??
        const TextStyle();
    if (numeric) style = style.tabular;
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      softWrap: true,
      overflow: TextOverflow.ellipsis,
      textAlign: numeric ? TextAlign.end : TextAlign.start,
    );
  }
}
