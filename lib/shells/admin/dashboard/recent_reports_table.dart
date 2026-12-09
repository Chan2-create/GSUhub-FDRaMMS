import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../features/damage_reports/data/models/damage_report.dart';
import '../../../features/dashboard/presentation/dashboard_providers.dart'
    show categoryLabel;
import 'dashboard_row.dart';
import 'status_chip.dart';

/// A column of the Recently filed table. Widths in on-screen pixels,
/// divided by the console's scale once, here.
enum ReportColumn {
  report('Report', flex: 3, minWidth: 220),
  location('Location', flex: 2, minWidth: 140),
  reporter('Reporter', flex: 2, minWidth: 120),
  priority('Priority', fixedWidth: 168),
  status('Status', fixedWidth: 136),
  filed('Filed', fixedWidth: 88);

  const ReportColumn(
    this.label, {
    this.flex = 0,
    double minWidth = 0,
    double fixedWidth = 0,
  }) : _min = minWidth / ShellMetrics.consoleScale,
       _fixed = fixedWidth / ShellMetrics.consoleScale;

  final String label;

  /// Its share of the room left; zero for a fixed column.
  final int flex;

  final double _min;
  final double _fixed;

  /// The least it needs.
  double get needs => flex == 0 ? _fixed : _min;
}

/// The latest reports filed in the period (2026-12-04): sentence-case
/// headers, 56px rows, a hairline between them, the whole row opening the
/// report and a chevron at its end on hover and focus. The date never
/// wraps; no monospace ids.
///
/// Where the surface is narrower than every column needs, Reporter goes
/// first, then Location, then Filed. Where even Report, Priority and
/// Status do not fit side by side, a phone, each report is a short card
/// instead: its title and date, its id and category, then its priority
/// and status (2026-12-10), with no header row and nothing cut off.
class RecentReportsTable extends StatelessWidget {
  const RecentReportsTable({
    required this.reports,
    required this.onOpen,
    super.key,
  });

  final List<DamageReport> reports;
  final void Function(DamageReport report) onOpen;

  static const List<ReportColumn> _dropOrder = [
    ReportColumn.reporter,
    ReportColumn.location,
    ReportColumn.filed,
  ];

  /// A row's room outside its columns: the padding and the chevron.
  static const double _rowOverhead =
      DashMetrics.cardPadding * 2 + DashMetrics.chevronRoom / 2;

  /// The width [columns] need.
  static double widthOf(List<ReportColumn> columns) =>
      _rowOverhead +
      columns.fold<double>(0, (sum, c) => sum + c.needs) +
      DashMetrics.columnGap * (columns.length - 1);

  /// Whether [width] is too narrow for any table, so each row stacks.
  static bool stacksAt(double width) =>
      widthOf(const [
        ReportColumn.report,
        ReportColumn.priority,
        ReportColumn.status,
      ]) >
      width;

  /// The columns that fit [width], the least important left out first.
  static List<ReportColumn> columnsFor(double width) {
    var columns = ReportColumn.values.toList();
    for (final drop in _dropOrder) {
      if (widthOf(columns) <= width) break;
      columns = [
        for (final c in columns)
          if (c != drop) c,
      ];
    }
    return columns;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (stacksAt(width)) {
        return DashboardRows(
          rows: [
            for (final report in reports)
              DashboardRow(
                key: ValueKey('recent-${report.id}'),
                height: null,
                semanticLabel: _semanticLabel(report),
                onTap: () => onOpen(report),
                child: _Stacked(report: report),
              ),
          ],
        );
      }
      final columns = columnsFor(width);
      final needs = widthOf(columns);
      final table = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _HeaderRow(columns: columns),
          Divider(height: 1, thickness: 1, color: DashColors.divider),
          DashboardRows(
            rows: [
              for (final report in reports)
                DashboardRow(
                  key: ValueKey('recent-${report.id}'),
                  semanticLabel: _semanticLabel(report),
                  onTap: () => onOpen(report),
                  child: _cells(columns, report),
                ),
            ],
          ),
        ],
      );
      return needs <= width
          ? table
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: needs, child: table),
            );
    },
  );

  static String _semanticLabel(DamageReport report) =>
      '${report.title}, ${statusName(report.status)}, '
      '${report.effectivePriority.title} priority, filed '
      '${_date(report.submittedAt)}. Opens the report.';

  static Widget _cells(List<ReportColumn> columns, DamageReport report) => Row(
    children: [
      for (var i = 0; i < columns.length; i++) ...[
        if (i > 0) const SizedBox(width: DashMetrics.columnGap),
        _sized(columns[i], _cell(columns[i], report)),
      ],
    ],
  );

  static Widget _sized(ReportColumn column, Widget child) => column.flex == 0
      ? SizedBox(
          width: column.needs,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: child,
          ),
        )
      : Expanded(flex: column.flex, child: child);

  static Widget _cell(ReportColumn column, DamageReport report) =>
      switch (column) {
        ReportColumn.report => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              report.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(fontWeight: FontWeight.w500),
            ),
            Text(
              '${DisplayId.report(report.id)} · '
              '${categoryLabel(report.category)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.caption,
            ),
          ],
        ),
        ReportColumn.location => _text(
          report.facilityName ?? report.locationDescription ?? '—',
        ),
        ReportColumn.reporter => _text(report.reporterName),
        ReportColumn.priority => PriorityIndicator(
          level: report.effectivePriority,
          confirmed: report.isPriorityConfirmed,
        ),
        ReportColumn.status => DashboardStatusChip(report.status),
        ReportColumn.filed => Text(
          _date(report.submittedAt),
          maxLines: 1,
          softWrap: false,
          style: DashText.body.copyWith(
            color: AppColors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      };

  static Widget _text(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: DashText.body.copyWith(color: AppColors.textSecondary),
  );

  /// "Dec 4"; "Dec 4, 2025" in another year.
  static String _date(DateTime at) {
    final local = at.toLocal();
    return local.year == clock.now().year
        ? DateFormat('MMM d').format(local)
        : DateFormat('MMM d, y').format(local);
  }
}

/// One report on a phone: title and date, id and category, then priority
/// and status.
class _Stacked extends StatelessWidget {
  const _Stacked({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              report.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: DashMetrics.controlGap),
          Text(
            RecentReportsTable._date(report.submittedAt),
            maxLines: 1,
            softWrap: false,
            style: DashText.caption.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      Text(
        '${DisplayId.report(report.id)} · ${categoryLabel(report.category)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: DashText.caption,
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: DashMetrics.controlGap * 2,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PriorityIndicator(
            level: report.effectivePriority,
            confirmed: report.isPriorityConfirmed,
          ),
          DashboardStatusChip(report.status),
        ],
      ),
    ],
  );
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.columns});

  final List<ReportColumn> columns;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: DashMetrics.tableHeader,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: DashMetrics.cardPadding,
        end: DashMetrics.cardPadding + DashMetrics.chevronRoom / 2,
      ),
      child: Row(
        children: [
          for (var i = 0; i < columns.length; i++) ...[
            if (i > 0) const SizedBox(width: DashMetrics.columnGap),
            RecentReportsTable._sized(
              columns[i],
              Text(
                columns[i].label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.meta.copyWith(color: AppColors.textMuted),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
