import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../../user_management/presentation/personnel_providers.dart';
import '../../data/models/work_order.dart';
import '../work_order_controller.dart';
import 'work_order_desk_parts.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// The four-column board.
///
/// Cards move by drag, or by the menu on the card — dragging is not
/// reachable from a keyboard, and this is an internal tool someone will
/// operate all day.
///
/// Whether a move is legal is decided by the repository, not here. A
/// rejected move leaves the card where it was and says why.
///
/// **Redesigned 2026-12-05** in the Dashboard's look: each column a quiet
/// track headed by its status's dot and count, the cards white with the
/// console's priority mark. The columns share the card's width when they
/// fit, and scroll sideways when they do not.
class KanbanBoard extends StatelessWidget {
  const KanbanBoard({required this.columns, super.key});

  final Map<WorkOrderStatus, List<WorkOrder>> columns;

  static const double _minColumn = 224 * _px;
  static const double _gap = 16 * _px;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // One column a status, On Hold included (2026-12-05).
      final count = WorkOrderStatus.values.length;
      final fitted = (constraints.maxWidth - _gap * (count - 1)) / count;
      final fits = fitted >= _minColumn;
      final width = fits ? fitted : _minColumn;
      final board = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, status) in WorkOrderStatus.values.indexed) ...[
              if (i > 0) const SizedBox(width: _gap),
              SizedBox(
                width: width,
                child: _Column(
                  status: status,
                  width: width,
                  workOrders: columns[status] ?? const [],
                ),
              ),
            ],
          ],
        ),
      );
      return fits
          ? board
          : Scrollbar(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 12 * _px),
                child: board,
              ),
            );
    },
  );
}

class _Column extends ConsumerStatefulWidget {
  const _Column({
    required this.status,
    required this.width,
    required this.workOrders,
  });

  final WorkOrderStatus status;
  final double width;
  final List<WorkOrder> workOrders;

  @override
  ConsumerState<_Column> createState() => _ColumnState();
}

class _ColumnState extends ConsumerState<_Column> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final tone = workOrderTone(widget.status);
    return DragTarget<WorkOrder>(
      onWillAcceptWithDetails: (details) {
        final accepts = details.data.status != widget.status;
        if (accepts) setState(() => _hovering = true);
        return accepts;
      },
      onLeave: (_) => setState(() => _hovering = false),
      onAcceptWithDetails: (details) {
        setState(() => _hovering = false);
        ref
            .read(workOrderControllerProvider)
            .move(context: context, workOrder: details.data, to: widget.status);
      },
      builder: (context, candidate, rejected) => AnimatedContainer(
        duration: motionDuration(context, DashMetrics.stateDuration),
        curve: DashMetrics.stateCurve,
        constraints: const BoxConstraints(minHeight: 360 * _px),
        decoration: BoxDecoration(
          color: _hovering ? DashColors.filterSelected : DashColors.track,
          border: Border.all(
            color: _hovering ? DashColors.focusRing : Colors.transparent,
            width: 2 * _px,
          ),
          borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
        ),
        padding: const EdgeInsets.all(10 * _px),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                6 * _px,
                4 * _px,
                4 * _px,
                12 * _px,
              ),
              child: Row(
                children: [
                  Container(
                    width: DashMetrics.statusDot,
                    height: DashMetrics.statusDot,
                    decoration: BoxDecoration(
                      color: DashColors.toneDot(tone),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: DashMetrics.controlGap),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        workOrderStatusName(widget.status),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashText.sectionTitle,
                      ),
                    ),
                  ),
                  _CountBadge(tone: tone, count: widget.workOrders.length),
                ],
              ),
            ),
            if (widget.workOrders.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28 * _px),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    DashMetrics.controlRadius,
                  ),
                  border: Border.all(color: DashColors.rule),
                ),
                child: Text(
                  _hovering ? 'Drop it here' : 'Nothing here',
                  style: DashText.caption,
                ),
              )
            else
              for (final (i, workOrder) in widget.workOrders.indexed) ...[
                if (i > 0) const SizedBox(height: 10 * _px),
                _DraggableCard(
                  workOrder: workOrder,
                  // Less the column's padding and border on each side.
                  width: widget.width - 2 * (10 + 2) * _px,
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.tone, required this.count});

  final DashTone tone;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 24 * _px),
    height: DashMetrics.chipHeight,
    padding: const EdgeInsets.symmetric(horizontal: DashMetrics.chipPadding),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: DashColors.surface,
      borderRadius: BorderRadius.circular(DashMetrics.chipHeight / 2),
    ),
    child: Text(
      '$count',
      style: DashText.meta.copyWith(
        color: DashColors.toneInk(tone),
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _DraggableCard extends StatelessWidget {
  const _DraggableCard({required this.workOrder, required this.width});

  final WorkOrder workOrder;
  final double width;

  @override
  Widget build(BuildContext context) {
    final card = WorkOrderCard(workOrder: workOrder);

    // A completed work order is terminal — there is nowhere for it to go.
    if (workOrder.status == WorkOrderStatus.completed) return card;

    return Draggable<WorkOrder>(
      data: workOrder,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: width,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
              boxShadow: DashShadows.raised,
            ),
            child: card,
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: card),
      child: card,
    );
  }
}

/// One work order on the board: its number and menu, title, place,
/// priority and trade, and who holds it. Pressing it opens the work
/// order; dragging it moves it.
class WorkOrderCard extends ConsumerStatefulWidget {
  const WorkOrderCard({required this.workOrder, super.key});

  final WorkOrder workOrder;

  @override
  ConsumerState<WorkOrderCard> createState() => _WorkOrderCardState();
}

class _WorkOrderCardState extends ConsumerState<WorkOrderCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final workOrder = widget.workOrder;
    final completed = workOrder.status == WorkOrderStatus.completed;
    final overdue = workOrder.isOverdueAt(DateTime.now());
    final assignees = assigneeNamesOf(
      workOrder,
      ref.watch(personnelNamesProvider),
    );
    final muted = DashColors.toneInk(DashTone.ended);
    final radius = BorderRadius.circular(DashMetrics.cardRadius);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () =>
            context.go(RoutePaths.adminWorkOrderDetailFor(workOrder.id)),
        onHover: (value) => setState(() => _hovered = value),
        borderRadius: radius,
        hoverColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        child: AnimatedContainer(
          duration: motionDuration(context, DashMetrics.stateDuration),
          curve: DashMetrics.stateCurve,
          padding: const EdgeInsets.fromLTRB(
            14 * _px,
            10 * _px,
            6 * _px,
            14 * _px,
          ),
          decoration: BoxDecoration(
            color: DashColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: _hovered ? DashColors.focusRing : DashColors.outline,
            ),
            boxShadow: _hovered ? DashShadows.raised : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DisplayId.workOrder(workOrder.id),
                      style: DashText.caption.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (overdue) ...[
                    const OverdueChip(),
                    const SizedBox(width: 4),
                  ],
                  WorkOrderActionsMenu(workOrder: workOrder, compact: true),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8 * _px),
                child: Text(
                  workOrder.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: completed ? AppColors.textSecondary : null,
                  ),
                ),
              ),
              const SizedBox(height: 6 * _px),
              Row(
                children: [
                  Icon(Icons.place_outlined, size: 14, color: muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      workOrder.facilityName ?? 'Location not recorded',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.caption,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12 * _px),
              Padding(
                padding: const EdgeInsets.only(right: 8 * _px),
                child: Row(
                  children: [
                    PriorityIndicator(level: workOrder.priority),
                    const Spacer(),
                    Flexible(
                      flex: 2,
                      child: Text(
                        workOrder.category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: DashText.caption.copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  0,
                  12 * _px,
                  8 * _px,
                  12 * _px,
                ),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: DashColors.divider,
                ),
              ),
              Row(
                children: [
                  if (assignees.isEmpty)
                    Container(
                      width: 28 * _px,
                      height: 28 * _px,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: DashColors.rule),
                      ),
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 14,
                        color: muted,
                      ),
                    )
                  else
                    InventoryAvatarDot(name: assignees),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      assignees.isEmpty ? 'Unassigned' : assignees,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.caption.copyWith(
                        color: assignees.isEmpty
                            ? muted
                            : AppColors.textPrimary,
                        fontStyle: assignees.isEmpty ? FontStyle.italic : null,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
