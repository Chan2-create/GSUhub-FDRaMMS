import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../../core/widgets/row_menu.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../data/models/work_order.dart';
import 'widgets/kanban_board.dart';
import 'widgets/work_order_archive.dart';
import 'widgets/work_order_filter_bar.dart';
import 'work_order_controller.dart';
import 'work_order_providers.dart';

/// Work Order Management (Figma node `202:5355`, content area only).
class WorkOrdersScreen extends ConsumerWidget {
  const WorkOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          title: 'Work Order Management',
          subtitle:
              'Track and manage all maintenance tasks and staff assignments.',
        ),
        SizedBox(height: PageHeader.gapBelow),
        _StatRow(),
        SizedBox(height: 32),
        WorkOrderFilterBar(),
        SizedBox(height: 24),
        _Body(),
      ],
    ),
  );
}

class _StatRow extends ConsumerWidget {
  const _StatRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(workOrderStatsProvider);
    final resolved = stats.value?.fold((data) => data, (_) => null);
    final isLoading = stats.isLoading;
    final hasError = stats.hasError || (stats.value?.isFailure ?? false);

    // The design's corner annotations ("This Month", "+12% last wk",
    // "Target: 25") are omitted: no data source defines a target or a
    // week-on-week comparison, and inventing one would be worse than
    // leaving it out.
    final cards = <Widget>[
      StatCard(
        label: 'Total orders',
        icon: Icons.build_rounded,
        value: resolved?.total,
        accent: AppColors.statAccentTotal,
        definition: 'Every work order ever raised.',
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'In progress',
        icon: Icons.construction_rounded,
        value: resolved?.inProgress,
        accent: AppColors.statAccentInProgress,
        definition: 'Work orders personnel are actively working.',
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'Overdue',
        icon: Icons.event_busy_rounded,
        value: resolved?.overdue,
        accent: AppColors.statAccentNeedsReview,
        definition: WorkOrderStats.overdueDefinition,
        isLoading: isLoading,
        hasError: hasError,
      ),
      StatCard(
        label: 'Completed today',
        icon: Icons.task_alt_rounded,
        value: resolved?.completedToday,
        accent: AppColors.statAccentCompleted,
        definition: 'Work orders completed since midnight.',
        isLoading: isLoading,
        hasError: hasError,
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

class _Body extends ConsumerWidget {
  const _Body();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(workOrderViewModeProvider);
    final filters = ref.watch(workOrderFiltersProvider);

    const emptyMessage = 'No work orders match these filters.';
    const noneYet =
        'No work orders yet. They are raised by assigning an approved '
        'report on the Task Assignment screen.';

    if (mode == WorkOrderViewMode.kanban) {
      return AsyncValueView<Map<WorkOrderStatus, List<WorkOrder>>>(
        value: ref.watch(kanbanColumnsProvider),
        isEmpty: (columns) => columns.values.every((column) => column.isEmpty),
        emptyIcon: Icons.view_kanban_rounded,
        emptyMessage: filters.status != null || filters.search.isNotEmpty
            ? emptyMessage
            : noneYet,
        onRetry: () => ref.invalidate(workOrdersStreamProvider),
        data: (columns) => KanbanBoard(columns: columns),
      );
    }

    return AsyncValueView<List<WorkOrder>>(
      value: ref.watch(filteredWorkOrdersProvider),
      isEmpty: (workOrders) => workOrders.isEmpty,
      emptyIcon: Icons.assignment_rounded,
      emptyMessage: filters.status != null || filters.search.isNotEmpty
          ? emptyMessage
          : noneYet,
      onRetry: () => ref.invalidate(workOrdersStreamProvider),
      data: (workOrders) => _WorkOrderTable(workOrders: workOrders),
    );
  }
}

class _WorkOrderTable extends ConsumerWidget {
  const _WorkOrderTable({required this.workOrders});

  final List<WorkOrder> workOrders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(personnelNamesProvider);
    final dateFormat = DateFormat('MMM d, y');

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.borderStrong),
        borderRadius: AppRadius.medium,
      ),
      child: AppDataTable<WorkOrder>(
        rows: workOrders,
        columns: [
          AppTableColumn(
            label: 'Work Order',
            width: 140,
            cell: (workOrder) => InkWell(
              onTap: () =>
                  context.go(RoutePaths.adminWorkOrderDetailFor(workOrder.id)),
              child: Text(
                DisplayId.workOrder(workOrder.id),
                style: AppTextStyles.workOrderId.copyWith(
                  color: AppColors.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          AppTableColumn(
            label: 'Title',
            flex: 2,
            cell: (workOrder) => Text(workOrder.title, style: AppType.label),
          ),
          AppTableColumn(
            label: 'Location',
            cell: (workOrder) =>
                Text(workOrder.facilityName ?? '—', style: AppType.body),
          ),
          AppTableColumn(
            label: 'Assignee',
            cell: (workOrder) {
              final assignees = workOrder.assignedPersonnelIds
                  .map((id) => names[id])
                  .whereType<String>()
                  .join(', ');
              return Text(
                assignees.isEmpty ? 'Unassigned' : assignees,
                style: AppType.body,
              );
            },
          ),
          AppTableColumn(
            label: 'Priority',
            width: 130,
            cell: (workOrder) => PriorityChip(level: workOrder.priority),
          ),
          AppTableColumn(
            label: 'Status',
            width: 150,
            cell: (workOrder) => StatusChip.workOrder(workOrder.status),
          ),
          AppTableColumn(
            label: 'Created',
            width: 130,
            cell: (workOrder) => Text(
              dateFormat.format(workOrder.createdAt.toLocal()),
              style: AppType.body,
            ),
          ),
          const AppTableColumn(
            label: 'Actions',
            width: 120,
            alignment: Alignment.centerRight,
            cell: _RowActions.new,
          ),
        ],
      ),
    );
  }
}

/// View, then one menu with what the row can do, as on the Damage Reports
/// table (§34). The table used to offer nothing but the number's link;
/// the board had the moves and Archive in its cards' menus. The same
/// moves, through the same controller, are here now.
class _RowActions extends StatelessWidget {
  const _RowActions(this.workOrder);

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RowViewButton(
        onPressed: () =>
            context.go(RoutePaths.adminWorkOrderDetailFor(workOrder.id)),
      ),
      const SizedBox(width: 4),
      _RowMenu(workOrder),
    ],
  );
}

enum _RowAction { start, review, archive }

class _RowMenu extends ConsumerWidget {
  const _RowMenu(this.workOrder);

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(workOrderControllerProvider);
    final completed = workOrder.status == WorkOrderStatus.completed;
    return RowMenuButton<_RowAction>(
      tooltip: 'Actions for ${DisplayId.workOrder(workOrder.id)}',
      onSelected: (action) => switch (action) {
        _RowAction.start => controller.move(
          context: context,
          workOrder: workOrder,
          to: WorkOrderStatus.inProgress,
        ),
        _RowAction.review => controller.review(context, workOrder),
        _RowAction.archive => confirmWorkOrderArchive(context, workOrder),
      },
      items: [
        // What the board's card menu offers in each column (Objective
        // 7.B): pending work can start; work waiting for sign-off opens at
        // its accomplishment report; work in progress goes for review when
        // the technician submits the report, so it has no move here.
        if (workOrder.status == WorkOrderStatus.pending)
          PopupMenuItem(
            value: _RowAction.start,
            child: Text('Move to ${WorkOrderStatus.inProgress.title}'),
          ),
        if (workOrder.status == WorkOrderStatus.forReview)
          const PopupMenuItem(
            value: _RowAction.review,
            child: Text('Review the accomplishment report'),
          ),
        // Archive, or restore, finished work (2026-11-08).
        PopupMenuItem(
          value: _RowAction.archive,
          enabled: completed,
          child: RowMenuEntry(
            workOrder.isArchived ? 'Restore from archive' : 'Archive',
            reason: completed ? null : 'Only completed work can be archived.',
          ),
        ),
      ],
    );
  }
}
