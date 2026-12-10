import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/enums/work_order_status.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../data/models/work_order.dart';
import '../work_order_controller.dart';
import 'work_order_archive.dart';

/// The pieces Work Order Management's table and board share (2026-12-05,
/// the command-center redesign): a status's name and tone, and one menu
/// of what a work order can do. Presentation only: every move still goes
/// through [workOrderControllerProvider] and the archive dialog.

const double _px = 1 / ShellMetrics.consoleScale;

/// "In Progress" → "In progress".
String workOrderStatusName(WorkOrderStatus status) =>
    sentenceCase(status.title);

/// Amber while it waits — to be started, or on an administrator's
/// sign-off — navy while it is worked, green when done (2026-12-05: grey
/// is for what is over, not for what has yet to start).
DashTone workOrderTone(WorkOrderStatus status) => switch (status) {
  WorkOrderStatus.pending => DashTone.waiting,
  WorkOrderStatus.inProgress => DashTone.active,
  WorkOrderStatus.onHold => DashTone.waiting,
  WorkOrderStatus.forReview => DashTone.waiting,
  WorkOrderStatus.completed => DashTone.done,
};

/// The work order's status as the Dashboard draws one.
class WorkOrderStatusChip extends StatelessWidget {
  const WorkOrderStatusChip(this.status, {super.key});

  final WorkOrderStatus status;

  @override
  Widget build(BuildContext context) =>
      ToneChip(label: workOrderStatusName(status), tone: workOrderTone(status));
}

/// The people on a work order, by name; empty when nobody is.
String assigneeNamesOf(WorkOrder workOrder, Map<String, String> names) =>
    workOrder.assignedPersonnelIds
        .map((id) => names[id])
        .whereType<String>()
        .join(', ');

enum _Action { start, hold, resume, review, archive }

/// The ⋮ on a table row and a board card: what the work order can do now.
///
/// Pending work can start; work waiting for sign-off opens at its
/// accomplishment report; work in progress goes for review when the
/// technician submits the report (Objective 7.B), but it can go on hold,
/// with a reason, and work on hold resume (2026-12-10).
/// Finished work can be archived, or restored (2026-11-08); anything else
/// says why it cannot.
class WorkOrderActionsMenu extends ConsumerWidget {
  const WorkOrderActionsMenu({
    required this.workOrder,
    this.compact = false,
    super.key,
  });

  final WorkOrder workOrder;

  /// The board card's smaller button.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = 'Actions for ${DisplayId.workOrder(workOrder.id)}';
    final completed = workOrder.status == WorkOrderStatus.completed;
    final muted = DashColors.toneInk(DashTone.ended);

    void run(_Action action) {
      final controller = ref.read(workOrderControllerProvider);
      switch (action) {
        case _Action.start:
          controller.move(
            context: context,
            workOrder: workOrder,
            to: WorkOrderStatus.inProgress,
          );
        // The same as dropping the card on On hold, or off it
        // (2026-12-10).
        case _Action.hold:
          controller.move(
            context: context,
            workOrder: workOrder,
            to: WorkOrderStatus.onHold,
          );
        case _Action.resume:
          controller.move(
            context: context,
            workOrder: workOrder,
            to: WorkOrderStatus.inProgress,
          );
        case _Action.review:
          controller.review(context, workOrder);
        case _Action.archive:
          confirmWorkOrderArchive(context, workOrder);
      }
    }

    Widget item({
      required String text,
      required String icon,
      required Color color,
      required VoidCallback? onPressed,
      String? reason,
    }) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      leadingIcon: ShellIcon(icon, size: 16, color: color),
      onPressed: onPressed,
      child: SizedBox(
        width: 240,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text),
            if (reason != null) ...[
              const SizedBox(height: 2),
              Text(
                reason,
                style: DashText.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );

    final size = compact ? 32 * _px : ReportsDeskMetrics.toolbarHeight;
    return MenuAnchor(
      style: barPopoverStyle(),
      menuChildren: [
        if (workOrder.status == WorkOrderStatus.pending)
          item(
            text: 'Move to ${WorkOrderStatus.inProgress.title}',
            icon: ShellIcons.workStarted,
            color: DashColors.toneInk(DashTone.active),
            onPressed: () => run(_Action.start),
          ),
        if (workOrder.status == WorkOrderStatus.inProgress)
          item(
            text: 'Put on hold',
            icon: ShellIcons.workHeld,
            color: DashColors.toneInk(DashTone.waiting),
            onPressed: () => run(_Action.hold),
          ),
        if (workOrder.status == WorkOrderStatus.onHold)
          item(
            text: 'Resume work',
            icon: ShellIcons.workStarted,
            color: DashColors.toneInk(DashTone.active),
            onPressed: () => run(_Action.resume),
          ),
        if (workOrder.status == WorkOrderStatus.forReview)
          item(
            text: 'Review the accomplishment report',
            icon: ShellIcons.review,
            color: DashColors.toneInk(DashTone.waiting),
            onPressed: () => run(_Action.review),
          ),
        item(
          text: workOrder.isArchived ? 'Restore from archive' : 'Archive',
          icon: ShellIcons.inbox,
          color: completed ? DashColors.toneInk(DashTone.active) : muted,
          onPressed: completed ? () => run(_Action.archive) : null,
          reason: completed ? null : 'Only completed work can be archived.',
        ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: label,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        style: reportsDeskToolbarButtonStyle(selected: controller.isOpen)
            .copyWith(
              minimumSize: WidgetStatePropertyAll(Size(size, size)),
              fixedSize: WidgetStatePropertyAll(Size(size, size)),
              padding: const WidgetStatePropertyAll(EdgeInsets.zero),
              side: compact
                  ? const WidgetStatePropertyAll(BorderSide.none)
                  : null,
            ),
        icon: ShellIcon(ShellIcons.more, size: 16, color: muted),
      ),
    );
  }
}

/// "Overdue": past its target date and not finished.
class OverdueChip extends StatelessWidget {
  const OverdueChip({super.key});

  @override
  Widget build(BuildContext context) => const Tooltip(
    message: 'Past its target completion date and not yet completed.',
    child: ToneChip(label: 'Overdue', tone: DashTone.danger),
  );
}
