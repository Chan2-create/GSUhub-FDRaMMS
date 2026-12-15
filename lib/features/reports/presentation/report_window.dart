import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/service_groups.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../shells/admin/dashboard/period_segmented.dart';
import '../../dashboard/presentation/dashboard_period.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../domain/printable_report.dart';
import 'report_export_menu.dart';
import 'report_providers.dart';

/// Export Report (View report, 2026-12-13, the GSU Administrator's
/// feedback; renamed 2026-12-16): one window for every report. Choose the
/// report when there are several, then the period (Daily to Yearly, or
/// Custom days from the calendar; ‹ › step to the ones before), the
/// service when the report has them (All, Electrical, Aircon maintenance,
/// Plumbing, General services; 2026-12-16), read its
/// figures and table, and Export report, under the X, gives the same as a
/// PDF, an Excel workbook, a Word document or CSV.
///
/// Opens on [period], or this month: the period GSU reports on most.
Future<void> showReportWindow(
  BuildContext context, {
  required List<ReportKind> kinds,
  ReportKind? open,
  DashboardPeriod? period,
}) => showDialog<void>(
  context: context,
  builder: (_) => ReportWindow(
    kinds: kinds,
    open: open ?? kinds.first,
    period: period ?? const DashboardPeriod(DashboardRange.monthly),
  ),
);

class ReportWindow extends ConsumerStatefulWidget {
  const ReportWindow({
    required this.kinds,
    required this.open,
    required this.period,
    super.key,
  });

  final List<ReportKind> kinds;
  final ReportKind open;
  final DashboardPeriod period;

  /// A service's pill, for tests; null for All.
  static Key groupKey(ServiceGroup? group) =>
      ValueKey('report-group-${group?.name ?? 'all'}');

  @override
  ConsumerState<ReportWindow> createState() => _ReportWindowState();
}

class _ReportWindowState extends ConsumerState<ReportWindow> {
  late ReportKind _kind = widget.open;
  late DashboardPeriod _period = _offered(widget.period, widget.open);

  /// The service the report is narrowed to; null for all of them.
  ServiceGroup? _group;

  /// [period] when [kind] offers its kind of period; this month otherwise,
  /// as when Tool usage is opened on a year.
  static DashboardPeriod _offered(DashboardPeriod period, ReportKind kind) =>
      kind.ranges.contains(period.range)
      ? period
      : const DashboardPeriod(DashboardRange.monthly);

  @override
  Widget build(BuildContext context) {
    final provider = _kind.of(_period, _kind.groups.isEmpty ? null : _group);
    final value = ref.watch(provider);
    final report = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final size = MediaQuery.sizeOf(context);
    final periods = Wrap(
      spacing: DashMetrics.controlGroupGap,
      runSpacing: DashMetrics.controlGap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PeriodControl(
          period: _period,
          ranges: _kind.ranges,
          onChanged: (period) => setState(() => _period = period),
          keyPrefix: 'report',
          customHelpText: 'Report on the days between',
        ),
        PeriodWords(
          period: _period,
          onChanged: (period) => setState(() => _period = period),
          keyPrefix: 'report',
          showComparison: false,
        ),
      ],
    );
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(report?.title ?? 'Export Report')),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: math.min(1200, size.width - 96),
        height: math.max(320, math.min(780, size.height - 200)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UnderTheX(
              export: ReportExportMenu(report: report),
              child: widget.kinds.length > 1
                  ? InventoryDeskTabs<ReportKind>(
                      tabs: widget.kinds,
                      selected: _kind,
                      onSelected: (kind) => setState(() {
                        _kind = kind;
                        _period = _offered(_period, kind);
                      }),
                      labelOf: (kind) => kind.label,
                      iconOf: (kind) => kind.icon,
                      dense: true,
                    )
                  : periods,
            ),
            if (widget.kinds.length > 1) ...[
              const SizedBox(height: DashMetrics.controlGap),
              periods,
            ],
            if (_kind.groups.isNotEmpty) ...[
              const SizedBox(height: DashMetrics.controlGap),
              Wrap(
                spacing: DashMetrics.controlGap,
                runSpacing: DashMetrics.controlGap,
                children: [
                  for (final group in [null, ..._kind.groups])
                    InventoryFilterPill(
                      key: ReportWindow.groupKey(group),
                      label: group?.label ?? 'All',
                      selected: _group == group,
                      solid: true,
                      onPressed: () => setState(() => _group = group),
                    ),
                ],
              ),
            ],
            const SizedBox(height: DashMetrics.controlGap),
            Divider(height: 1, thickness: 1, color: DashColors.divider),
            Expanded(
              child:
                  _period.range == DashboardRange.custom &&
                      _period.customDays == null
                  ? Center(
                      child: Text(
                        'Choose Custom again to pick the days.',
                        style: DashText.body,
                      ),
                    )
                  : AsyncValueView<PrintableReport>(
                      value: value,
                      onRetry: () => ref.invalidate(provider),
                      data: (report) => PrintableReportView(report: report),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The window's first row: the report's tabs, or its periods when there is
/// one report, with Export report at the right end, under the X; above
/// them, still at the right, where the window is narrow.
class _UnderTheX extends StatelessWidget {
  const _UnderTheX({required this.export, required this.child});

  final Widget export;
  final Widget child;

  /// The narrowest row the two share.
  static const double _shared = 640;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < _shared
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: Alignment.centerRight, child: export),
              const SizedBox(height: DashMetrics.controlGap),
              child,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: child),
              const SizedBox(width: DashMetrics.controlGroupGap),
              export,
            ],
          ),
  );
}

/// A [PrintableReport] on screen: its figures, its counts, its tables, in
/// the order the PDF prints them.
class PrintableReportView extends StatelessWidget {
  const PrintableReportView({required this.report, super.key});

  final PrintableReport report;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(top: DashMetrics.controlGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          report.periodLabel,
          style: DashText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: DashMetrics.controlGap),
        if (report.figures.isNotEmpty) ...[
          Wrap(
            spacing: DashMetrics.controlGap,
            runSpacing: DashMetrics.controlGap,
            children: [
              for (final figure in report.figures) _Figure(figure: figure),
            ],
          ),
          const SizedBox(height: DashMetrics.controlGroupGap),
        ],
        if (report.breakdowns.isNotEmpty) ...[
          Wrap(
            spacing: DashMetrics.controlGroupGap * 2,
            runSpacing: DashMetrics.controlGroupGap,
            children: [
              for (final breakdown in report.breakdowns)
                SizedBox(width: 260, child: _Breakdown(breakdown: breakdown)),
            ],
          ),
          const SizedBox(height: DashMetrics.controlGroupGap),
        ],
        for (final table in report.tables) ...[
          _Table(table: table),
          const SizedBox(height: DashMetrics.controlGroupGap),
        ],
      ],
    ),
  );
}

class _Figure extends StatelessWidget {
  const _Figure({required this.figure});

  final ReportFigure figure;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 150),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          figure.value,
          style: DashText.sectionTitle.copyWith(color: AppColors.primary),
        ),
        Text(figure.label, style: DashText.caption),
      ],
    ),
  );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.breakdown});

  final ReportBreakdown breakdown;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(breakdown.title, style: DashText.sectionTitle),
      const SizedBox(height: 4),
      if (breakdown.counts.isEmpty)
        Text('None', style: DashText.caption)
      else
        for (final (label, count) in breakdown.counts)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: DashColors.divider)),
            ),
            child: Row(
              children: [
                Expanded(child: Text(label, style: DashText.body)),
                Text(
                  count,
                  style: DashText.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
    ],
  );
}

/// One of the report's tables, its columns as wide as the PDF's, scrolled
/// sideways when the window is narrower, with the scroll bar always drawn:
/// without it the columns past the edge looked cut off (2026-12-16).
class _Table extends StatefulWidget {
  const _Table({required this.table});

  final ReportTable table;

  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  final ScrollController _sideways = ScrollController();

  @override
  void dispose() {
    _sideways.dispose();
    super.dispose();
  }

  /// PDF points to screen pixels.
  static const double _scale = 1.3;

  /// Horizontal padding of a cell, both sides.
  static const double _cellPadding = 16;

  /// How wide column [j] must be to hold its longest word, in its header
  /// or any row, on one line. Measures only the few longest by letters,
  /// in the styles the cells are drawn in.
  static double _longestWord(
    ReportTable table,
    int j, {
    required TextStyle header,
    required TextStyle body,
    required TextScaler scaler,
  }) {
    List<String> longest(Iterable<String> texts) {
      final words = {
        for (final text in texts) ...text.split(RegExp(r'\s+')),
      }.toList()..sort((a, b) => b.length.compareTo(a.length));
      return words.take(4).toList();
    }

    double widest(Iterable<String> words, TextStyle style) {
      var widest = 0.0;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      return widest;
    }

    return math.max(
          widest(longest([table.columns[j].label]), header),
          widest(longest(table.rows.map((row) => row[j])), body),
        ) +
        _cellPadding +
        1;
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    // As the cells' Text draw them: the theme's letter spacing included,
    // so the words are measured at the width they are drawn.
    final inherited = DefaultTextStyle.of(context).style;
    final header = inherited.merge(
      DashText.caption.copyWith(
        color: AppColors.textOnDark,
        fontWeight: FontWeight.w700,
      ),
    );
    final body = inherited.merge(DashText.body);
    Widget cell(String text, ReportColumn column, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(
        text,
        style: style,
        textAlign: column.numeric ? TextAlign.right : TextAlign.left,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(table.heading, style: DashText.sectionTitle),
        const SizedBox(height: 6),
        if (table.rows.isEmpty)
          Text(table.empty, style: DashText.caption)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final scaler = MediaQuery.textScalerOf(context);
              // No column narrower than its longest word, so a word is
              // never broken ("Compl-eted"); a flexible one at least 120.
              final least = [
                for (final (j, column) in table.columns.indexed)
                  math.max(
                    _longestWord(
                      table,
                      j,
                      header: header,
                      body: body,
                      scaler: scaler,
                    ),
                    column.width == null ? 120.0 : column.width! * _scale,
                  ),
              ];
              final width = math.max(
                constraints.maxWidth,
                least.fold<double>(0, (sum, w) => sum + w),
              );
              final overflows = width > constraints.maxWidth + 0.5;
              return Scrollbar(
                controller: _sideways,
                thumbVisibility: overflows,
                child: SingleChildScrollView(
                  controller: _sideways,
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.only(bottom: overflows ? 14 : 0),
                  child: SizedBox(
                    width: width,
                    child: Table(
                      columnWidths: {
                        for (final (i, column) in table.columns.indexed)
                          i: column.width == null
                              ? MaxColumnWidth(
                                  FlexColumnWidth(column.flex),
                                  FixedColumnWidth(least[i]),
                                )
                              : FixedColumnWidth(least[i]),
                      },
                      defaultVerticalAlignment:
                          TableCellVerticalAlignment.middle,
                      border: TableBorder(
                        horizontalInside: BorderSide(color: DashColors.divider),
                        bottom: BorderSide(color: DashColors.divider),
                      ),
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: AppColors.primary),
                          children: [
                            for (final column in table.columns)
                              cell(column.label, column, header),
                          ],
                        ),
                        for (final (i, row) in table.rows.indexed)
                          TableRow(
                            decoration: BoxDecoration(
                              color: i.isOdd ? DashColors.track : null,
                            ),
                            children: [
                              for (final (j, column) in table.columns.indexed)
                                cell(row[j], column, body),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        if (table.note case final note?) ...[
          const SizedBox(height: 4),
          Text(note, style: DashText.caption),
        ],
      ],
    );
  }
}
