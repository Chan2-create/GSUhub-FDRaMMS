import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../data/models/work_order.dart';
import 'widgets/kanban_board.dart';
import 'widgets/work_order_desk_parts.dart';
import 'widgets/work_order_filter_bar.dart';
import 'work_order_providers.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Work Order Management (Objective 2.B).
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header, the four key numbers as a strip, then one card holding the
/// search, the Board/Table switch, the status pills and the filters, over
/// the board or the table. What is read and what each action does are
/// unchanged: the same providers, the same controller, the same archive
/// dialog.
class WorkOrdersScreen extends ConsumerWidget {
  const WorkOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: TooltipTheme(
      data: TooltipTheme.of(context).copyWith(
        textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
      ),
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
              reveal(0, const _Header()),
              const SizedBox(height: DashMetrics.gutter),
              reveal(1, const _Kpis()),
              const SizedBox(height: DashMetrics.gutter + 8 * _px),
              reveal(2, const _WorkOrdersCard()),
            ],
          );
        },
      ),
    ),
  );
}

// --- header and key numbers -----------------------------------------------

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Wrap(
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
              child: Text('Work Order Management', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'Track and manage all maintenance tasks and staff assignments.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => context.go(RoutePaths.adminTaskAssignment),
        style: reportsDeskToolbarButtonStyle(),
        icon: ShellIcon(
          ShellIcons.tasks,
          size: 16,
          color: AppColors.textPrimary,
        ),
        label: const Text('Assign reports'),
      ),
    ],
  );
}

/// Counted over every work order, not the filtered set, as before.
class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(workOrderStatsProvider);
    final data = stats.value?.fold((data) => data, (_) => null);
    final isLoading = stats.isLoading && data == null;
    final hasError = stats.hasError || (stats.value?.isFailure ?? false);
    final filters = ref.read(workOrderFiltersProvider.notifier);
    final archived = ref.read(showArchivedWorkOrdersProvider.notifier);

    // A key number that names a status opens the list at it.
    void show(WorkOrderStatus? status) {
      archived.set(archived: false);
      filters.setStatus(status);
    }

    final tiles = [
      KpiTile(
        label: 'Total orders',
        value: data?.total,
        definition: 'Every work order ever raised.',
        footer: const KpiNote('Every work order raised'),
        onTap: () => show(null),
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'In progress',
        value: data?.inProgress,
        definition: 'Work orders personnel are actively working.',
        footer: data == null || data.total == 0
            ? null
            : KpiNote(
                '${(data.inProgress * 100 / data.total).round()}% of all '
                'work orders',
              ),
        onTap: () => show(WorkOrderStatus.inProgress),
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'Overdue',
        value: data?.overdue,
        definition: WorkOrderStats.overdueDefinition,
        alert: (data?.overdue ?? 0) > 0 ? 'Past the target date' : null,
        footer: data?.overdue == 0
            ? const KpiNote('Nothing past its target')
            : null,
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'Completed today',
        value: data?.completedToday,
        definition: 'Work orders completed since midnight.',
        footer: const KpiNote('Since midnight'),
        isLoading: isLoading,
        hasError: hasError,
      ),
    ];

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

// --- the card --------------------------------------------------------------

class _WorkOrdersCard extends ConsumerWidget {
  const _WorkOrdersCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(workOrderViewModeProvider);
    final archived = ref.watch(showArchivedWorkOrdersProvider);
    final shown = ref
        .watch(filteredWorkOrdersProvider)
        .value
        ?.fold((list) => list.length, (_) => null);

    final noun = shown == 1 ? 'work order' : 'work orders';
    final subtitle = shown == null
        ? 'Every work order, Critical first, the oldest first within each.'
        : archived
        ? '$shown archived $noun'
        : '$shown $noun · Critical first, the oldest first within each';

    return DashboardCard(
      title: archived ? 'Archived work orders' : 'Work orders',
      subtitle: subtitle,
      contentPadding: EdgeInsets.zero,
      trailing: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            WorkOrderSearchField(
              width: math.min(
                ReportsDeskMetrics.searchWidth,
                constraints.maxWidth,
              ),
            ),
            const WorkOrderViewToggle(),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
            ),
            child: WorkOrderFilterStrip(),
          ),
          if (mode == WorkOrderViewMode.kanban)
            const _Board()
          else
            const _WorkOrderTable(),
        ],
      ),
    );
  }
}

/// Why the list is empty, or could not load: the same for both views.
class _Outcome {
  const _Outcome._({this.failure, this.loading = false, this.empty});

  final String? failure;
  final bool loading;
  final Widget? empty;

  static _Outcome of(
    WidgetRef ref,
    AsyncValue<Result<Object>> value, {
    required bool isEmpty,
  }) {
    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    if (failure != null) return _Outcome._(failure: failure);
    if (value.value == null) return const _Outcome._(loading: true);
    if (!isEmpty) return const _Outcome._();

    final filters = ref.read(workOrderFiltersProvider);
    final archived = ref.read(showArchivedWorkOrdersProvider);
    final filtering =
        filters.status != null ||
        filters.priority != null ||
        filters.search.trim().isNotEmpty;

    if (filtering) {
      return _Outcome._(
        empty: InventoryTableState(
          message: 'No work orders match these filters.',
          action: TextButton(
            onPressed: () {
              ref.read(workOrderFiltersProvider.notifier)
                ..setSearch('')
                ..setStatus(null)
                ..setPriority(null);
            },
            style: inventoryQuietButtonStyle(),
            child: const Text('Clear filters'),
          ),
        ),
      );
    }
    return _Outcome._(
      empty: InventoryTableState(
        icon: archived ? ShellIcons.inbox : ShellIcons.workOrders,
        message: archived
            ? 'Nothing is archived. Completed work orders are archived '
                  'from their menu.'
            : 'No work orders yet. They are raised by assigning an approved '
                  'report on the Task Assignment screen.',
      ),
    );
  }

  Widget failureView(WidgetRef ref) => InventoryTableState(
    message: failure!,
    icon: ShellIcons.cancelled,
    danger: true,
    action: OutlinedButton(
      onPressed: () => ref.invalidate(workOrdersStreamProvider),
      style: reportsDeskToolbarButtonStyle(),
      child: const Text('Try again'),
    ),
  );
}

// --- the board -------------------------------------------------------------

class _Board extends ConsumerWidget {
  const _Board();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kanbanColumnsProvider);
    final columns = value.value?.fold((columns) => columns, (_) => null);
    final outcome = _Outcome.of(
      ref,
      value,
      isEmpty: columns?.values.every((column) => column.isEmpty) ?? false,
    );

    final Widget body;
    if (outcome.failure != null) {
      body = outcome.failureView(ref);
    } else if (outcome.loading) {
      body = const InventorySkeletonRows(count: 3);
    } else if (outcome.empty case final empty?) {
      body = empty;
    } else {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          DashMetrics.cardPadding,
          0,
          DashMetrics.cardPadding,
          DashMetrics.cardPadding,
        ),
        child: KanbanBoard(columns: columns!),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: ReportsDeskColors.divider)),
      ),
      child: body,
    );
  }
}

// --- the table -------------------------------------------------------------

class _WorkOrderTable extends ConsumerStatefulWidget {
  const _WorkOrderTable();

  @override
  ConsumerState<_WorkOrderTable> createState() => _WorkOrderTableState();
}

class _WorkOrderTableState extends ConsumerState<_WorkOrderTable> {
  static const int _pageSize = 10;
  static const double _minWidth = 1080;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Work order', flex: 28),
    InventoryColumn('Location', flex: 16),
    InventoryColumn('Assignee', flex: 17),
    InventoryColumn('Priority', flex: 12),
    InventoryColumn('Status', flex: 13),
    InventoryColumn('Target date', flex: 14),
    InventoryColumn(
      '',
      width: 160 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  int _page = 0;

  @override
  Widget build(BuildContext context) {
    // A new filter starts the list from its first page.
    ref
      ..listen(workOrderFiltersProvider, (_, _) => setState(() => _page = 0))
      ..listen(
        showArchivedWorkOrdersProvider,
        (_, _) => setState(() => _page = 0),
      );
    final value = ref.watch(filteredWorkOrdersProvider);
    final workOrders = value.value?.fold((list) => list, (_) => null);
    final outcome = _Outcome.of(
      ref,
      value,
      isEmpty: workOrders?.isEmpty ?? false,
    );

    if (outcome.failure != null) {
      return InventoryTable(
        columns: _columns,
        minWidth: _minWidth,
        children: [outcome.failureView(ref)],
      );
    }
    if (outcome.loading) {
      return const InventoryTable(
        columns: _columns,
        minWidth: _minWidth,
        children: [InventorySkeletonRows()],
      );
    }
    if (outcome.empty case final empty?) {
      return InventoryTable(
        columns: _columns,
        minWidth: _minWidth,
        children: [empty],
      );
    }

    final all = workOrders!;
    final lastPage = math.max(0, (all.length - 1) ~/ _pageSize);
    final page = math.min(_page, lastPage);
    final visible = all.skip(page * _pageSize).take(_pageSize);
    final names = ref.watch(personnelNamesProvider);

    return InventoryTable(
      columns: _columns,
      minWidth: _minWidth,
      footer: all.length > _pageSize
          ? InventoryPager(
              page: page,
              pageSize: _pageSize,
              total: all.length,
              noun: 'work order',
              onPage: (next) => setState(() => _page = next),
            )
          : null,
      children: [
        for (final workOrder in visible)
          _row(context, workOrder, assigneeNamesOf(workOrder, names)),
      ],
    );
  }

  Widget _row(BuildContext context, WorkOrder workOrder, String assignees) {
    final muted = DashColors.toneInk(DashTone.ended);
    final date = DateFormat('MMM d, y');
    final overdue = workOrder.isOverdueAt(DateTime.now());
    final target = workOrder.scheduledFor?.toLocal();
    void open() => context.go(RoutePaths.adminWorkOrderDetailFor(workOrder.id));

    return InventoryTableRow(
      key: ValueKey(workOrder.id),
      columns: _columns,
      onTap: open,
      highlight: overdue ? DashColors.toneInk(DashTone.danger) : null,
      cells: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DisplayId.workOrder(workOrder.id),
              style: DashText.caption.copyWith(
                color: muted,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              workOrder.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        InventoryTwoLine(
          title: workOrder.facilityName ?? '—',
          subtitle: workOrder.category.label,
          titleStyle: DashText.body,
        ),
        assignees.isEmpty
            ? Text(
                'Unassigned',
                style: DashText.body.copyWith(
                  color: muted,
                  fontStyle: FontStyle.italic,
                ),
              )
            : Row(
                children: [
                  InventoryAvatarDot(name: assignees),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      assignees,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.body,
                    ),
                  ),
                ],
              ),
        PriorityIndicator(level: workOrder.priority),
        WorkOrderStatusChip(workOrder.status),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              target == null ? 'None set' : date.format(target),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(
                color: overdue
                    ? DashColors.toneInk(DashTone.danger)
                    : target == null
                    ? muted
                    : null,
                fontWeight: overdue ? FontWeight.w600 : null,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              overdue
                  ? 'Overdue'
                  : 'Raised ${DateFormat('MMM d').format(workOrder.createdAt.toLocal())}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.caption.copyWith(
                color: overdue ? DashColors.toneInk(DashTone.danger) : muted,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton(
              onPressed: open,
              style: reportsDeskToolbarButtonStyle(),
              child: const Text('View'),
            ),
            const SizedBox(width: 6),
            WorkOrderActionsMenu(workOrder: workOrder),
          ],
        ),
      ],
    );
  }
}
