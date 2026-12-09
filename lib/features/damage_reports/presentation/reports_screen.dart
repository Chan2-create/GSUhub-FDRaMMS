import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/confirm_delete_dialog.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/photo_thumbnail.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../../core/widgets/row_menu.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/table_pagination.dart';
import '../../classification/domain/duplicate_detector.dart';
import '../../classification/presentation/classification_providers.dart';
import '../../map_view/presentation/report_map_panel.dart';
import '../../work_orders/presentation/work_order_form/work_order_form_export.dart';
import '../data/models/damage_report.dart';
import 'desktop/reports_desktop_header.dart';
import 'desktop/reports_desktop_map.dart';
import 'desktop/reports_desktop_reveal.dart';
import 'desktop/reports_desktop_table.dart';
import 'desktop/reports_desktop_toolbar.dart';
import 'report_columns.dart';
import 'report_providers.dart';
import 'report_review_controller.dart';
import 'stuck_providers.dart';
import 'widgets/report_archive.dart';
import 'widgets/report_filter_bar.dart';
import 'widgets/stuck_badge.dart';

/// Damage report management (Figma node `196:1371`).
///
/// Listed by priority, Critical first, the oldest first within each
/// (2026-11-26, [byPriorityThenOldest]); the campus map below it.
///
/// The shell — sidebar, top bar — comes from 2.A; this is the content
/// area only. Every number and row is read from Firestore; the mockup's
/// 42 / 12 / 4.2h / 08 and its four sample rows appear nowhere here.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.query});

  /// The address's query (2026-12-01): the filters a link or Back asks
  /// for. Null where the screen is shown without a router (tests).
  final Map<String, String>? query;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

/// Keeps the filters and the address in step: the address sets the
/// filters when it changes (a dashboard card's link, Back, a pasted URL),
/// and a filter changed on the page is written into the address without
/// adding a history entry for every click.
class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  @override
  void initState() {
    super.initState();
    _applyQuery();
  }

  @override
  void didUpdateWidget(ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applyQuery();
  }

  void _applyQuery() {
    final query = widget.query;
    if (query == null) return;
    final view = ReportsView.fromQuery(query);
    // After the frame: the providers may not change while it builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(reportsViewProvider.notifier).show(view);
    });
  }

  void _writeQuery(ReportsView view) {
    if (widget.query == null || !mounted) return;
    if (ReportsView.fromQuery(widget.query!) == view) return;
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final target = RoutePaths.adminReportsWith(view.toQuery());
    Router.neglect(context, () => router.go(target));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(reportsViewProvider, (_, view) => _writeQuery(view));
    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: const _ReportsBody(),
    );
  }
}

class _ReportsBody extends StatelessWidget {
  const _ReportsBody();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < Breakpoints.compact) {
        return const _CompactReportsBody();
      }
      return TooltipTheme(
        data: TooltipTheme.of(context).copyWith(
          textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportsDesktopReveal(child: ReportsDesktopHeader()),
            SizedBox(height: 24),
            ReportsDesktopReveal(staggerIndex: 1, child: ReportsDesktopKpis()),
            SizedBox(height: 24),
            ReportsDesktopReveal(
              staggerIndex: 2,
              child: ReportsDesktopToolbar(),
            ),
            SizedBox(height: 16),
            ReportsDesktopReveal(
              staggerIndex: 3,
              child: _ReportsTableCard(desktop: true),
            ),
            SizedBox(height: 32),
            ReportsDesktopReveal(
              staggerIndex: 4,
              child: ReportsDesktopMapPanel(),
            ),
          ],
        ),
      );
    },
  );
}

class _CompactReportsBody extends StatelessWidget {
  const _CompactReportsBody();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Header(),
      SizedBox(height: PageHeader.gapBelow),
      _StatRow(),
      SizedBox(height: 32),
      ReportFilterBar(),
      _ReportsTableCard(),
      SizedBox(height: 32),
      // The campus map, whole: zoomed, panned, a pin opening its report
      // (2026-11-26; until then a still preview leading to Map View).
      ReportMapPanel(),
    ],
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  // No Create report button (2026-12-05): it was always disabled, as
  // reports are filed from the faculty app (manuscript §1.5), and read as a
  // broken action. The subtitle says where reports come from instead.
  Widget build(BuildContext context) => const PageHeader(
    title: 'Damage Reports',
    subtitle:
        'Review and manage the campus facility issues that faculty and '
        'staff report from the mobile app.',
  );
}

class _StatRow extends ConsumerWidget {
  const _StatRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(reportStatsProvider);
    final resolved = stats.value?.fold((data) => data, (_) => null);
    final isLoading = stats.isLoading;
    final hasError = stats.hasError || (stats.value?.isFailure ?? false);

    final cards = <Widget>[
      StatCard(
        label: 'Total open',
        icon: Icons.assignment_outlined,
        value: resolved?.totalOpen,
        accent: AppColors.statAccentTotal,
        definition: 'Reports that are neither completed nor discarded.',
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'High priority',
        icon: Icons.priority_high_rounded,
        value: resolved?.highPriority,
        accent: AppColors.statAccentNeedsReview,
        definition: 'Open reports at high or critical priority.',
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'Average response',
        icon: Icons.timer_outlined,
        valueText: resolved == null
            ? null
            : formatResponseTime(resolved.averageResponse),
        accent: AppColors.statAccentInProgress,
        definition: ReportStats.responseDefinition,
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'Completed today',
        icon: Icons.task_alt_rounded,
        value: resolved?.completedToday,
        accent: AppColors.statAccentCompleted,
        definition: 'Reports whose work order was completed today.',
        isLoading: isLoading,
        // A null count here means the work orders could not be read, which
        // is an error for this card even though the others are fine.
        hasError:
            hasError || (resolved != null && resolved.completedToday == null),
      ),
    ];

    return StatCardGrid(cards: cards);
  }
}

/// The reports ticked for a bulk action (2026-12-01), by id. Emptied
/// whenever the filters, sort or page change, so nothing out of sight is
/// ever acted on.
class _SelectedReports extends Notifier<Set<Object>> {
  @override
  Set<Object> build() {
    ref.listen(reportsViewProvider, (_, _) => state = const {});
    return const {};
  }

  void set(Set<Object> ids) => state = ids;
}

final _selectedReportsProvider =
    NotifierProvider<_SelectedReports, Set<Object>>(_SelectedReports.new);

class _ReportsTableCard extends ConsumerWidget {
  const _ReportsTableCard({this.desktop = false});

  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(reportsViewProvider);
    final controller = ref.read(reportsViewProvider.notifier);
    final page = ref.watch(reportsPageProvider);
    final filtered = ref.watch(filteredReportsProvider);
    final total =
        filtered.value?.fold((reports) => reports.length, (_) => 0) ?? 0;
    final selected = ref.watch(_selectedReportsProvider);

    if (desktop) {
      final hidden = ref.watch(hiddenReportColumnsProvider);
      return ReportsDesktopTableCard(
        page: page,
        totalItems: total,
        view: view,
        hiddenColumns: hidden,
        assignees: ref.watch(reportAssigneesProvider),
        selected: selected,
        onSelectionChanged: ref.read(_selectedReportsProvider.notifier).set,
        onClearSelection: () =>
            ref.read(_selectedReportsProvider.notifier).set(const {}),
        onArchiveSelected: () => _archiveSelectedReports(context, ref),
        onOpen: (report) =>
            context.go(RoutePaths.adminReportDetailFor(report.id)),
        rowActions: (report, onFocusChange) =>
            _RowActions(report, desktop: true, onFocusChange: onFocusChange),
        onSort: controller.sortBy,
        onClearFilters: controller.clearFilters,
        onRetry: () => ref.invalidate(reportsStreamProvider),
        onPageChanged: controller.setPage,
        onPageSizeChanged: controller.setPageSize,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          left: BorderSide(color: AppColors.borderStrong),
          right: BorderSide(color: AppColors.borderStrong),
          bottom: BorderSide(color: AppColors.borderStrong),
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
      ),
      child: Column(
        children: [
          if (selected.isNotEmpty) _BulkBar(count: selected.length),
          AsyncValueView<List<DamageReport>>(
            value: page,
            isEmpty: (reports) => reports.isEmpty,
            emptyMessage: view.archived
                ? 'No archived reports. A closed, merged or rejected report '
                      'can be archived from its row or its page.'
                : view.hasFilters
                ? 'No reports match these filters. Clear a filter to see '
                      'more.'
                : 'No damage reports have been submitted yet. They arrive '
                      'here from the faculty and staff app.',
            onRetry: () => ref.invalidate(reportsStreamProvider),
            data: (reports) => _ReportsTable(reports: reports),
          ),
          if (total > 0)
            TablePagination(
              page: view.page,
              pageSize: view.pageSize,
              totalItems: total,
              itemNoun: total == 1 ? 'report' : 'reports',
              style: TablePaginationStyle.full,
              onPageSizeChanged: controller.setPageSize,
              onPageChanged: controller.setPage,
            ),
        ],
      ),
    );
  }
}

/// "3 selected · Archive selected · Clear" over the table.
class _BulkBar extends ConsumerWidget {
  const _BulkBar({required this.count});

  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    width: double.infinity,
    color: AppColors.statusUnderReviewFill,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Text(
          '$count selected',
          style: AppTextStyles.tableCellStrong.copyWith(
            color: AppColors.statusUnderReviewInk,
          ),
        ),
        FilledButton.icon(
          onPressed: () => _archiveSelectedReports(context, ref),
          icon: const Icon(Icons.archive_outlined, size: 18),
          label: const Text('Archive selected'),
        ),
        TextButton(
          onPressed: () =>
              ref.read(_selectedReportsProvider.notifier).set(const {}),
          child: const Text('Clear selection'),
        ),
      ],
    ),
  );
}

/// Asks first, naming how many, then archives each in turn.
Future<void> _archiveSelectedReports(
  BuildContext context,
  WidgetRef ref,
) async {
  final ids = ref.read(_selectedReportsProvider).cast<String>().toList();
  final controller = ref.read(reportReviewControllerProvider);
  final n = ids.length;
  final done = await showConfirmDeleteDialog(
    context: context,
    title: 'Archive $n report${n == 1 ? '' : 's'}?',
    message:
        'The $n selected report${n == 1 ? ' leaves' : 's leave'} the '
        'Damage Reports list and go${n == 1 ? 'es' : ''} to the archive '
        '(the Archived filter). Nothing is deleted: status, timeline and '
        'audit trail stay, requestors still see their reports, and each '
        'can be restored.',
    doneMessage: 'Archived $n report${n == 1 ? '' : 's'}.',
    confirmLabel: 'Archive $n',
    busyLabel: 'Archiving…',
    onConfirm: () async {
      final refused = <String>[];
      for (final id in ids) {
        final result = await controller.setArchived(id, archived: true);
        if (result.isFailure) refused.add(DisplayId.report(id));
      }
      return refused.isEmpty
          ? const Result.success(null)
          : Result.failure(
              ValidationFailure(
                '${n - refused.length} of $n archived. Not archived: '
                '${refused.join(', ')}. Open each to see why.',
              ),
            );
    },
  );
  if (done) ref.read(_selectedReportsProvider.notifier).set(const {});
}

class _ReportsTable extends ConsumerWidget {
  const _ReportsTable({required this.reports});

  final List<DamageReport> reports;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateFormat = DateFormat('MMM d, y');
    final view = ref.watch(reportsViewProvider);
    final assignees = ref.watch(reportAssigneesProvider);
    // The columns this administrator hid (2026-12-02).
    final hidden = ref.watch(hiddenReportColumnsProvider);
    bool shows(ReportColumn column) => !hidden.contains(column);

    final selection = AppTableSelection<DamageReport>(
      keyOf: (report) => report.id,
      selected: ref.watch(_selectedReportsProvider),
      canSelect: (report) => report.canBeArchived,
      reasonUnselectable: (report) => report.isArchived
          ? 'Already archived.'
          : 'Only a closed, merged or rejected report can be archived.',
      onChanged: ref.read(_selectedReportsProvider.notifier).set,
    );
    void onOpen(DamageReport report) =>
        context.go(RoutePaths.adminReportDetailFor(report.id));
    void onSort(ReportSort sort) =>
        ref.read(reportsViewProvider.notifier).sortBy(sort);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.compact) {
          return _CompactReportsList(
            reports: reports,
            selection: selection,
            selected: ref.watch(_selectedReportsProvider),
            assignees: assignees,
            dateFormat: dateFormat,
            showPhoto: shows(ReportColumn.photo),
            showReporter: shows(ReportColumn.reporter),
            showDamageType: shows(ReportColumn.damageType),
            showLocation: shows(ReportColumn.location),
            showAssignedTo: shows(ReportColumn.assignedTo),
            showPriority: shows(ReportColumn.priority),
            showStatus: shows(ReportColumn.status),
            showSubmitted: shows(ReportColumn.submitted),
            sort: view.sort,
            ascending: view.ascending,
            onOpen: onOpen,
            onSort: onSort,
          );
        }

        return AppDataTable<DamageReport>(
          rows: reports,
          sortKey: view.sort,
          ascending: view.ascending,
          onSort: (key) => onSort(key as ReportSort),
          onRowTap: onOpen,
          rowLabel: (report) => 'report ${DisplayId.report(report.id)}',
          selection: selection,
          columns: [
            AppTableColumn(
              label: 'Report',
              width: 260,
              sortKey: ReportSort.id,
              cell: (report) => _ReportIdentityCell(
                report: report,
                showPhoto: shows(ReportColumn.photo),
                showReporter: shows(ReportColumn.reporter),
              ),
            ),
            if (shows(ReportColumn.damageType))
              AppTableColumn(
                label: 'Damage Type',
                cell: (report) => Text(
                  report.category?.label ?? 'Unclassified',
                  style: AppTextStyles.tableCellStrong,
                ),
              ),
            if (shows(ReportColumn.location))
              AppTableColumn(
                label: 'Location',
                sortKey: ReportSort.location,
                cell: (report) => Text(
                  report.facilityName ?? report.locationDescription ?? '—',
                  style: AppTextStyles.tableCellStrong,
                ),
              ),
            if (shows(ReportColumn.assignedTo))
              AppTableColumn(
                label: 'Assigned To',
                cell: (report) => Text(
                  assignees[report.id] ?? '—',
                  style: AppTextStyles.tableCellStrong,
                ),
              ),
            if (shows(ReportColumn.priority))
              AppTableColumn(
                label: 'Priority',
                width: 130,
                sortKey: ReportSort.priority,
                cell: (report) => _ReportPriorityLabel(
                  level: report.effectivePriority,
                  confirmed: report.isPriorityConfirmed,
                ),
              ),
            if (shows(ReportColumn.status))
              AppTableColumn(
                label: 'Status',
                width: 180,
                sortKey: ReportSort.status,
                cell: (report) => _ReportStatusCell(report: report),
              ),
            if (shows(ReportColumn.submitted))
              AppTableColumn(
                label: 'Date Submitted',
                width: 140,
                sortKey: ReportSort.submitted,
                cell: (report) => Text(
                  dateFormat.format(report.submittedAt.toLocal()),
                  style: AppTextStyles.tableCellStrong,
                ),
              ),
            const AppTableColumn(
              label: 'Actions',
              width: 48,
              alignment: Alignment.centerRight,
              cell: _RowActions.new,
            ),
          ],
        );
      },
    );
  }
}

class _CompactReportsList extends StatelessWidget {
  const _CompactReportsList({
    required this.reports,
    required this.selection,
    required this.selected,
    required this.assignees,
    required this.dateFormat,
    required this.showPhoto,
    required this.showReporter,
    required this.showDamageType,
    required this.showLocation,
    required this.showAssignedTo,
    required this.showPriority,
    required this.showStatus,
    required this.showSubmitted,
    required this.sort,
    required this.ascending,
    required this.onOpen,
    required this.onSort,
  });

  final List<DamageReport> reports;
  final AppTableSelection<DamageReport> selection;
  final Set<Object> selected;
  final Map<String, String> assignees;
  final DateFormat dateFormat;
  final bool showPhoto;
  final bool showReporter;
  final bool showDamageType;
  final bool showLocation;
  final bool showAssignedTo;
  final bool showPriority;
  final bool showStatus;
  final bool showSubmitted;
  final ReportSort sort;
  final bool ascending;
  final ValueChanged<DamageReport> onOpen;
  final ValueChanged<ReportSort> onSort;

  @override
  Widget build(BuildContext context) {
    final selectable = reports.where(selection.canSelect).toList();
    final selectableKeys = selectable.map(selection.keyOf).toSet();
    final selectedCount = selectableKeys.where(selected.contains).length;
    final selectAllValue = selectedCount == 0
        ? false
        : selectedCount == selectableKeys.length
        ? true
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
          child: Row(
            children: [
              if (selectable.isNotEmpty) ...[
                Checkbox(
                  tristate: true,
                  value: selectAllValue,
                  semanticLabel: 'Select all reports that can be archived',
                  onChanged: (_) {
                    final next = {...selected};
                    if (selectAllValue == true) {
                      next.removeAll(selectableKeys);
                    } else {
                      next.addAll(selectableKeys);
                    }
                    selection.onChanged(next);
                  },
                ),
                const Expanded(child: Text('Select eligible reports')),
              ] else
                const Spacer(),
              PopupMenuButton<ReportSort>(
                tooltip: 'Sort reports',
                icon: const Icon(Icons.sort_rounded),
                onSelected: onSort,
                itemBuilder: (context) => [
                  for (final option in ReportSort.values)
                    PopupMenuItem(
                      value: option,
                      child: Row(
                        children: [
                          Expanded(child: Text(_sortLabel(option))),
                          if (sort == option)
                            Icon(
                              ascending
                                  ? Icons.arrow_upward_rounded
                                  : Icons.arrow_downward_rounded,
                              size: 16,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        for (final report in reports)
          _CompactReportCard(
            report: report,
            selection: selection,
            selected: selected.contains(selection.keyOf(report)),
            assignee: assignees[report.id],
            dateFormat: dateFormat,
            showPhoto: showPhoto,
            showReporter: showReporter,
            showDamageType: showDamageType,
            showLocation: showLocation,
            showAssignedTo: showAssignedTo,
            showPriority: showPriority,
            showStatus: showStatus,
            showSubmitted: showSubmitted,
            onOpen: onOpen,
          ),
      ],
    );
  }

  static String _sortLabel(ReportSort sort) => switch (sort) {
    ReportSort.priority => 'Priority',
    ReportSort.id => 'Report ID',
    ReportSort.status => 'Status',
    ReportSort.submitted => 'Date submitted',
    ReportSort.location => 'Location',
  };
}

class _CompactReportCard extends StatelessWidget {
  const _CompactReportCard({
    required this.report,
    required this.selection,
    required this.selected,
    required this.assignee,
    required this.dateFormat,
    required this.showPhoto,
    required this.showReporter,
    required this.showDamageType,
    required this.showLocation,
    required this.showAssignedTo,
    required this.showPriority,
    required this.showStatus,
    required this.showSubmitted,
    required this.onOpen,
  });

  final DamageReport report;
  final AppTableSelection<DamageReport> selection;
  final bool selected;
  final String? assignee;
  final DateFormat dateFormat;
  final bool showPhoto;
  final bool showReporter;
  final bool showDamageType;
  final bool showLocation;
  final bool showAssignedTo;
  final bool showPriority;
  final bool showStatus;
  final bool showSubmitted;
  final ValueChanged<DamageReport> onOpen;

  @override
  Widget build(BuildContext context) {
    final canSelect = selection.canSelect(report);
    final identity = _ReportIdentityCell(
      report: report,
      showPhoto: showPhoto,
      showReporter: showReporter,
    );
    final fields = <Widget>[
      if (showDamageType)
        _CompactReportField(
          label: 'Damage type',
          value: report.category?.label ?? 'Unclassified',
        ),
      if (showLocation)
        _CompactReportField(
          label: 'Location',
          value: report.facilityName ?? report.locationDescription ?? '—',
        ),
      if (showAssignedTo)
        _CompactReportField(label: 'Assigned to', value: assignee ?? '—'),
      if (showPriority)
        _CompactReportField(
          label: 'Priority',
          valueWidget: _ReportPriorityLabel(
            level: report.effectivePriority,
            confirmed: report.isPriorityConfirmed,
          ),
        ),
      if (showStatus)
        _CompactReportField(
          label: 'Status',
          valueWidget: _ReportStatusCell(report: report),
        ),
      if (showSubmitted)
        _CompactReportField(
          label: 'Date submitted',
          value: dateFormat.format(report.submittedAt.toLocal()),
        ),
    ];

    return Semantics(
      button: true,
      label: 'Open report ${DisplayId.report(report.id)}',
      child: Container(
        key: ValueKey('report-card-${report.id}'),
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderSubtle,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => onOpen(report),
            borderRadius: BorderRadius.circular(13),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (canSelect)
                        Checkbox(
                          value: selected,
                          semanticLabel:
                              'Select report ${DisplayId.report(report.id)}',
                          onChanged: (value) {
                            final next = {...selection.selected};
                            value == true
                                ? next.add(selection.keyOf(report))
                                : next.remove(selection.keyOf(report));
                            selection.onChanged(next);
                          },
                        ),
                      Expanded(child: identity),
                      const SizedBox(width: 8),
                      _RowActions(report),
                    ],
                  ),
                  if (fields.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Divider(height: 1, color: AppColors.borderSubtle),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 420 ? 2 : 1;
                        const gap = 12.0;
                        final width =
                            (constraints.maxWidth - gap * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: gap,
                          runSpacing: 12,
                          children: [
                            for (final field in fields)
                              SizedBox(width: width, child: field),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactReportField extends StatelessWidget {
  const _CompactReportField({required this.label, this.value, this.valueWidget})
    : assert(value != null || valueWidget != null);

  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: AppTextStyles.tableCellCaption),
      const SizedBox(height: 4),
      if (valueWidget case final widget?)
        widget
      else
        Text(value!, style: AppTextStyles.tableCellStrong),
    ],
  );
}

class _ReportIdentityCell extends StatelessWidget {
  const _ReportIdentityCell({
    required this.report,
    required this.showPhoto,
    required this.showReporter,
  });

  final DamageReport report;
  final bool showPhoto;
  final bool showReporter;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (showPhoto) ...[_PhotoCell(report: report), const SizedBox(width: 12)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showReporter)
              Text(
                report.reporterName,
                style: AppTextStyles.tableCellStrong,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            _ReportIdCell(report: report),
          ],
        ),
      ),
    ],
  );
}

/// The report's first photo, or a mark that it has none (2026-12-02).
class _PhotoCell extends StatelessWidget {
  const _PhotoCell({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final url = report.photoUrls.firstOrNull;
    if (url == null) {
      return Tooltip(
        message: 'No photo attached',
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 18,
            color: AppColors.textFaint,
            semanticLabel: 'No photo',
          ),
        ),
      );
    }
    return PhotoThumbnail(
      url: url,
      width: 44,
      height: 44,
      semanticLabel: 'Photo of report ${DisplayId.report(report.id)}',
    );
  }
}

class _ReportStatusCell extends ConsumerWidget {
  const _ReportStatusCell({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stuck = ref.watch(stuckReportsProvider)[report.id];
    final status = StatusChip.report(report.status, subtle: true);
    if (stuck == null) return status;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        status,
        Tooltip(
          message: stuck.describe(ref.watch(stuckLimitsProvider)),
          child: const StuckBadge(),
        ),
      ],
    );
  }
}

class _ReportPriorityLabel extends StatelessWidget {
  const _ReportPriorityLabel({required this.level, required this.confirmed});

  final PriorityLevel level;
  final bool confirmed;

  Color get _ink => switch (level) {
    PriorityLevel.low => AppColors.priorityLowForeground,
    PriorityLevel.medium => AppColors.priorityMediumForeground,
    PriorityLevel.high => AppColors.statusWorkingInk,
    PriorityLevel.critical =>
      AppColors.brightness == Brightness.dark
          ? AppColors.statusRejectedInk
          : AppColors.priorityCriticalBackground,
  };

  @override
  Widget build(BuildContext context) {
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: _ink, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          '${level.label}${confirmed ? '' : '*'}',
          style: AppTextStyles.priorityChip.copyWith(color: _ink),
        ),
      ],
    );

    return confirmed
        ? label
        : Tooltip(message: PriorityChip.unconfirmedTooltip, child: label);
  }
}

/// The report's number, with a mark when the duplicate rules flag it
/// (Objective 4.C) — so a duplicate is noticed in the table, not only on
/// its page.
class _ReportIdCell extends ConsumerWidget {
  const _ReportIdCell({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = switch (ref.watch(duplicateFlagsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <String, List<DuplicateCandidate>>{},
    };
    final candidates = flags[report.id] ?? const <DuplicateCandidate>[];

    return Row(
      children: [
        Flexible(
          child: Text(
            DisplayId.report(report.id),
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.monoIdentifier.copyWith(
              color: AppColors.primary,
            ),
          ),
        ),
        if (candidates.isNotEmpty) ...[
          const SizedBox(width: 6),
          Tooltip(
            message:
                'Possible duplicate of '
                '${candidates.map((c) => DisplayId.report(c.report.id)).join(', ')}',
            child: Semantics(
              label: 'Possible duplicate',
              child: Icon(
                Icons.content_copy_outlined,
                size: 16,
                color: AppColors.duplicateFlag,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The row opens on tap; this menu contains only secondary actions.
///
/// The design (`196:1371`) drew View and four icons here: assign, edit,
/// merge and delete. The row now opens on tap. Edit and merge were never
/// functions of the console, and reports are archived, never deleted. The
/// menu contains Assign or schedule where that step comes next, and Archive
/// or Unarchive, each asking first. A status changes only on the report page.
class _RowActions extends StatelessWidget {
  const _RowActions(this.report, {this.desktop = false, this.onFocusChange});

  final DamageReport report;
  final bool desktop;
  final ValueChanged<bool>? onFocusChange;

  @override
  Widget build(BuildContext context) =>
      _RowMenu(report, desktop: desktop, onFocusChange: onFocusChange);
}

enum _RowAction { assign, export, archive }

class _RowMenu extends ConsumerWidget {
  const _RowMenu(this.report, {this.desktop = false, this.onFocusChange});

  final DamageReport report;
  final bool desktop;
  final ValueChanged<bool>? onFocusChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (desktop) {
      return ReportsDesktopRowMenu(
        report: report,
        onAssign: () =>
            context.go(RoutePaths.adminReportAssignmentFor(report.id)),
        onExport: () => exportWorkOrderForm(context, ref, report),
        onArchive: () {
          confirmReportArchive(context, report);
        },
        onFocusChange: onFocusChange ?? (_) {},
      );
    }

    final archivable = report.isArchived || report.canBeArchived;
    return RowMenuButton<_RowAction>(
      tooltip: 'Actions for ${DisplayId.report(report.id)}',
      onSelected: (action) => switch (action) {
        _RowAction.assign => context.go(
          RoutePaths.adminReportAssignmentFor(report.id),
        ),
        _RowAction.export => exportWorkOrderForm(context, ref, report),
        _RowAction.archive => confirmReportArchive(context, report),
      },
      items: [
        // Approved with no work order: assigning, or scheduling when
        // nobody is free, is the next step, on the report page.
        if (report.awaitsAssignment)
          const PopupMenuItem(
            value: _RowAction.assign,
            child: RowMenuEntry('Assign or schedule'),
          ),
        // GSU's paper Work Order Form, filled (2026-12-09).
        const PopupMenuItem(
          value: _RowAction.export,
          child: RowMenuEntry('Export work order'),
        ),
        PopupMenuItem(
          value: _RowAction.archive,
          // Always pressable (2026-12-09): a report not yet finished says
          // why it can't be archived, and what to do first.
          child: RowMenuEntry(
            report.isArchived ? 'Unarchive' : 'Archive',
            reason: archivable
                ? null
                : 'Only a closed, merged or rejected report can be archived.',
          ),
        ),
      ],
    );
  }
}
