import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/enums/task_status.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/navigation/unsaved_work.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/quantity_format.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/photo_thumbnail.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/working_day_picker.dart';
import '../../accomplishment/data/models/accomplishment_report.dart';
import '../../accomplishment/data/models/recorded_material.dart';
import '../../accomplishment/presentation/material_sheets.dart';
import '../../audit/data/models/audit_log_entry.dart';
import '../../audit/presentation/audit_words.dart';
import '../../damage_reports/presentation/widgets/date_needed_warning.dart';
import '../../inventory/data/models/material_balance.dart';
import '../../inventory/presentation/widgets/allocated_materials_card.dart';
import '../../settings/presentation/holiday_providers.dart';
import '../../tasks/data/models/maintenance_task.dart';
import '../../tasks/data/repositories/task_repository_impl.dart';
import '../../tasks/domain/task_day.dart';
import '../../tools/data/models/tool_loan.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../data/models/work_order.dart';
import 'personnel/personnel_providers.dart';
import 'widgets/hold_dialogs.dart';
import 'widgets/personnel_assignment.dart';
import 'widgets/repair_progress_cards.dart';
import 'widgets/work_order_archive.dart';
import 'work_order_detail_controller.dart';
import 'workflow_controller.dart';

/// A work order in the console (Objective 5): its tasks — which the
/// administrator adds and the technician ticks (Chris, 2026-10-12) — the
/// note to the technician, what was used, and the accomplishment report
/// to sign off or send back.
///
/// No Figma frame exists for it; it follows the report page's layout and
/// components. Opened from a work order's number on the board or in the
/// table.
///
/// **2026-11-26:** Reschedule and Reassign staff are here, and only here:
/// the report page schedules a report once; a work order already raised is
/// rescheduled or handed to someone else from its own page, each with a
/// required reason the requestor and the personnel concerned are told. The
/// History card lists what was done to it.
class WorkOrderDetailScreen extends ConsumerWidget {
  const WorkOrderDetailScreen({required this.workOrderId, super.key});

  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: AsyncValueView<WorkOrder>(
      value: ref.watch(workOrderDetailProvider(workOrderId)),
      onRetry: () => ref.invalidate(workOrderDetailProvider(workOrderId)),
      data: (workOrder) => _Detail(workOrder: workOrder),
    ),
  );
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.workOrder});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = MyWork.isOpen(workOrder.status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BackLink(
          label: 'Work Order Management',
          path: RoutePaths.adminWorkOrders,
        ),
        const SizedBox(height: 8),
        Text(DisplayId.workOrder(workOrder.id), style: AppType.mono),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(workOrder.title, style: AppTextStyles.pageTitle),
            ),
            StatusChip.workOrder(workOrder.status),
            const SizedBox(width: 8),
            PriorityChip(level: workOrder.priority),
          ],
        ),
        // Open work: rescheduled or handed on from here, with a reason
        // (2026-11-26). Work orders are archived, never deleted
        // (2026-11-08).
        if ((open && !workOrder.isArchived) ||
            workOrder.isArchived ||
            workOrder.canBeArchived) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              if (open && !workOrder.isArchived) ...[
                OutlinedButton.icon(
                  key: const ValueKey('reschedule-work-order'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) =>
                        _RescheduleWorkOrderDialog(workOrder: workOrder),
                  ),
                  icon: const Icon(Icons.event_repeat_rounded, size: 18),
                  label: const Text('Reschedule'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('reassign-work-order'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _ReassignDialog(workOrder: workOrder),
                  ),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('Reassign staff'),
                ),
                // GSU holds work too, with a reason (2026-12-10); Resume
                // is on the hold notice below.
                if (workOrder.status == WorkOrderStatus.inProgress)
                  OutlinedButton.icon(
                    key: const ValueKey('hold-work-order'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      if (await showHoldDialog(context, workOrder)) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'On hold. The technician and the requestor are '
                              'told.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.pause_circle_rounded, size: 18),
                    label: const Text('Put on hold'),
                  ),
              ],
              if (workOrder.isArchived || workOrder.canBeArchived)
                OutlinedButton.icon(
                  onPressed: () => confirmWorkOrderArchive(context, workOrder),
                  icon: Icon(
                    workOrder.isArchived
                        ? Icons.unarchive_rounded
                        : Icons.archive_rounded,
                    size: 18,
                  ),
                  label: Text(
                    workOrder.isArchived ? 'Restore from archive' : 'Archive',
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final main = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // What the technician found, and any hold (2026-12-05).
                WorkOrderDiagnosisCard(workOrder: workOrder),
                const SizedBox(height: 16),
                _AccomplishmentCard(workOrder: workOrder),
                const SizedBox(height: 16),
                // Tasks wait while the work is on hold (2026-12-05): the
                // database refuses them until it resumes.
                _TasksCard(
                  workOrder: workOrder,
                  open: open && workOrder.status != WorkOrderStatus.onHold,
                ),
                const SizedBox(height: 16),
                _HistoryCard(workOrder: workOrder),
              ],
            );
            final side = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DetailsCard(workOrder: workOrder),
                const SizedBox(height: 16),
                _NoteCard(workOrder: workOrder),
                const SizedBox(height: 16),
                _UsedCard(workOrder: workOrder, open: open),
                const SizedBox(height: 16),
                AllocatedMaterialsCard(workOrder: workOrder, open: open),
              ],
            );
            if (constraints.maxWidth >= 1000) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: main),
                  const SizedBox(width: 16),
                  Expanded(child: side),
                ],
              );
            }
            return Column(children: [main, const SizedBox(height: 16), side]);
          },
        ),
      ],
    );
  }
}

/// Shows [result]'s failure, or [success].
void _report(BuildContext context, Result<void> result, String success) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(switch (result) {
      Success() => SnackBar(content: Text(success)),
      Error(:final failure) => SnackBar(
        content: Text(failure.message),
        backgroundColor: AppColors.error,
      ),
    });
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: AppType.caps),
        const SizedBox(height: 4),
        value,
      ],
    ),
  );
}

class _DetailsCard extends ConsumerWidget {
  const _DetailsCard({required this.workOrder});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(personnelNamesProvider);
    final when = DateFormat('MMM d, y · h:mm a');
    String at(DateTime? moment) =>
        moment == null ? '—' : when.format(moment.toLocal());

    return SectionCard(
      title: 'Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Field(
            workOrder.reportIds.length == 1 ? 'Report' : 'Reports',
            Wrap(
              spacing: 8,
              children: [
                for (final id in workOrder.reportIds)
                  TextButton(
                    onPressed: () =>
                        context.go(RoutePaths.adminReportDetailFor(id)),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(DisplayId.report(id)),
                  ),
              ],
            ),
          ),
          _Field(
            'Facility',
            Text(
              workOrder.facilityName ?? '—',
              style: AppTextStyles.fieldValue,
            ),
          ),
          // Reassigned from Reassign staff, above (2026-11-26).
          _Field(
            'Assigned to',
            Text(
              workOrder.assignedPersonnelIds
                  .map((id) => names[id] ?? id)
                  .join(', ')
                  .ifEmpty('Nobody'),
              style: AppTextStyles.fieldValue,
            ),
          ),
          _Field(
            'Damage type',
            Text(workOrder.category.label, style: AppTextStyles.fieldValue),
          ),
          _Field(
            'Target date',
            Text(
              workOrder.scheduledFor == null
                  ? 'None set'
                  : DateFormat('MMM d, y')
                        .format(workOrder.scheduledFor!.toLocal()),
              style: AppTextStyles.fieldValue,
            ),
          ),
          _Field(
            'Assigned',
            Text(at(workOrder.createdAt), style: AppTextStyles.fieldValue),
          ),
          _Field(
            'Started',
            Text(at(workOrder.startedAt), style: AppTextStyles.fieldValue),
          ),
          _Field(
            'Signed off',
            Text(at(workOrder.completedAt), style: AppTextStyles.fieldValue),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

/// Reassign staff (Objective 7.A; manuscript §3.4: "Modify report
/// priorities and assignments when necessary"; reworked 2026-11-26): the
/// personnel of the work's trade only (Table 3.3), as the report page
/// lists them, each with their availability and current work, and a
/// required reason. The requestor, the new technician and the one it is
/// taken from are told, with the reason.
class _ReassignDialog extends ConsumerStatefulWidget {
  const _ReassignDialog({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_ReassignDialog> createState() => _ReassignDialogState();
}

class _ReassignDialogState extends ConsumerState<_ReassignDialog> {
  final _reason = TextEditingController();
  String? _chosen;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final chosen = _chosen;
    final reason = _reason.text.trim();
    if (chosen == null) {
      setState(() => _error = 'Choose who takes the work.');
      return;
    }
    if (reason.isEmpty) {
      setState(() => _error = 'Give the reason for reassigning.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .reassign(
          workOrderId: widget.workOrder.id,
          personnelId: chosen,
          reason: reason,
        );
    if (!mounted) return;
    final name = ref.read(personnelNamesProvider)[chosen] ?? 'them';
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        _report(
          context,
          result,
          'Reassigned to $name. They, the one it was taken from and the '
          'requestor have been told why.',
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final workOrder = widget.workOrder;
    final workload = ref.watch(personnelWorkloadProvider);
    final List<AppUser>? people = switch (ref.watch(personnelStreamProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final person in personnelOfTrade(value, workOrder.category))
          if (!workOrder.assignedPersonnelIds.contains(person.id) &&
              AssignmentAvailability.of(
                person,
                held: (workload[person.id] ?? const []).length,
              ).canTakeWork)
            person,
      ],
      _ => null,
    };

    return AlertDialog(
      title: const Text('Reassign staff'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${workOrder.category.label} work goes to '
                '${workOrder.category.assignedPersonnelLabel} (Table 3.3). '
                'Its unfinished tasks go with it.',
                style: AppType.bodySmall,
              ),
              const SizedBox(height: 12),
              switch (people) {
                null => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                [] => Text(
                  'No other ${workOrder.category.assignedPersonnelLabel} '
                  'can take it now. Reschedule it instead, until someone '
                  'can.',
                  style: AppType.bodySmall,
                ),
                final people => ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: RadioGroup<String>(
                    groupValue: _chosen,
                    onChanged: (id) => setState(() {
                      _chosen = id;
                      _error = null;
                    }),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final person in people)
                          RadioListTile<String>(
                            key: ValueKey('reassign-to-${person.id}'),
                            value: person.id,
                            title: Text(person.fullName),
                            subtitle: Text(
                              '${AssignmentAvailability.of(person, held: (workload[person.id] ?? const []).length).label}'
                              ' · ${workloadSummary(workload[person.id] ?? const [])}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              },
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('reassign-reason'),
                controller: _reason,
                enabled: !_busy,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Reason for reassigning',
                  hintText: 'e.g. Ana is on leave this week.',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              if (_error case final message?)
                Text(
                  message,
                  style: AppType.bodySmall.copyWith(color: AppColors.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('reassign-save'),
          onPressed: _busy || people == null || people.isEmpty ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Reassign'),
        ),
      ],
    );
  }
}

/// Reschedule (2026-11-26): a new target date, a working day, and the
/// required reason, which go on the work order's and the report's history
/// and to the requestor and whoever holds the work.
class _RescheduleWorkOrderDialog extends ConsumerStatefulWidget {
  const _RescheduleWorkOrderDialog({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_RescheduleWorkOrderDialog> createState() =>
      _RescheduleWorkOrderDialogState();
}

class _RescheduleWorkOrderDialogState
    extends ConsumerState<_RescheduleWorkOrderDialog> {
  final _reason = TextEditingController();
  DateTime? _date;
  String? _error;
  bool _busy = false;

  static final DateFormat _day = DateFormat('EEE, MMM d, y');

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickSchedulingDay(
      context,
      ref,
      initial: _date ?? DateTime.now().add(const Duration(days: 1)),
      helpText: 'Reschedule to',
    );
    if (picked != null && mounted) {
      setState(() {
        _date = picked;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    final reason = _reason.text.trim();
    final date = _date;
    if (date == null) {
      setState(() => _error = 'Choose the new date.');
      return;
    }
    if (reason.isEmpty) {
      setState(() => _error = 'Give the reason for rescheduling.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .reschedule(
          workOrderId: widget.workOrder.id,
          scheduledFor: date,
          reason: reason,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        _report(
          context,
          result,
          'Rescheduled to ${_day.format(date)}. The requestor and the '
          'technician have been told why.',
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.workOrder.scheduledFor?.toLocal();
    return AlertDialog(
      title: const Text('Reschedule this work order'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                current == null
                    ? 'It has no target date yet.'
                    : 'Now due ${_day.format(current)}.',
                style: AppType.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _date == null
                          ? 'No new date chosen'
                          : 'New date: ${_day.format(_date!)}',
                      style: AppTextStyles.fieldValue,
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('reschedule-work-order-date'),
                    onPressed: _busy ? null : _pick,
                    child: Text(_date == null ? 'Choose date' : 'Change'),
                  ),
                ],
              ),
              Text(
                'Weekdays only; Saturdays, Sundays and the holidays in '
                'Settings cannot be picked.',
                style: AppType.bodySmall,
              ),
              WorkOrderDateNeededWarning(
                reportIds: widget.workOrder.reportIds,
                chosen: _date,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('reschedule-work-order-reason'),
                controller: _reason,
                enabled: !_busy,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Reason for rescheduling',
                  hintText: 'e.g. The replacement part arrives on Monday.',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              if (_error case final message?)
                Text(
                  message,
                  style: AppType.bodySmall.copyWith(color: AppColors.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('reschedule-work-order-save'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Reschedule'),
        ),
      ],
    );
  }
}

/// What was done to the work order, newest first: its assignment, moves,
/// reschedulings and reassignments with their reasons (2026-11-26).
class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.workOrder});

  final WorkOrder workOrder;

  static final DateFormat _when = DateFormat('MMM d, y · h:mm a');

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'History',
    child: AsyncValueView<List<AuditLogEntry>>(
      value: ref.watch(workOrderHistoryProvider(workOrder.id)),
      loadingHeight: 60,
      onRetry: () => ref.invalidate(workOrderHistoryProvider(workOrder.id)),
      isEmpty: (entries) => entries.isEmpty,
      emptyMessage: 'Nothing recorded yet.',
      data: (entries) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in entries.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    auditDescription(entry),
                    style: AppTextStyles.fieldValue,
                  ),
                  Text(
                    '${entry.actorName} · '
                    '${_when.format(entry.timestamp.toLocal())}',
                    style: AppType.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// The note shown at the top of the work order on the technician's phone.
class _NoteCard extends ConsumerStatefulWidget {
  const _NoteCard({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends ConsumerState<_NoteCard> with GuardsUnsavedWork {
  late final _note = TextEditingController(
    text: widget.workOrder.adminNotes ?? '',
  );
  bool _busy = false;

  /// Signed off: the note stays as the technician read it (2026-12-22).
  bool get _locked => widget.workOrder.status == WorkOrderStatus.completed;

  /// A note edited and not saved (2026-11-25).
  @override
  bool get hasUnsavedWork =>
      !_locked &&
      _note.text.trim() != (widget.workOrder.adminNotes ?? '').trim();

  @override
  void didUpdateWidget(covariant _NoteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final saved = widget.workOrder.adminNotes ?? '';
    // Follow a note saved elsewhere — a send-back writes one — unless
    // there are edits here.
    if ((oldWidget.workOrder.adminNotes ?? '') == _note.text) {
      _note.text = saved;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final text = _note.text.trim();
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .saveNote(widget.workOrder.id, text.isEmpty ? null : text);
    if (!mounted) return;
    setState(() => _busy = false);
    _report(context, result, 'Note saved. The technician sees it now.');
  }

  @override
  Widget build(BuildContext context) {
    if (_locked) {
      final note = widget.workOrder.adminNotes;
      return SectionCard(
        title: 'Note to the technician',
        subtitle: 'This work order is Completed; the note no longer changes.',
        child: Text(
          note ?? 'No note was left.',
          style: note == null
              ? AppType.bodySmall.copyWith(color: AppColors.textMuted)
              : AppTextStyles.fieldValue,
        ),
      );
    }
    final changed = _note.text.trim() != (widget.workOrder.adminNotes ?? '');
    return SectionCard(
      title: 'Note to the technician',
      subtitle: 'Shown at the top of the work order on their phone.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _note,
            enabled: !_busy,
            minLines: 2,
            maxLines: 5,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'e.g. Please finish before the 2 PM lab session.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: changed && !_busy ? _save : null,
              child: Text(_busy ? 'Saving…' : 'Save note'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The tasks, and adding one.
class _TasksCard extends ConsumerWidget {
  const _TasksCard({required this.workOrder, required this.open});

  final WorkOrder workOrder;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Tasks',
    subtitle: open
        ? 'The technician ticks these off on their phone, with photo proof.'
        : 'This work order is ${workOrder.status.title}; its tasks no '
              'longer change.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AsyncValueView<List<MaintenanceTask>>(
          value: ref.watch(workOrderTasksProvider(workOrder.id)),
          loadingHeight: 60,
          onRetry: () => ref.invalidate(workOrderTasksProvider(workOrder.id)),
          isEmpty: (tasks) => tasks.isEmpty,
          emptyIcon: Icons.checklist_rounded,
          emptyMessage: 'No tasks yet.',
          data: (tasks) => Column(
            children: [
              for (final task in tasks)
                _TaskRow(
                  task: task,
                  canDelete: open,
                  closed: !MyWork.isOpen(workOrder.status),
                ),
            ],
          ),
        ),
        if (open) ...[
          const Divider(height: 32),
          _AddTaskForm(workOrderId: workOrder.id),
        ],
      ],
    ),
  );
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({
    required this.task,
    required this.canDelete,
    required this.closed,
  });

  final MaintenanceTask task;
  final bool canDelete;

  /// The work order has left the technician (submitted or signed off),
  /// so a task they did not tick stays unticked (2026-12-22).
  final bool closed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unticked = closed && task.status != TaskStatus.completed;
    final overdue = !unticked && TaskDay.isOverdue(task, DateTime.now());
    final due = task.dueDate;
    final details = [
      if (due != null)
        '${overdue ? 'Overdue, due' : 'Due'} '
            '${DateFormat('MMM d').format(due.toLocal())}',
      unticked ? 'Not ticked off' : task.status.label,
      if (task.proofPhotoUrls.isNotEmpty)
        task.proofPhotoUrls.length == 1
            ? '1 proof photo'
            : '${task.proofPhotoUrls.length} proof photos',
    ];

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        switch (task.status) {
          _ when unticked => Icons.radio_button_unchecked_rounded,
          TaskStatus.pending => Icons.radio_button_unchecked_rounded,
          TaskStatus.inProgress => Icons.timelapse_rounded,
          TaskStatus.completed => Icons.check_circle_rounded,
        },
        // The status colours, not gold (2026-12-01).
        color: switch (task.status) {
          _ when unticked => AppColors.textMuted,
          TaskStatus.completed => AppColors.statusCompletedInk,
          TaskStatus.inProgress => AppColors.statusWorkingInk,
          TaskStatus.pending => AppColors.textMuted,
        },
      ),
      title: Text(
        task.title,
        style: AppTextStyles.fieldValue.copyWith(
          decoration: task.status == TaskStatus.completed
              ? TextDecoration.lineThrough
              : null,
        ),
      ),
      subtitle: Text(
        [?task.description, details.join(' · ')].join('\n'),
        style: AppType.bodySmall.copyWith(
          color: overdue ? AppColors.error : null,
        ),
      ),
      isThreeLine: task.description != null,
      trailing: canDelete && task.status != TaskStatus.completed
          ? IconButton(
              tooltip: 'Remove "${task.title}"',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final result = await ref
                    .read(workOrderDetailControllerProvider)
                    .deleteTask(task.id);
                if (context.mounted) {
                  _report(context, result, 'Task removed.');
                }
              },
            )
          : null,
    );
  }
}

class _AddTaskForm extends ConsumerStatefulWidget {
  const _AddTaskForm({required this.workOrderId});

  final String workOrderId;

  @override
  ConsumerState<_AddTaskForm> createState() => _AddTaskFormState();
}

class _AddTaskFormState extends ConsumerState<_AddTaskForm>
    with GuardsUnsavedWork {
  final _title = TextEditingController();
  final _description = TextEditingController();

  /// A task begun and not added (2026-11-25).
  @override
  bool get hasUnsavedWork =>
      _title.text.trim().isNotEmpty || _description.text.trim().isNotEmpty;

  /// Today, or the next working day when today is not one (2026-11-26).
  DateTime _due =
      WorkingDays.firstFrom(
        DateTime.now(),
        const {},
        last: DateTime.now().add(const Duration(days: 7)),
      ) ??
      DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  /// A working day only: no Saturday, Sunday or holiday (2026-11-26).
  Future<void> _pickDate() async {
    final picked = await pickSchedulingDay(
      context,
      ref,
      initial: _due,
      helpText: 'Due on',
    );
    if (picked != null && mounted) setState(() => _due = picked);
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .addTask(
          workOrderId: widget.workOrderId,
          title: _title.text,
          description: _description.text,
          // Noon on the day, so the day survives any time-zone shift.
          dueDate: DateTime(_due.year, _due.month, _due.day, 12),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.isSuccess) {
      _title.clear();
      _description.clear();
    }
    _report(context, result, 'Task added. The technician has been told.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('ADD A TASK', style: AppType.caps),
      const SizedBox(height: 8),
      TextField(
        controller: _title,
        enabled: !_busy,
        maxLength: TaskRepositoryImpl.titleLimit,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Task',
          hintText: 'e.g. Replace the switch cover',
          border: OutlineInputBorder(),
          counterText: '',
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _description,
        enabled: !_busy,
        maxLength: TaskRepositoryImpl.descriptionLimit,
        decoration: const InputDecoration(
          labelText: 'Details (optional)',
          border: OutlineInputBorder(),
          counterText: '',
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickDate,
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text('Due ${DateFormat('MMM d, y').format(_due)}'),
          ),
          FilledButton(
            onPressed: _busy || _title.text.trim().isEmpty ? null : _add,
            child: Text(_busy ? 'Adding…' : 'Add task'),
          ),
        ],
      ),
    ],
  );
}

/// Materials recorded while the work is open, and the tools borrowed for
/// it.
class _UsedCard extends ConsumerWidget {
  const _UsedCard({required this.workOrder, required this.open});

  final WorkOrder workOrder;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(personnelNamesProvider);
    final when = DateFormat('MMM d, h:mm a');
    final recorded = switch (ref.watch(
      recordedMaterialsProvider(workOrder.id),
    )) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <RecordedMaterial>[],
    };
    final loans = switch (ref.watch(workOrderLoansProvider(workOrder.id))) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <ToolLoan>[],
    };

    return SectionCard(
      title: 'Materials and tools',
      subtitle:
          'Recorded by the technician; materials come off stock when '
          'the accomplishment report is filed.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (open) ...[
            Text('RECORDED SO FAR', style: AppType.caps),
            const SizedBox(height: 6),
            if (recorded.isEmpty)
              Text('None.', style: AppType.bodySmall)
            else
              for (final material in recorded)
                Text(
                  '${formatQuantity(material.usage.quantityUsed)} '
                  '${material.usage.unitOfMeasurement} '
                  '${material.usage.itemName}',
                  style: AppTextStyles.fieldValue,
                ),
            const SizedBox(height: 16),
          ],
          Text('TOOLS', style: AppType.caps),
          const SizedBox(height: 6),
          if (loans.isEmpty)
            Text('None borrowed for it.', style: AppType.bodySmall)
          else
            for (final loan in loans)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${loan.toolName} — ${names[loan.borrowedBy] ?? 'a technician'}, '
                  '${when.format(loan.borrowedAt.toLocal())}'
                  '${loan.returnedAt == null ? ' · still out' : ' · returned ${when.format(loan.returnedAt!.toLocal())}, ${loan.conditionOnReturn?.label.toLowerCase()}'}',
                  style: AppTextStyles.fieldValue,
                ),
              ),
        ],
      ),
    );
  }
}

/// The accomplishment reports filed, newest first, and the review of the
/// latest (Objective 5.B).
class _AccomplishmentCard extends ConsumerWidget {
  const _AccomplishmentCard({required this.workOrder});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Accomplishment report',
    child: AsyncValueView<List<AccomplishmentReport>>(
      value: ref.watch(workOrderAccomplishmentsProvider(workOrder.id)),
      loadingHeight: 80,
      onRetry: () =>
          ref.invalidate(workOrderAccomplishmentsProvider(workOrder.id)),
      isEmpty: (reports) => reports.isEmpty,
      emptyIcon: Icons.assignment_turned_in_rounded,
      emptyMessage:
          'Not submitted yet. The technician files it from their phone when '
          'the work is done.',
      data: (reports) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final report in reports) ...[
            _ReportBody(
              report: report,
              workOrder: workOrder,
              isLatest: report == reports.first,
            ),
            if (report != reports.last) const Divider(height: 32),
          ],
        ],
      ),
    ),
  );
}

class _ReportBody extends ConsumerStatefulWidget {
  const _ReportBody({
    required this.report,
    required this.workOrder,
    required this.isLatest,
  });

  final AccomplishmentReport report;
  final WorkOrder workOrder;
  final bool isLatest;

  @override
  ConsumerState<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends ConsumerState<_ReportBody> {
  bool _busy = false;

  Future<void> _approve() async {
    setState(() => _busy = true);
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .review(reportId: widget.report.id, approve: true);
    if (!mounted) return;
    setState(() => _busy = false);
    _report(context, result, 'Signed off. The work order is completed.');
  }

  Future<void> _sendBack() async {
    final note = await showDialog<String>(
      context: context,
      builder: (context) => const _SendBackDialog(),
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(workOrderDetailControllerProvider)
        .review(reportId: widget.report.id, approve: false, note: note);
    if (!mounted) return;
    setState(() => _busy = false);
    _report(context, result, 'Sent back. The technician has been told.');
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final names = ref.watch(personnelNamesProvider);
    final when = DateFormat('MMM d, y · h:mm a');
    final reviewedAt = report.reviewedAt;
    final awaiting =
        widget.isLatest &&
        reviewedAt == null &&
        widget.workOrder.status == WorkOrderStatus.forReview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Submitted by ${names[report.submittedBy] ?? 'the technician'}, '
          '${when.format(report.submittedAt.toLocal())}',
          style: AppType.bodySmall,
        ),
        const SizedBox(height: 10),
        Text(report.completionNotes, style: AppTextStyles.fieldValue),
        if (report.photoUrls.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final url in report.photoUrls)
                PhotoThumbnail(
                  url: url,
                  width: 120,
                  height: 90,
                  semanticLabel: 'Photo of the finished work',
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text('MATERIALS USED', style: AppType.caps),
        const SizedBox(height: 4),
        if (report.materialsUsed.isEmpty)
          Text('None.', style: AppType.bodySmall)
        else ...[
          for (final material in report.materialsUsed)
            Text(
              '${formatQuantity(material.quantityUsed)} '
              '${material.unitOfMeasurement} ${material.itemName}',
              style: AppTextStyles.fieldValue,
            ),
          if (report.inventoryDeducted)
            Text(
              'Taken off stock when the report was filed.',
              style: AppType.bodySmall,
            ),
        ],
        // Issued (IN) / used / returned (OUT), as the job order form's
        // reconciliation (2026-12-05).
        if (widget.isLatest) _Reconciliation(workOrderId: widget.workOrder.id),
        const SizedBox(height: 16),
        if (awaiting)
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _approve,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Approve and sign off'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _sendBack,
                icon: const Icon(Icons.undo_rounded),
                label: const Text('Send back for rework'),
              ),
            ],
          )
        else if (reviewedAt != null)
          Text(
            '${widget.isLatest && widget.workOrder.status == WorkOrderStatus.completed ? 'Signed off' : 'Reviewed'} '
            '${when.format(reviewedAt.toLocal())}.',
            style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

/// Why the work goes back: shown to the technician at the top of the work
/// order.
/// The materials GSU issued for the job, each with what was used and
/// returned. Nothing when nothing was issued.
class _Reconciliation extends ConsumerWidget {
  const _Reconciliation({required this.workOrderId});

  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issued = switch (ref.watch(
      materialReconciliationProvider(workOrderId),
    )) {
      AsyncData(value: Success(:final value)) => [
        for (final balance in value)
          if (balance.issued > 0) balance,
      ],
      _ => const <MaterialBalance>[],
    };
    if (issued.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MATERIALS RECONCILIATION', style: AppType.caps),
          const SizedBox(height: 4),
          for (final balance in issued)
            Text(
              '${balance.itemName}: issued (IN) '
              '${QuantityFormat.withUnit(balance.issued, balance.unitOfMeasurement)}'
              ' · used ${QuantityFormat.amount(balance.used)}'
              ' · returned (OUT) ${QuantityFormat.amount(balance.returned)}',
              style: AppTextStyles.fieldValue,
            ),
        ],
      ),
    );
  }
}

class _SendBackDialog extends StatefulWidget {
  const _SendBackDialog();

  @override
  State<_SendBackDialog> createState() => _SendBackDialogState();
}

class _SendBackDialogState extends State<_SendBackDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Send back for rework?'),
    content: SizedBox(
      width: 420,
      child: TextField(
        controller: _note,
        autofocus: true,
        maxLines: 3,
        maxLength: 500,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'What still needs doing',
          hintText: 'Shown to the technician at the top of the work order',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _note.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop(_note.text.trim()),
        child: const Text('Send back'),
      ),
    ],
  );
}
