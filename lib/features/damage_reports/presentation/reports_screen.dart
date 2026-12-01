import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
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
import '../../../core/widgets/themed_svg.dart';
import '../../classification/domain/duplicate_detector.dart';
import '../../classification/presentation/classification_providers.dart';
import '../../map_view/presentation/report_map_panel.dart';
import '../data/models/damage_report.dart';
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
  Widget build(BuildContext context) => PageHeader(
    title: 'Damage Reports',
    subtitle: 'Review and manage all incoming campus facility issues.',
    action: Tooltip(
      // Filing a report is a faculty/staff function (manuscript §1.5);
      // the admin console has no documented path for creating one.
      message:
          'Reports are submitted by faculty and staff from the mobile '
          'app — not from the admin console.',
      child: PageActionButton(
        label: 'Create report',
        icon: SvgPicture.asset(
          colorMapper: themedSvgColors,
          'assets/icons/create_add.svg',
          width: 12,
          height: 12,
          colorFilter: const ColorFilter.mode(
            AppColors.textOnDark,
            BlendMode.srcIn,
          ),
        ),
        onPressed: null,
      ),
    ),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 440
            ? 2
            : 1;
        const gap = 24.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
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
  const _ReportsTableCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(reportsViewProvider);
    final controller = ref.read(reportsViewProvider.notifier);
    final page = ref.watch(reportsPageProvider);
    final filtered = ref.watch(filteredReportsProvider);
    final total =
        filtered.value?.fold((reports) => reports.length, (_) => 0) ?? 0;
    final selected = ref.watch(_selectedReportsProvider);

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
          onPressed: () => _archiveSelected(context, ref),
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

  /// Asks first, naming how many, then archives each in turn.
  Future<void> _archiveSelected(BuildContext context, WidgetRef ref) async {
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

    return AppDataTable<DamageReport>(
      rows: reports,
      sortKey: view.sort,
      ascending: view.ascending,
      onSort: (key) =>
          ref.read(reportsViewProvider.notifier).sortBy(key as ReportSort),
      // The whole row opens the report (2026-12-01).
      onRowTap: (report) =>
          context.go(RoutePaths.adminReportDetailFor(report.id)),
      rowLabel: (report) => 'report ${DisplayId.report(report.id)}',
      selection: AppTableSelection<DamageReport>(
        keyOf: (report) => report.id,
        selected: ref.watch(_selectedReportsProvider),
        canSelect: (report) => report.canBeArchived,
        reasonUnselectable: (report) => report.isArchived
            ? 'Already archived.'
            : 'Only a closed, merged or rejected report can be archived.',
        onChanged: ref.read(_selectedReportsProvider.notifier).set,
      ),
      columns: [
        AppTableColumn(
          label: 'Report ID',
          width: 150,
          sortKey: ReportSort.id,
          cell: (report) => _ReportIdCell(report: report),
        ),
        // The first photo, small (2026-12-02): only the page's rows are
        // drawn, each decoded at its size; pressed, it opens large.
        if (shows(ReportColumn.photo))
          AppTableColumn(
            label: 'Photo',
            width: 76,
            cell: (report) => _PhotoCell(report: report),
          ),
        if (shows(ReportColumn.reporter))
          AppTableColumn(
            label: 'Reporter',
            cell: (report) =>
                Text(report.reporterName, style: AppTextStyles.tableCell),
          ),
        if (shows(ReportColumn.damageType))
          AppTableColumn(
            label: 'Damage Type',
            cell: (report) => Text(
              report.category?.label ?? 'Unclassified',
              style: AppTextStyles.tableCell,
            ),
          ),
        if (shows(ReportColumn.location))
          AppTableColumn(
            label: 'Location',
            sortKey: ReportSort.location,
            cell: (report) => Text(
              report.facilityName ?? report.locationDescription ?? '—',
              style: AppTextStyles.tableCell,
            ),
          ),
        if (shows(ReportColumn.assignedTo))
          AppTableColumn(
            label: 'Assigned To',
            cell: (report) => Text(
              assignees[report.id] ?? '—',
              style: AppTextStyles.tableCell,
            ),
          ),
        if (shows(ReportColumn.priority))
          AppTableColumn(
            label: 'Priority',
            width: 130,
            sortKey: ReportSort.priority,
            cell: (report) => PriorityChip(
              level: report.effectivePriority,
              confirmed: report.isPriorityConfirmed,
            ),
          ),
        if (shows(ReportColumn.status))
          AppTableColumn(
            label: 'Status',
            width: 150,
            sortKey: ReportSort.status,
            cell: (report) => StatusChip.report(report.status),
          ),
        if (shows(ReportColumn.submitted))
          AppTableColumn(
            label: 'Date Submitted',
            width: 140,
            sortKey: ReportSort.submitted,
            cell: (report) => Text(
              dateFormat.format(report.submittedAt.toLocal()),
              style: AppTextStyles.tableCell,
            ),
          ),
        const AppTableColumn(
          label: 'Actions',
          width: 120,
          alignment: Alignment.centerRight,
          cell: _RowActions.new,
        ),
      ],
    );
  }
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
    final stuck = ref.watch(stuckReportsProvider)[report.id];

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
        // Waiting too long in one status (2026-12-01): the reason, and
        // the limit from Settings, in the tooltip.
        if (stuck != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: stuck.describe(ref.watch(stuckLimitsProvider)),
            child: const StuckBadge(),
          ),
        ],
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

/// View, then one menu with what else the row can do.
///
/// The design (`196:1371`) drew View and four icons here: assign, edit,
/// merge and delete. Edit and merge were never functions of the console,
/// and reports are archived, never deleted. Since 2026-12-01 the menu has
/// exactly: Open; Assign or schedule, which opens the report page at its
/// assignment section, offered only where that step comes next; and
/// Archive or Unarchive, each asking first. A status changes only through
/// the steps on the report page, so there is no status shortcut here.
class _RowActions extends StatelessWidget {
  const _RowActions(this.report);

  final DamageReport report;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RowViewButton(
        onPressed: () => context.go(RoutePaths.adminReportDetailFor(report.id)),
      ),
      const SizedBox(width: 4),
      _RowMenu(report),
    ],
  );
}

enum _RowAction { open, assign, archive }

class _RowMenu extends StatelessWidget {
  const _RowMenu(this.report);

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final archivable = report.isArchived || report.canBeArchived;
    return RowMenuButton<_RowAction>(
      tooltip: 'Actions for ${DisplayId.report(report.id)}',
      onSelected: (action) => switch (action) {
        _RowAction.open => context.go(
          RoutePaths.adminReportDetailFor(report.id),
        ),
        _RowAction.assign => context.go(
          RoutePaths.adminReportAssignmentFor(report.id),
        ),
        _RowAction.archive => confirmReportArchive(context, report),
      },
      items: [
        const PopupMenuItem(
          value: _RowAction.open,
          child: RowMenuEntry('Open'),
        ),
        // Approved with no work order: assigning, or scheduling when
        // nobody is free, is the next step, on the report page.
        if (report.awaitsAssignment)
          const PopupMenuItem(
            value: _RowAction.assign,
            child: RowMenuEntry('Assign or schedule'),
          ),
        PopupMenuItem(
          value: _RowAction.archive,
          enabled: archivable,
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
