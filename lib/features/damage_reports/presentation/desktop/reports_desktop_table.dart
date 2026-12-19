import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/photo_thumbnail.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../classification/domain/duplicate_detector.dart';
import '../../../classification/presentation/classification_providers.dart';
import '../../data/models/damage_report.dart';
import '../report_columns.dart';
import '../report_providers.dart';
import '../stuck_providers.dart';
import '../widgets/report_archive.dart';
import 'reports_desktop_tokens.dart';

typedef ReportsDesktopActionBuilder = Widget Function(
  DamageReport report,
  ValueChanged<bool> onFocusChange,
);

class ReportsDesktopTableCard extends ConsumerStatefulWidget {
  const ReportsDesktopTableCard({
    required this.page,
    required this.totalItems,
    required this.view,
    required this.hiddenColumns,
    required this.assignees,
    required this.selected,
    required this.onSelectionChanged,
    required this.onClearSelection,
    required this.onArchiveSelected,
    required this.onOpen,
    required this.rowActions,
    required this.onSort,
    required this.onClearFilters,
    required this.onRetry,
    required this.onPageChanged,
    required this.onPageSizeChanged,
    super.key,
  });

  final AsyncValue<Result<List<DamageReport>>> page;
  final int totalItems;
  final ReportsView view;
  final Set<ReportColumn> hiddenColumns;
  final Map<String, String> assignees;
  final Set<Object> selected;
  final ValueChanged<Set<Object>> onSelectionChanged;
  final VoidCallback onClearSelection;
  final VoidCallback onArchiveSelected;
  final ValueChanged<DamageReport> onOpen;
  final ReportsDesktopActionBuilder rowActions;
  final ValueChanged<ReportSort> onSort;
  final VoidCallback onClearFilters;
  final VoidCallback onRetry;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;

  @override
  ConsumerState<ReportsDesktopTableCard> createState() =>
      _ReportsDesktopTableCardState();
}

class _ReportsDesktopTableCardState
    extends ConsumerState<ReportsDesktopTableCard> {
  final ScrollController _headerHorizontal = ScrollController();
  final ScrollController _bodyHorizontal = ScrollController();
  final ScrollController _bodyVertical = ScrollController();
  bool _syncingHorizontal = false;

  @override
  void initState() {
    super.initState();
    _headerHorizontal.addListener(_syncHeaderToBody);
    _bodyHorizontal.addListener(_syncBodyToHeader);
  }

  @override
  void dispose() {
    _headerHorizontal
      ..removeListener(_syncHeaderToBody)
      ..dispose();
    _bodyHorizontal
      ..removeListener(_syncBodyToHeader)
      ..dispose();
    _bodyVertical.dispose();
    super.dispose();
  }

  void _syncHeaderToBody() =>
      _syncHorizontal(_headerHorizontal, _bodyHorizontal);

  void _syncBodyToHeader() =>
      _syncHorizontal(_bodyHorizontal, _headerHorizontal);

  void _syncHorizontal(ScrollController source, ScrollController target) {
    if (_syncingHorizontal || !source.hasClients || !target.hasClients) return;
    final offset = source.offset.clamp(
      target.position.minScrollExtent,
      target.position.maxScrollExtent,
    );
    if (offset == target.offset) return;
    _syncingHorizontal = true;
    target.jumpTo(offset);
    _syncingHorizontal = false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = _ReportColumnWidths.from(
        availableWidth: constraints.maxWidth,
        hidden: widget.hiddenColumns,
      );
      final body = _bodyFor(context, columns);

      return DecoratedBox(
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(DashMetrics.panelRadius),
          boxShadow: DashShadows.rest,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DashMetrics.panelRadius),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(columns),
                  SizedBox(height: body.height, child: body.child),
                  if (widget.totalItems > 0) _pagination(),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: widget.totalItems > 0
                    ? ReportsDeskMetrics.tableFooterHeight +
                          ReportsDeskMetrics.tableCellPadding
                    : ReportsDeskMetrics.tableCellPadding,
                child: _bulkBar(context),
              ),
            ],
          ),
        ),
      );
    },
  );

  ({double height, Widget child}) _bodyFor(
    BuildContext context,
    _ReportColumnWidths columns,
  ) {
    final page = widget.page;
    if (page.isLoading) {
      const skeletonRows = 5;
      return (
        height: skeletonRows * ReportsDeskMetrics.tableRowHeight,
        child: _scrollingRows(columns, _skeletonRows(columns, skeletonRows)),
      );
    }

    if (page.hasError) {
      final error = page.error;
      return (
        height: ReportsDeskMetrics.tableStateHeight,
        child: _stateBody(
          columns,
          icon: ShellIcons.cancelled,
          message: error is Failure
              ? error.message
              : UnknownFailure.defaultMessage,
          action: _retryButton(),
        ),
      );
    }

    return switch (page.value) {
      Success<List<DamageReport>>(:final value) when value.isNotEmpty =>
        _rowsBody(columns, value),
      Success<List<DamageReport>>() => (
        height: ReportsDeskMetrics.tableStateHeight,
        child: _emptyState(columns),
      ),
      Error<List<DamageReport>>(:final failure) => (
        height: ReportsDeskMetrics.tableStateHeight,
        child: _stateBody(
          columns,
          icon: ShellIcons.cancelled,
          message: failure.message,
          action: _retryButton(),
        ),
      ),
      null => (
        height: 5 * ReportsDeskMetrics.tableRowHeight,
        child: _scrollingRows(columns, _skeletonRows(columns, 5)),
      ),
    };
  }

  ({double height, Widget child}) _rowsBody(
    _ReportColumnWidths columns,
    List<DamageReport> reports,
  ) {
    final height = math.min(
      reports.length * ReportsDeskMetrics.tableRowHeight,
      ReportsDeskMetrics.tableBodyMaxHeight,
    );
    return (
      height: height,
      child: _scrollingRows(
        columns,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final report in reports)
              _ReportDataRow(
                report: report,
                columns: columns,
                assignees: widget.assignees,
                selected: widget.selected.contains(report.id),
                onSelectionChanged: (selected) {
                  final next = {...widget.selected};
                  selected ? next.add(report.id) : next.remove(report.id);
                  widget.onSelectionChanged(next);
                },
                onOpen: () => widget.onOpen(report),
                rowActions: widget.rowActions,
              ),
          ],
        ),
      ),
    );
  }

  Widget _scrollingRows(_ReportColumnWidths columns, Widget rows) => Scrollbar(
    controller: _bodyVertical,
    notificationPredicate: (notification) =>
        notification.metrics.axis == Axis.vertical,
    child: SingleChildScrollView(
      controller: _bodyVertical,
      child: Scrollbar(
        controller: _bodyHorizontal,
        notificationPredicate: (notification) =>
            notification.metrics.axis == Axis.horizontal,
        child: SingleChildScrollView(
          controller: _bodyHorizontal,
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: columns.tableWidth, child: rows),
        ),
      ),
    ),
  );

  Widget _header(_ReportColumnWidths columns) {
    final view = widget.view;
    final labels = <Widget>[
      _headerCheckbox(columns),
      _headerCell('Report', columns.report, sortKey: ReportSort.id, view: view),
      if (columns.showDamageType)
        _headerCell('Damage type', columns.damageType, view: view),
      if (columns.showLocation)
        _headerCell(
          'Location',
          columns.location,
          sortKey: ReportSort.location,
          view: view,
        ),
      if (columns.showAssigned)
        _headerCell('Assigned to', columns.assigned, view: view),
      if (columns.showPriority)
        _headerCell(
          'Priority',
          columns.priority,
          sortKey: ReportSort.priority,
          view: view,
        ),
      if (columns.showStatus)
        _headerCell(
          'Status',
          columns.status,
          sortKey: ReportSort.status,
          view: view,
        ),
      if (columns.showDate)
        _headerCell(
          'Date submitted',
          columns.date,
          shown: columns.narrowed ? 'Submitted' : null,
          sortKey: ReportSort.submitted,
          view: view,
        ),
      _headerCell(
        'Actions',
        columns.actions,
        shown: columns.narrowed ? '' : null,
        view: view,
      ),
    ];

    return Container(
      height: ReportsDeskMetrics.tableHeaderHeight,
      decoration: BoxDecoration(
        color: ReportsDeskColors.headerFill,
        border: Border(bottom: BorderSide(color: ReportsDeskColors.divider)),
      ),
      child: SingleChildScrollView(
        controller: _headerHorizontal,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: columns.tableWidth,
          child: Row(children: labels),
        ),
      ),
    );
  }

  Widget _headerCheckbox(_ReportColumnWidths columns) {
    final selectable = switch (widget.page.value) {
      Success<List<DamageReport>>(:final value) =>
        value.where((report) => report.canBeArchived).toList(),
      _ => const <DamageReport>[],
    };
    final selectedCount = selectable
        .where((report) => widget.selected.contains(report.id))
        .length;
    final value = selectedCount == 0
        ? false
        : selectedCount == selectable.length
        ? true
        : null;

    return SizedBox(
      width: columns.selection,
      child: Center(
        child: _SelectionCheckbox(
          label: 'Select all reports on this page that can be archived',
          value: value,
          onChanged: selectable.isEmpty
              ? null
              : (_) {
                  final next = {...widget.selected};
                  final keys = selectable.map((report) => report.id);
                  if (value == true) {
                    next.removeAll(keys);
                  } else {
                    next.addAll(keys);
                  }
                  widget.onSelectionChanged(next);
                },
        ),
      ),
    );
  }

  /// [shown] is the shorter heading a narrowed column shows in place of
  /// [label], which screen readers still get.
  Widget _headerCell(
    String label,
    double width, {
    required ReportsView view,
    String? shown,
    ReportSort? sortKey,
  }) {
    final sort = sortKey;
    final canSort = sort != null;
    final active = sort == view.sort;
    final text = Text(
      shown ?? label,
      semanticsLabel: label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashText.caption.copyWith(
        color: DashColors.toneInk(DashTone.ended),
        fontWeight: FontWeight.w600,
        fontSize: 13 / ShellMetrics.consoleScale,
      ),
    );
    final content = canSort
        ? Semantics(
            button: true,
            label:
                'Sort by $label'
                '${active ? ', sorted ${view.ascending ? 'ascending' : 'descending'}' : ''}',
            child: InkWell(
              onTap: () => widget.onSort(sort),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  if (active) ...[
                    const SizedBox(width: 4),
                    ShellIcon(
                      view.ascending
                          ? ShellIcons.arrowUp
                          : ShellIcons.arrowDown,
                      size: 14,
                      color: DashColors.focusRing,
                    ),
                  ],
                ],
              ),
            ),
          )
        : text;

    return SizedBox(
      width: width,
      height: ReportsDeskMetrics.tableHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ReportsDeskMetrics.tableCellPadding,
        ),
        child: Align(alignment: Alignment.centerLeft, child: content),
      ),
    );
  }

  Widget _skeletonRows(_ReportColumnWidths columns, int count) => Skeleton(
    child: Column(
      children: [
        for (var index = 0; index < count; index++)
          Container(
            height: ReportsDeskMetrics.tableRowHeight,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ReportsDeskColors.divider),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: columns.selection,
                  child: const Center(
                    child: SkeletonBox(
                      width: 18,
                      height: 18,
                      radius: ReportsDeskMetrics.menuRadius,
                    ),
                  ),
                ),
                SizedBox(
                  width: columns.report,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ReportsDeskMetrics.tableCellPadding,
                    ),
                    child: Row(
                      children: [
                        SkeletonBox(
                          width: columns.showPhoto
                              ? ReportsDeskMetrics.thumbnailSize
                              : 0,
                          height: ReportsDeskMetrics.thumbnailSize,
                          radius: 8,
                        ),
                        if (columns.showPhoto) const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonLine(widthFactor: 0.72, height: 14),
                              SizedBox(height: 8),
                              SkeletonLine(widthFactor: 0.5, height: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final width in columns.remainingWidths)
                  SizedBox(
                    width: width,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: ReportsDeskMetrics.tableCellPadding,
                      ),
                      child: SkeletonLine(widthFactor: 0.68, height: 14),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _emptyState(_ReportColumnWidths columns) {
    final view = widget.view;
    final message = view.archived
        ? 'No archived reports'
        : view.hasFilters
        ? 'No reports match these filters'
        : 'No damage reports yet';

    return _stateBody(
      columns,
      icon: ShellIcons.noResults,
      message: message,
      action: view.hasFilters
          ? TextButton(
              onPressed: widget.onClearFilters,
              style: ButtonStyle(
                foregroundColor: WidgetStatePropertyAll(DashColors.focusRing),
                minimumSize: const WidgetStatePropertyAll(
                  Size(0, ReportsDeskMetrics.toolbarHeight),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ReportsDeskMetrics.controlRadius,
                    ),
                  ),
                ),
              ),
              child: const Text('Clear filters'),
            )
          : null,
    );
  }

  Widget _stateBody(
    _ReportColumnWidths columns, {
    required String icon,
    required String message,
    required Widget? action,
  }) => SizedBox(
    width: columns.tableWidth,
    height: ReportsDeskMetrics.tableStateHeight,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShellIcon(
            icon,
            size: 24,
            color: DashColors.toneInk(
              icon == ShellIcons.cancelled ? DashTone.danger : DashTone.ended,
            ),
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: DashText.body),
          if (action != null) ...[const SizedBox(height: 8), action],
        ],
      ),
    ),
  );

  Widget _retryButton() => OutlinedButton(
    onPressed: widget.onRetry,
    style: reportsDeskToolbarButtonStyle(),
    child: const Text('Try again'),
  );

  Widget _pagination() {
    final view = widget.view;
    final start = view.page * view.pageSize + 1;
    final end = math.min((view.page + 1) * view.pageSize, widget.totalItems);
    final canGoBack = view.page > 0;
    final canGoForward = end < widget.totalItems;

    return Container(
      height: ReportsDeskMetrics.tableFooterHeight,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: ReportsDeskColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: ReportsDeskMetrics.tableCellPadding,
      ),
      child: Row(
        children: [
          Text(
            '$start-$end of ${widget.totalItems}',
            style: DashText.caption.copyWith(
              color: DashColors.toneInk(DashTone.ended),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          Text('Rows per page', style: DashText.caption),
          const SizedBox(width: 8),
          _RowsPerPageMenu(
            value: view.pageSize,
            onChanged: widget.onPageSizeChanged,
          ),
          const SizedBox(width: 12),
          _PaginationIconButton(
            tooltip: 'Previous page',
            icon: ShellIcons.chevronLeft,
            onPressed: canGoBack
                ? () => widget.onPageChanged(view.page - 1)
                : null,
          ),
          const SizedBox(width: 8),
          _PaginationIconButton(
            tooltip: 'Next page',
            icon: ShellIcons.arrowRight,
            onPressed: canGoForward
                ? () => widget.onPageChanged(view.page + 1)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _bulkBar(BuildContext context) {
    final visible = widget.selected.isNotEmpty;
    final duration = motionDuration(context, const Duration(milliseconds: 200));
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: duration,
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 0.14),
        child: AnimatedOpacity(
          duration: duration,
          curve: Curves.easeOutCubic,
          opacity: visible ? 1 : 0,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 620),
              decoration: BoxDecoration(
                color: DashColors.surface,
                border: Border.all(color: ReportsDeskColors.border),
                borderRadius: BorderRadius.circular(
                  ReportsDeskMetrics.controlRadius,
                ),
                boxShadow: DashShadows.overlay,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: '${widget.selected.length} reports selected',
                    child: Text(
                      '${widget.selected.length} selected',
                      style: DashText.button,
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onArchiveSelected,
                    style: _quietActionStyle,
                    child: const Text('Archive selected'),
                  ),
                  TextButton(
                    onPressed: widget.onClearSelection,
                    style: _quietActionStyle,
                    child: const Text('Clear selection'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

ButtonStyle get _quietActionStyle => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(0, ReportsDeskMetrics.toolbarHeight),
  ),
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
  foregroundColor: WidgetStatePropertyAll(DashColors.focusRing),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.all(
        Radius.circular(ReportsDeskMetrics.controlRadius),
      ),
    ),
  ),
  textStyle: WidgetStatePropertyAll(DashText.button),
);

class _ReportColumnWidths {
  const _ReportColumnWidths({
    required this.tableWidth,
    required this.narrowed,
    required this.selection,
    required this.report,
    required this.damageType,
    required this.showDamageType,
    required this.showLocation,
    required this.location,
    required this.showAssigned,
    required this.assigned,
    required this.priority,
    required this.showPriority,
    required this.status,
    required this.showStatus,
    required this.date,
    required this.showDate,
    required this.actions,
    required this.showPhoto,
    required this.showReporter,
  });

  factory _ReportColumnWidths.from({
    required double availableWidth,
    required Set<ReportColumn> hidden,
  }) {
    final showDamageType = !hidden.contains(ReportColumn.damageType);
    final showLocation =
        availableWidth >= 1360 && !hidden.contains(ReportColumn.location);
    final showAssigned =
        availableWidth >= 1150 && !hidden.contains(ReportColumn.assignedTo);
    final showPriority = !hidden.contains(ReportColumn.priority);
    final showStatus = !hidden.contains(ReportColumn.status);
    final showDate = !hidden.contains(ReportColumn.submitted);
    final showPhoto = !hidden.contains(ReportColumn.photo);
    final showReporter = !hidden.contains(ReportColumn.reporter);
    const selection = ReportsDeskMetrics.selectionColumnWidth;

    // Every column but the report's, at its full width and at its
    // narrowest. On a laptop these give first, together, and the report's
    // own only after them, so the row and its ⋮ fit the page
    // (2026-12-16); a table still too wide after that scrolls sideways.
    double columns({required bool tight}) =>
        selection +
        (showDamageType
            ? tight
                  ? ReportsDeskMetrics.damageTypeColumnTightWidth
                  : ReportsDeskMetrics.damageTypeColumnWidth
            : 0) +
        (showLocation
            ? tight
                  ? ReportsDeskMetrics.locationColumnTightWidth
                  : ReportsDeskMetrics.locationColumnWidth
            : 0) +
        (showAssigned
            ? tight
                  ? ReportsDeskMetrics.assignedColumnTightWidth
                  : ReportsDeskMetrics.assignedColumnWidth
            : 0) +
        (showPriority
            ? tight
                  ? ReportsDeskMetrics.priorityColumnTightWidth
                  : ReportsDeskMetrics.priorityColumnWidth
            : 0) +
        (showStatus
            ? tight
                  ? ReportsDeskMetrics.statusColumnTightWidth
                  : ReportsDeskMetrics.statusColumnWidth
            : 0) +
        (showDate
            ? tight
                  ? ReportsDeskMetrics.dateColumnTightWidth
                  : ReportsDeskMetrics.dateColumnWidth
            : 0) +
        (tight
            ? ReportsDeskMetrics.actionsColumnTightWidth
            : ReportsDeskMetrics.actionsColumnWidth);
    final full = columns(tight: false);
    final tight = columns(tight: true);

    /// 0 at the narrowest, 1 at the full widths.
    final give =
        ((availableWidth - ReportsDeskMetrics.reportColumnMinWidth - tight) /
                (full - tight))
            .clamp(0.0, 1.0);
    double between(double tight, double full) => tight + (full - tight) * give;

    final damageType = between(
      ReportsDeskMetrics.damageTypeColumnTightWidth,
      ReportsDeskMetrics.damageTypeColumnWidth,
    );
    final location = between(
      ReportsDeskMetrics.locationColumnTightWidth,
      ReportsDeskMetrics.locationColumnWidth,
    );
    final assigned = between(
      ReportsDeskMetrics.assignedColumnTightWidth,
      ReportsDeskMetrics.assignedColumnWidth,
    );
    final priority = between(
      ReportsDeskMetrics.priorityColumnTightWidth,
      ReportsDeskMetrics.priorityColumnWidth,
    );
    final status = between(
      ReportsDeskMetrics.statusColumnTightWidth,
      ReportsDeskMetrics.statusColumnWidth,
    );
    final date = between(
      ReportsDeskMetrics.dateColumnTightWidth,
      ReportsDeskMetrics.dateColumnWidth,
    );
    final actions = between(
      ReportsDeskMetrics.actionsColumnTightWidth,
      ReportsDeskMetrics.actionsColumnWidth,
    );
    final fixedWidth =
        selection +
        (showDamageType ? damageType : 0) +
        (showLocation ? location : 0) +
        (showAssigned ? assigned : 0) +
        (showPriority ? priority : 0) +
        (showStatus ? status : 0) +
        (showDate ? date : 0) +
        actions;
    final tableWidth = math.max(
      availableWidth,
      tight + ReportsDeskMetrics.reportColumnTightWidth,
    );

    return _ReportColumnWidths(
      tableWidth: tableWidth,
      narrowed: give < 1,
      selection: selection,
      report: tableWidth - fixedWidth,
      damageType: damageType,
      showDamageType: showDamageType,
      showLocation: showLocation,
      location: location,
      showAssigned: showAssigned,
      assigned: assigned,
      priority: priority,
      showPriority: showPriority,
      status: status,
      showStatus: showStatus,
      date: date,
      showDate: showDate,
      actions: actions,
      showPhoto: showPhoto,
      showReporter: showReporter,
    );
  }

  final double tableWidth;

  /// Whether the columns are under their full width, so their headings are
  /// the short ones.
  final bool narrowed;
  final double selection;
  final double report;
  final double damageType;
  final bool showDamageType;
  final bool showLocation;
  final double location;
  final bool showAssigned;
  final double assigned;
  final double priority;
  final bool showPriority;
  final double status;
  final bool showStatus;
  final double date;
  final bool showDate;
  final double actions;
  final bool showPhoto;
  final bool showReporter;

  List<double> get remainingWidths => [
    if (showDamageType) damageType,
    if (showLocation) location,
    if (showAssigned) assigned,
    if (showPriority) priority,
    if (showStatus) status,
    if (showDate) date,
    actions,
  ];
}

class _ReportDataRow extends StatefulWidget {
  const _ReportDataRow({
    required this.report,
    required this.columns,
    required this.assignees,
    required this.selected,
    required this.onSelectionChanged,
    required this.onOpen,
    required this.rowActions,
  });

  final DamageReport report;
  final _ReportColumnWidths columns;
  final Map<String, String> assignees;
  final bool selected;
  final ValueChanged<bool> onSelectionChanged;
  final VoidCallback onOpen;
  final ReportsDesktopActionBuilder rowActions;

  @override
  State<_ReportDataRow> createState() => _ReportDataRowState();
}

class _ReportDataRowState extends State<_ReportDataRow> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final columns = widget.columns;
    const cellPadding = ReportsDeskMetrics.tableCellPadding;
    final canSelect = report.canBeArchived;
    final selectReason = canSelect
        ? null
        : 'Only a closed, merged or rejected report can be archived.';

    final cells = <Widget>[
      SizedBox(
        width: columns.selection,
        child: Center(
          child: _SelectionCheckbox(
            label: 'Select report ${DisplayId.report(report.id)}',
            value: widget.selected,
            message: selectReason,
            onChanged: canSelect
                ? (value) => widget.onSelectionChanged(value == true)
                : null,
          ),
        ),
      ),
      _padded(columns.report, cellPadding, _reportIdentity(report)),
      if (columns.showDamageType)
        _padded(
          columns.damageType,
          cellPadding,
          Text(
            report.category?.label ?? 'Unclassified',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.body,
          ),
        ),
      if (columns.showLocation)
        _padded(
          columns.location,
          cellPadding,
          Text(
            report.facilityName ?? report.locationDescription ?? '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.body,
          ),
        ),
      if (columns.showAssigned)
        _padded(
          columns.assigned,
          cellPadding,
          Text(
            widget.assignees[report.id] ?? '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.body,
          ),
        ),
      if (columns.showPriority)
        _padded(
          columns.priority,
          cellPadding,
          PriorityIndicator(
            level: report.effectivePriority,
            confirmed: report.isPriorityConfirmed,
          ),
        ),
      if (columns.showStatus)
        _padded(columns.status, cellPadding, _StatusCell(report: report)),
      if (columns.showDate)
        _padded(
          columns.date,
          cellPadding,
          Text(
            DateFormat('MMM d, y').format(report.submittedAt.toLocal()),
            maxLines: 1,
            softWrap: false,
            style: DashText.body.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      SizedBox(
        width: columns.actions,
        child: Center(
          child: IgnorePointer(
            ignoring: !_hovered && !_focused,
            child: AnimatedOpacity(
              duration: motionDuration(
                context,
                const Duration(milliseconds: 160),
              ),
              curve: Curves.easeOutCubic,
              opacity: _hovered || _focused ? 1 : 0,
              child: widget.rowActions(report, (focused) {
                if (mounted) setState(() => _focused = focused);
              }),
            ),
          ),
        ),
      ),
    ];

    return Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (mounted) setState(() => _focused = focused);
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Semantics(
          button: true,
          label: 'Open report ${DisplayId.report(report.id)}, ${report.title}',
          child: InkWell(
            onTap: widget.onOpen,
            mouseCursor: SystemMouseCursors.click,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            child: AnimatedContainer(
              duration: motionDuration(
                context,
                const Duration(milliseconds: 160),
              ),
              curve: Curves.easeOutCubic,
              height: ReportsDeskMetrics.tableRowHeight,
              decoration: BoxDecoration(
                color: widget.selected
                    ? ReportsDeskColors.selectedRow
                    : _hovered
                    ? ReportsDeskColors.hoverFill
                    : DashColors.surface,
                border: Border(
                  bottom: BorderSide(color: ReportsDeskColors.divider),
                ),
              ),
              foregroundDecoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: widget.selected
                        ? ReportsDeskColors.selectedAccent
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Row(children: cells),
            ),
          ),
        ),
      ),
    );
  }

  Widget _padded(double width, double padding, Widget child) => SizedBox(
    width: width,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: padding),
      child: child,
    ),
  );

  Widget _reportIdentity(DamageReport report) {
    return Row(
      children: [
        if (widget.columns.showPhoto) ...[
          _ReportThumbnail(report: report),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                report.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    // The number whole; the name takes what is left.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.max(
                          0,
                          constraints.maxWidth -
                              (widget.columns.showReporter ? 32 : 0),
                        ),
                      ),
                      child: _DesktopReportId(report: report),
                    ),
                    if (widget.columns.showReporter)
                      Expanded(
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text('·', style: DashText.caption),
                            ),
                            Expanded(
                              child: Text(
                                report.reporterName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DashText.caption.copyWith(
                                  color: DashColors.toneInk(DashTone.ended),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DesktopReportId extends ConsumerWidget {
  const _DesktopReportId({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = switch (ref.watch(duplicateFlagsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <String, List<DuplicateCandidate>>{},
    };
    final candidates = flags[report.id] ?? const <DuplicateCandidate>[];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            DisplayId.report(report.id),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.caption.copyWith(
              color: DashColors.toneInk(DashTone.ended),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (candidates.isNotEmpty) ...[
          const SizedBox(width: 6),
          Tooltip(
            message:
                'Possible duplicate of '
                '${candidates.map((candidate) => DisplayId.report(candidate.report.id)).join(', ')}',
            child: Semantics(
              label: 'Possible duplicate',
              child: ShellIcon(
                ShellIcons.reports,
                size: 16,
                color: DashColors.toneInk(DashTone.waiting),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ReportThumbnail extends StatelessWidget {
  const _ReportThumbnail({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final url = report.photoUrls.firstOrNull;
    const size = ReportsDeskMetrics.thumbnailSize;
    final radius = BorderRadius.circular(8);
    if (url == null) {
      return Tooltip(
        message: 'No photo attached',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: ReportsDeskColors.inputFill,
            border: Border.all(color: ReportsDeskColors.divider),
            borderRadius: radius,
          ),
          child: Center(
            child: ShellIcon(
              ShellIcons.reports,
              size: 18,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        border: Border.all(color: ReportsDeskColors.divider),
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: PhotoThumbnail(
          url: url,
          width: size - 2,
          height: size - 2,
          semanticLabel: 'Photo of report ${DisplayId.report(report.id)}',
        ),
      ),
    );
  }
}

class _StatusCell extends ConsumerWidget {
  const _StatusCell({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stuck = ref.watch(stuckReportsProvider)[report.id];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: DashboardStatusChip(report.status)),
        if (stuck != null) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: stuck.describe(ref.watch(stuckLimitsProvider)),
            child: Semantics(
              label: 'Report is stuck',
              child: ShellIcon(
                ShellIcons.overdue,
                size: 16,
                color: DashColors.toneInk(DashTone.waiting),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectionCheckbox extends StatefulWidget {
  const _SelectionCheckbox({
    required this.label,
    required this.value,
    required this.onChanged,
    this.message,
  });

  final String label;
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final String? message;

  @override
  State<_SelectionCheckbox> createState() => _SelectionCheckboxState();
}

class _SelectionCheckboxState extends State<_SelectionCheckbox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final checkbox = Focus(
      canRequestFocus: false,
      onFocusChange: (value) => setState(() => _focused = value),
      child: Container(
        width: ReportsDeskMetrics.checkboxHitSize,
        height: ReportsDeskMetrics.checkboxHitSize,
        decoration: _focused && keyboardFocus
            ? BoxDecoration(
                border: Border.all(
                  color: DashColors.focusRing,
                  width: ReportsDeskMetrics.focusWidth,
                ),
                borderRadius: BorderRadius.circular(8),
              )
            : null,
        child: Center(
          child: Checkbox(
            value: widget.value,
            tristate: widget.value == null,
            onChanged: widget.onChanged,
            semanticLabel: widget.label,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            side: BorderSide(color: ReportsDeskColors.border),
            fillColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return DashColors.focusRing;
              }
              return DashColors.surface;
            }),
            checkColor: Colors.white,
          ),
        ),
      ),
    );
    final message = widget.message;
    return message == null
        ? checkbox
        : Tooltip(message: message, child: checkbox);
  }
}

class _RowsPerPageMenu extends StatelessWidget {
  const _RowsPerPageMenu({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    style: barPopoverStyle(),
    menuChildren: [
      for (final size in ReportsView.pageSizes)
        MenuItemButton(
          style: reportsDeskMenuItemStyle(),
          leadingIcon: size == value
              ? ShellIcon(
                  ShellIcons.done,
                  size: 16,
                  color: DashColors.focusRing,
                )
              : const SizedBox(width: 16),
          onPressed: () => onChanged(size),
          child: SizedBox(width: 56, child: Text('$size')),
        ),
    ],
    builder: (context, controller, _) => OutlinedButton(
      onPressed: () =>
          controller.isOpen ? controller.close() : controller.open(),
      style: reportsDeskToolbarButtonStyle(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$value'),
          const SizedBox(width: 6),
          ShellIcon(
            ShellIcons.chevronDown,
            size: 14,
            color: DashColors.toneInk(DashTone.ended),
          ),
        ],
      ),
    ),
  );
}

class _PaginationIconButton extends StatelessWidget {
  const _PaginationIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final String icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: ReportsDeskMetrics.toolbarHeight,
      height: ReportsDeskMetrics.toolbarHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: reportsDeskToolbarButtonStyle(),
        child: ShellIcon(
          icon,
          size: 16,
          color: onPressed == null
              ? DashColors.toneInk(DashTone.ended).withValues(alpha: 0.55)
              : DashColors.toneInk(DashTone.ended),
        ),
      ),
    ),
  );
}

class ReportsDesktopRowMenu extends StatelessWidget {
  const ReportsDesktopRowMenu({
    required this.report,
    required this.onAssign,
    required this.onExport,
    required this.onArchive,
    required this.onFocusChange,
    super.key,
  });

  final DamageReport report;
  final VoidCallback onAssign;

  /// Export work order: GSU's Work Order Form, filled (2026-12-09).
  final VoidCallback onExport;
  final VoidCallback onArchive;
  final ValueChanged<bool> onFocusChange;

  @override
  Widget build(BuildContext context) {
    final label = 'Actions for ${DisplayId.report(report.id)}';
    final canArchive = report.isArchived || report.canBeArchived;

    return MenuAnchor(
      style: barPopoverStyle(),
      menuChildren: [
        if (report.awaitsAssignment)
          MenuItemButton(
            style: reportsDeskMenuItemStyle(),
            leadingIcon: ShellIcon(
              ShellIcons.workOrders,
              size: 16,
              color: DashColors.toneInk(DashTone.ended),
            ),
            onPressed: onAssign,
            child: const SizedBox(
              width: 220,
              child: Text('Assign or schedule'),
            ),
          ),
        MenuItemButton(
          style: reportsDeskMenuItemStyle(),
          leadingIcon: Icon(
            Icons.picture_as_pdf_outlined,
            size: 16,
            color: DashColors.toneInk(DashTone.ended),
          ),
          onPressed: onExport,
          child: const SizedBox(width: 220, child: Text('Export work order')),
        ),
        MenuItemButton(
          style: reportsDeskMenuItemStyle(),
          leadingIcon: ShellIcon(
            report.isArchived ? ShellIcons.inbox : ShellIcons.cancelled,
            size: 16,
            color: canArchive
                ? DashColors.toneInk(
                    report.isArchived ? DashTone.active : DashTone.danger,
                  )
                : DashColors.toneInk(DashTone.ended),
          ),
          // Always pressable (2026-12-09): a report not yet finished says
          // why it can't be archived, and what to do first.
          onPressed: onArchive,
          child: SizedBox(
            width: 220,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.isArchived ? 'Unarchive' : 'Archive'),
                if (!canArchive) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Only a closed, merged or rejected report can be archived.',
                    style: DashText.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
      builder: (context, controller, _) => FocusableActionDetector(
        onShowFocusHighlight: onFocusChange,
        child: Semantics(
          button: true,
          label: label,
          child: IconButton(
            tooltip: label,
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            style: reportsDeskToolbarButtonStyle(selected: controller.isOpen)
                .copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size(
                      ReportsDeskMetrics.toolbarHeight,
                      ReportsDeskMetrics.toolbarHeight,
                    ),
                  ),
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
            icon: ShellIcon(
              ShellIcons.more,
              size: 16,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ),
        ),
      ),
    );
  }
}
