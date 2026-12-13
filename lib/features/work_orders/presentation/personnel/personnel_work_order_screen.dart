import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/task_status.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../../core/navigation/unsaved_work.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/feedback_states.dart';
import '../../../../core/widgets/form_box_line.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../../shells/personnel/personnel_shell.dart';
import '../../../accomplishment/data/models/accomplishment_report.dart';
import '../../../accomplishment/data/models/material_usage.dart';
import '../../../accomplishment/data/models/recorded_material.dart';
import '../../../accomplishment/data/repositories/accomplishment_report_repository_impl.dart';
import '../../../accomplishment/presentation/material_sheets.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../../../damage_reports/presentation/report_providers.dart';
import '../../../inventory/data/models/allocated_material.dart';
import '../../../tasks/data/models/maintenance_task.dart';
import '../../../tasks/presentation/widgets/task_tiles.dart';
import '../../../tools/data/models/tool_request.dart';
import '../../../tools/presentation/tool_sheets.dart';
import '../../data/models/work_order.dart';
import 'personnel_providers.dart';
import 'personnel_work_controller.dart';
import 'widgets/personnel_widgets.dart';
import 'widgets/safety_check_sheet.dart';
import 'widgets/workflow_cards.dart';

/// One work order in the personnel app (Objectives 5.A–5.C; manuscript
/// Figure 25, Chris's export Group 42): its status, GSU's note, the place
/// and the damage, its tasks, the materials and tools used on it, and the
/// accomplishment report — written here, and shown once filed.
///
/// Departures from the frame, flagged: "Materials Assigned" is the
/// materials recorded as used (pre-assignment and "Request Additional
/// Materials" belong to Objective 6), and the tasks and tools cards are
/// additions the frame has no room for.
class PersonnelWorkOrderScreen extends ConsumerWidget {
  const PersonnelWorkOrderScreen({required this.workOrderId, super.key});

  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AsyncValueView<WorkOrder>(
        value: ref.watch(personnelWorkOrderProvider(workOrderId)),
        onRetry: () => ref.invalidate(personnelWorkOrderProvider(workOrderId)),
        data: (workOrder) => _Detail(workOrder: workOrder),
      );
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.workOrder});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = MyWork.isOpen(workOrder.status);
    final reports = switch (ref.watch(
      myAccomplishmentReportsProvider(workOrder.id),
    )) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <AccomplishmentReport>[],
    };
    final latest = reports.isEmpty ? null : reports.first;
    final note = workOrder.adminNotes;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, personnelBottomInset(context)),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go(RoutePaths.personnelDashboard),
              icon: Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
              ),
            ),
            Expanded(
              child: Text(
                DisplayId.workOrder(workOrder.id),
                style: AppType.mono.copyWith(fontSize: 14),
              ),
            ),
          ],
        ),
        _StatusCard(workOrder: workOrder, latest: latest),
        if (note != null) ...[
          const SizedBox(height: 16),
          _NoteBanner(note: note),
        ],
        const SizedBox(height: 16),
        // In the Work Order Form's order (2026-12-13): the request, Work
        // Description, the tasks, Materials and Tools Reconciliation,
        // Work Details (last, with Mark Complete), then the signatures.
        _WorkOrderCard(workOrder: workOrder),
        // What the technician found (2026-12-05): from the start of the
        // work on.
        if (workOrder.status != WorkOrderStatus.pending ||
            workOrder.isDiagnosed) ...[
          const SizedBox(height: 16),
          DiagnosisCard(workOrder: workOrder),
        ],
        const SizedBox(height: 16),
        // Tasks wait while the work is on hold: the database refuses them.
        _TasksCard(
          workOrder: workOrder,
          open: open && workOrder.status != WorkOrderStatus.onHold,
        ),
        const SizedBox(height: 24),
        const _ReconciliationHeading(),
        if (open) ...[
          const SizedBox(height: 12),
          _PreassignedCard(workOrder: workOrder),
        ],
        IssuedMaterialsCard(workOrder: workOrder),
        const SizedBox(height: 16),
        _MaterialsCard(workOrder: workOrder, open: open, latest: latest),
        const SizedBox(height: 16),
        _ToolsCard(workOrder: workOrder, open: open),
        if (workOrder.status == WorkOrderStatus.inProgress) ...[
          const SizedBox(height: 16),
          _CompletionForm(workOrder: workOrder),
        ],
        if (latest != null) ...[
          const SizedBox(height: 16),
          _SubmittedReport(report: latest, workOrder: workOrder),
        ],
        const SizedBox(height: 16),
        _SignOffCard(workOrder: workOrder, latest: latest),
      ],
    );
  }
}

/// The status pill, when it happened, the form's start and finish times,
/// and Start work (Group 42).
class _StatusCard extends ConsumerStatefulWidget {
  const _StatusCard({required this.workOrder, this.latest});

  final WorkOrder workOrder;

  /// The technician's latest accomplishment report, if any: when it was
  /// filed is when the work finished.
  final AccomplishmentReport? latest;

  @override
  ConsumerState<_StatusCard> createState() => _StatusCardState();
}

class _StatusCardState extends ConsumerState<_StatusCard> {
  bool _busy = false;

  Future<void> _start() async {
    // THINK SAFETY!!! first, as on the Work Order Form (2026-12-13).
    final ready = await confirmSafetyCheck(context, widget.workOrder.category);
    if (!ready || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(personnelWorkControllerProvider)
        .startWork(widget.workOrder.id);
    if (!mounted) return;
    setState(() => _busy = false);
    reportOutcome(
      context,
      result,
      success: 'Work started. The requestor has been told.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final workOrder = widget.workOrder;
    final when = DateFormat('MMM d, h:mm a');
    // The status's own colour and icon, as on its chip in the console
    // (2026-12-01); white on the ink.
    final look = StatusLook.ofWorkOrder(workOrder.status);
    final (icon, color) = (look.icon, look.ink);
    final due = switch (workOrder.scheduledFor) {
      final day? => 'Due ${DateFormat('MMM d').format(day.toLocal())}',
      null => null,
    };
    final detail = switch (workOrder.status) {
      WorkOrderStatus.pending =>
        'Assigned ${when.format(workOrder.createdAt.toLocal())}'
            '${due == null ? '' : ' · $due'}',
      // When it started is in the times just below (2026-12-13).
      WorkOrderStatus.inProgress => due,
      // The reason is in the notice just below (2026-12-05).
      WorkOrderStatus.onHold => switch (workOrder.heldAt) {
        final at? => 'On hold since ${when.format(at.toLocal())}',
        null => 'On hold',
      },
      WorkOrderStatus.forReview => 'Submitted — waiting for GSU to sign it off',
      WorkOrderStatus.completed =>
        'Signed off ${when.format((workOrder.completedAt ?? workOrder.updatedAt).toLocal())}',
    };

    return PersonnelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon: icon, color: color, size: 48),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The status in words, in its colour: never colour
                    // alone.
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: look.fill,
                        borderRadius: AppRadius.pill,
                      ),
                      child: Text(
                        workStatusLabel(workOrder.status).toUpperCase(),
                        style: AppType.caps.copyWith(
                          color: color,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(workOrder.title, style: AppType.title),
                    if (detail != null) Text(detail, style: AppType.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _FormTimes(
            started: workOrder.startedAt,
            // Finished when the work was filed for sign-off; gone again if
            // GSU sends it back. The Work Order Form prints the same time.
            finished:
                workOrder.status == WorkOrderStatus.forReview ||
                    workOrder.status == WorkOrderStatus.completed
                ? widget.latest?.submittedAt
                : null,
          ),
          if (workOrder.status == WorkOrderStatus.inProgress ||
              workOrder.status == WorkOrderStatus.onHold) ...[
            const SizedBox(height: AppSpacing.lg),
            HoldControls(workOrder: workOrder),
          ],
          if (workOrder.status == WorkOrderStatus.pending) ...[
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _busy ? null : _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(_busy ? 'Starting…' : 'Start work'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// When the work started and finished, side by side (2026-12-13): the
/// times that go in the Work Order Form's Date/Time Started and Time
/// Finished boxes, so the technician sees them as they are recorded.
class _FormTimes extends StatelessWidget {
  const _FormTimes({required this.started, required this.finished});

  final DateTime? started;
  final DateTime? finished;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: AppRadius.medium,
    ),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _FormTime(label: 'STARTED', at: started),
          ),
          VerticalDivider(width: AppSpacing.xl, color: AppColors.border),
          Expanded(
            child: _FormTime(label: 'FINISHED', at: finished),
          ),
        ],
      ),
    ),
  );
}

class _FormTime extends StatelessWidget {
  const _FormTime({required this.label, required this.at});

  final String label;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final value = switch (at) {
      final time? => DateFormat('MMM d, h:mm a').format(time.toLocal()),
      null => 'Not yet',
    };
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: AppType.caps),
          const SizedBox(height: 2),
          Text(
            value,
            style: at == null
                ? AppType.bodySmall
                : AppType.label.copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// The administrator's note, pale gold with a gold edge (Group 42).
class _NoteBanner extends StatelessWidget {
  const _NoteBanner({required this.note});

  final String note;

  @override
  // The design system's notice (2026-12-05).
  Widget build(BuildContext context) => InlineNotice(
    tone: NoticeTone.warning,
    icon: Icons.campaign_rounded,
    title: 'Note from GSU',
    message: note,
  );
}

/// The report a work order came from, once loaded; null while it loads,
/// or when there is none.
DamageReport? _reportOf(WidgetRef ref, WorkOrder workOrder) {
  if (workOrder.reportIds.isEmpty) return null;
  return switch (ref.watch(reportByIdProvider(workOrder.reportIds.first))) {
    AsyncData(value: Success(:final value)) => value,
    _ => null,
  };
}

/// WORK ORDER (2026-12-13): the request half of GSU's Work Order Form, in
/// its names and order and the gold-edged card of the faculty app's Work
/// Order Request: who asked and when, the classroom or office, the date
/// needed; then the damage type and priority, the Problem and its photos.
/// Was the place card (Group 42), with the same information.
class _WorkOrderCard extends ConsumerWidget {
  const _WorkOrderCard({required this.workOrder});

  final WorkOrder workOrder;

  static final DateFormat _day = DateFormat('EEE, MMM d, y');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = _reportOf(ref, workOrder);
    // As the printed form fills its Classroom/Office box.
    final place = report?.locationDescription ?? workOrder.facilityName;

    return PersonnelCard(
      edge: AppColors.accentGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('WORK ORDER', style: AppType.caps),
          ),
          const SizedBox(height: 10),
          if (report != null) ...[
            FormBoxLine(label: 'Requested by', value: report.reporterName),
            const SizedBox(height: 6),
            FormBoxLine(
              label: 'Date requested',
              value: _day.format(report.submittedAt.toLocal()),
            ),
            const SizedBox(height: 6),
          ],
          FormBoxLine(
            label: 'Classroom/Office',
            value: place ?? 'Not recorded',
          ),
          // A calendar day, kept at UTC midnight: not moved to local time.
          if (report?.dateNeeded case final needed?) ...[
            const SizedBox(height: 6),
            FormBoxLine(label: 'Date needed', value: _day.format(needed)),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PersonnelChip(
                workOrder.category.label,
                background: CategoryChip.colorsOf(workOrder.category)
                    .background,
                foreground: CategoryChip.colorsOf(workOrder.category)
                    .foreground,
                icon: CategoryChip.iconOf(workOrder.category),
              ),
              PriorityTag(workOrder.priority),
            ],
          ),
          const Divider(height: 28),
          // The requestor's Problem, as the Work Order Form names it
          // (2026-12-13).
          Text('PROBLEM', style: AppType.caps),
          const SizedBox(height: 6),
          Text(workOrder.description, style: AppType.bodyLarge),
          if (report != null && report.photoUrls.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('PHOTOS FROM THE REPORT', style: AppType.caps),
            const SizedBox(height: 8),
            ProofThumbnails(urls: report.photoUrls),
          ],
        ],
      ),
    );
  }
}

/// MATERIALS AND TOOLS RECONCILIATION (2026-12-13): the Work Order Form's
/// heading, over the material and tool cards below it, with what the
/// form's three columns mean on this page.
class _ReconciliationHeading extends StatelessWidget {
  const _ReconciliationHeading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'MATERIALS AND TOOLS RECONCILIATION',
            style: AppType.caps.copyWith(color: AppColors.textStrong),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'On the form, IN is what GSU issued you, USED is what the job '
          'used, and OUT is what you returned.',
          style: AppType.bodySmall,
        ),
      ],
    ),
  );
}

/// How far a sign-off step has got.
enum _Stage { done, waiting, problem, later }

/// SIGN-OFF (2026-12-13): the Work Order Form's signature row — Requested
/// by, Assigned to, Inspected by, Conformed by — showing where each
/// stands. GSU and the requester are named by their part, so no other
/// account is looked up.
class _SignOffCard extends ConsumerWidget {
  const _SignOffCard({required this.workOrder, required this.latest});

  final WorkOrder workOrder;
  final AccomplishmentReport? latest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = _reportOf(ref, workOrder);
    final day = DateFormat('MMM d');
    final others = workOrder.assignedPersonnelIds.length - 1;
    final requester = report?.reporterName ?? 'The requester';

    final (inspected, inspectedStage) = switch (workOrder.status) {
      WorkOrderStatus.completed => (
        'GSU · Signed off ${day.format((latest?.reviewedAt ?? workOrder.completedAt ?? workOrder.updatedAt).toLocal())}',
        _Stage.done,
      ),
      WorkOrderStatus.forReview => ('GSU · Checking your work', _Stage.waiting),
      _ => ('GSU · After you mark it complete', _Stage.later),
    };
    final (conformed, conformedStage) = switch (report?.requestorConfirmation) {
      RepairConfirmation.fixed when report!.confirmedAutomatically => (
        '$requester · Confirmed automatically',
        _Stage.done,
      ),
      RepairConfirmation.fixed => ('$requester · Confirmed fixed', _Stage.done),
      RepairConfirmation.notFixed => (
        '$requester · Says it is not fixed',
        _Stage.problem,
      ),
      null when workOrder.status == WorkOrderStatus.completed => (
        '$requester · Waiting for them to confirm',
        _Stage.waiting,
      ),
      null => ('$requester · After GSU signs off', _Stage.later),
    };

    return PersonnelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Sign-off', style: AppType.title),
          ),
          const SizedBox(height: 2),
          Text(
            "The Work Order Form's signatures, and where each stands.",
            style: AppType.bodySmall,
          ),
          const SizedBox(height: 12),
          _SignOffLine(
            label: 'Requested by',
            value: report?.reporterName ?? '…',
            stage: _Stage.done,
          ),
          _SignOffLine(
            label: 'Assigned to',
            value: switch (others) {
              <= 0 => 'You',
              1 => 'You and 1 other',
              _ => 'You and $others others',
            },
            stage: _Stage.done,
          ),
          _SignOffLine(
            label: 'Inspected by',
            value: inspected,
            stage: inspectedStage,
          ),
          _SignOffLine(
            label: 'Conformed by',
            value: conformed,
            stage: conformedStage,
            last: true,
          ),
        ],
      ),
    );
  }
}

/// One signature on the Sign-off card: its box, who, and a mark for where
/// it stands. The words carry the state; the mark repeats it.
class _SignOffLine extends StatelessWidget {
  const _SignOffLine({
    required this.label,
    required this.value,
    required this.stage,
    this.last = false,
  });

  final String label;
  final String value;
  final _Stage stage;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (stage) {
      _Stage.done => (Icons.check_circle_rounded, AppColors.success),
      _Stage.waiting => (Icons.schedule_rounded, AppColors.warning),
      _Stage.problem => (Icons.error_rounded, AppColors.danger),
      _Stage.later => (
        Icons.radio_button_unchecked_rounded,
        AppColors.textMuted,
      ),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 8),
      child: FormBoxLine(
        label: label,
        value: value,
        valueStyle: stage == _Stage.later
            ? AppType.body.copyWith(color: AppColors.textMuted)
            : null,
        trailing: ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
      ),
    );
  }
}

/// A white card with a title and an optional action in its corner.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.icon,
    this.action,
  });

  final String title;
  final IconData? icon;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => PersonnelCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: AppType.title),
              ),
            ),
            if (icon case final glyph?)
              Icon(glyph, color: AppColors.textMuted, size: 22),
          ],
        ),
        const SizedBox(height: 12),
        child,
        if (action case final button?) ...[const SizedBox(height: 12), button],
      ],
    ),
  );
}

/// The work order's tasks — the admin adds them, the technician ticks
/// them (Objective 5.A).
class _TasksCard extends ConsumerWidget {
  const _TasksCard({required this.workOrder, required this.open});

  final WorkOrder workOrder;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = switch (ref.watch(myTasksProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final task in value)
          if (task.workOrderId == workOrder.id) task,
      ],
      _ => null,
    };
    final done = tasks
        ?.where((task) => task.status == TaskStatus.completed)
        .length;

    return _Section(
      title: tasks == null
          ? 'Tasks'
          : 'Tasks · ${done ?? 0} of ${tasks.length} done',
      icon: Icons.checklist_rounded,
      child: switch (tasks) {
        null => const LinearProgressIndicator(minHeight: 2),
        [] => Text(
          'No tasks on this work order.',
          style: AppTextStyles.personnelCardBody,
        ),
        final list => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final task in list) ...[
              TaskTile(task: task, readOnly: !open, opensWorkOrder: false),
              if (task != list.last) const SizedBox(height: 8),
            ],
          ],
        ),
      },
    );
  }
}

/// The materials recorded as used (5.C) — or, once filed, those the
/// report deducted.
/// What GSU has set aside for the job, and the way to ask for more
/// (Objective 6.B; the full list and the requests are Group 43's page).
class _PreassignedCard extends ConsumerWidget {
  const _PreassignedCard({required this.workOrder});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Section(
    title: 'Pre-assigned Materials',
    icon: Icons.assignment_rounded,
    action: _GoldOutlineButton(
      icon: Icons.playlist_add_rounded,
      label: 'Request Materials',
      onPressed: () =>
          context.push(RoutePaths.personnelWorkOrderMaterialsFor(workOrder.id)),
    ),
    child: AsyncValueView<List<AllocatedMaterial>>(
      value: ref.watch(allocatedMaterialsProvider(workOrder.id)),
      loadingHeight: 40,
      onRetry: () => ref.invalidate(allocatedMaterialsProvider(workOrder.id)),
      isEmpty: (list) => list.isEmpty,
      // One line, like Tools With You (2026-12-10): the big empty state
      // made the card taller than any list it shows.
      empty: Text(
        'Nothing set aside by GSU. Request what the job needs; approved '
        'materials appear here.',
        style: AppTextStyles.personnelCardBody,
      ),
      data: (list) => Column(
        children: [
          for (final material in list)
            _MaterialRow(
              name: material.line.itemName,
              amount:
                  '${formatQuantity(material.line.quantity)} '
                  '${material.line.unitOfMeasurement}',
            ),
        ],
      ),
    ),
  );
}

class _MaterialsCard extends ConsumerWidget {
  const _MaterialsCard({
    required this.workOrder,
    required this.open,
    required this.latest,
  });

  final WorkOrder workOrder;
  final bool open;
  final AccomplishmentReport? latest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!open) {
      final used = latest?.materialsUsed ?? const <MaterialUsage>[];
      return _Section(
        title: 'Materials Used',
        icon: Icons.inventory_2_rounded,
        child: used.isEmpty
            ? Text(
                'No materials were recorded.',
                style: AppTextStyles.personnelCardBody,
              )
            : Column(
                children: [
                  for (final material in used)
                    _MaterialRow(
                      name: material.itemName,
                      amount:
                          '${formatQuantity(material.quantityUsed)} '
                          '${material.unitOfMeasurement}',
                    ),
                ],
              ),
      );
    }

    return _Section(
      title: 'Materials Used',
      icon: Icons.inventory_2_rounded,
      action: _GoldOutlineButton(
        icon: Icons.add_shopping_cart_rounded,
        label: 'Record Material',
        onPressed: () =>
            showRecordMaterialSheet(context, workOrderId: workOrder.id),
      ),
      child: AsyncValueView<List<RecordedMaterial>>(
        value: ref.watch(recordedMaterialsProvider(workOrder.id)),
        loadingHeight: 40,
        onRetry: () => ref.invalidate(recordedMaterialsProvider(workOrder.id)),
        isEmpty: (list) => list.isEmpty,
        empty: Text(
          'None yet. Record what you use, or scan its code with the gold '
          'button; it comes off stock when you submit.',
          style: AppTextStyles.personnelCardBody,
        ),
        data: (list) => Column(
          children: [
            for (final material in list)
              _MaterialRow(
                name: material.usage.itemName,
                amount:
                    '${formatQuantity(material.usage.quantityUsed)} '
                    '${material.usage.unitOfMeasurement}',
                onEdit: () => _edit(context, ref, material),
                onRemove: () => _remove(context, ref, material),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    RecordedMaterial material,
  ) => editRecordedMaterial(
    context,
    ref,
    workOrderId: workOrder.id,
    material: material,
  );

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    RecordedMaterial material,
  ) => removeRecordedMaterial(
    context,
    ref,
    workOrderId: workOrder.id,
    material: material,
  );
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({
    required this.name,
    required this.amount,
    this.onEdit,
    this.onRemove,
  });

  final String name;
  final String amount;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onEdit,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: AppTextStyles.personnelSubtitle.copyWith(
                color: AppColors.personnelTitle,
              ),
            ),
          ),
          Text(
            amount,
            style: AppTextStyles.personnelSubtitle.copyWith(
              color: AppColors.trackingAccentText,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove $name',
              onPressed: onRemove,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.personnelBody,
              ),
            ),
        ],
      ),
    ),
  );
}

/// The tools borrowed for this work order and still out (5.C).
class _ToolsCard extends ConsumerWidget {
  const _ToolsCard({required this.workOrder, required this.open});

  final WorkOrder workOrder;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = switch (ref.watch(myToolLoansProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final loan in value)
          if (loan.workOrderId == workOrder.id) loan,
      ],
      _ => null,
    };
    if (!open && (loans == null || loans.isEmpty)) {
      return const SizedBox.shrink();
    }
    final requests = switch (ref.watch(myToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <ToolRequest>[],
    };
    // Returns asked for or scanned, by the loan they would close.
    final returnRequests = {
      for (final request in requests)
        if (request.isOpen && request.kind == ToolRequestKind.checkIn)
          request.loanId!: request,
    };
    // Tools scanned to borrow for this work, waiting for GSU to confirm
    // handing them over (2026-12-13).
    final awaitingGsu = [
      for (final request in requests)
        if (request.isScanned &&
            request.kind == ToolRequestKind.checkOut &&
            request.workOrderId == workOrder.id)
          request,
    ];

    return _Section(
      title: 'Tools With You',
      icon: Icons.handyman_rounded,
      action: open
          // Borrowed by scanning the tool (2026-11-16): the scan is the
          // record that this tool, and no other, changed hands.
          ? _GoldOutlineButton(
              icon: Icons.qr_code_scanner_rounded,
              label: 'Scan to Borrow a Tool',
              onPressed: () =>
                  scanToBorrow(context, ref, workOrderId: workOrder.id),
            )
          : null,
      child: switch (loans) {
        null => const LinearProgressIndicator(minHeight: 2),
        [] when awaitingGsu.isNotEmpty => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final request in awaitingGsu) ...[
              ToolRequestCard(request: request),
              const SizedBox(height: 8),
            ],
          ],
        ),
        [] => Text(
          'None borrowed for this work order.',
          style: AppTextStyles.personnelCardBody,
        ),
        // One row each, with a ⋮ (2026-12-05): return by scanning,
        // report a problem, details. No scan button on every row.
        final list => Column(
          children: [
            for (final request in awaitingGsu) ...[
              ToolRequestCard(request: request),
              const SizedBox(height: 8),
            ],
            for (final loan in list)
              ToolLoanRow(
                loan: loan,
                returnRequest: returnRequests[loan.id],
                onActions: () => showToolLoanActions(
                  context,
                  ref,
                  loan,
                  returnRequest: returnRequests[loan.id],
                ),
              ),
          ],
        ),
      },
    );
  }
}

/// "Request Additional Materials" in the frame's style: gold outline,
/// full width (Group 42).
class _GoldOutlineButton extends StatelessWidget {
  const _GoldOutlineButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.accentGold,
      side: const BorderSide(color: AppColors.accentGold, width: 2),
      minimumSize: const Size.fromHeight(48),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
      textStyle: AppTextStyles.personnelCardTitle.copyWith(fontSize: 15),
    ),
  );
}

/// Completion Notes and Mark Complete (Group 42): the accomplishment
/// report (5.B).
///
/// No Photo Evidence of its own since 2026-12-10 (the GSU administrator's
/// request): the worker took the same pictures twice, once as a task's
/// Upload Proof and again here. The report now carries the proof photos
/// uploaded on this work order's tasks, up to the five a report holds,
/// and waits for at least one, as the database does.
class _CompletionForm extends ConsumerStatefulWidget {
  const _CompletionForm({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_CompletionForm> createState() => _CompletionFormState();
}

class _CompletionFormState extends ConsumerState<_CompletionForm>
    with GuardsUnsavedWork {
  final _notes = TextEditingController();

  /// Notes for the completion report, not yet submitted (2026-11-25).
  @override
  bool get hasUnsavedWork => _notes.text.trim().isNotEmpty;

  /// Reserved on the first attempt and kept for retries, so a submission
  /// that reached the server is not filed twice.
  String? _reportId;
  bool _busy = false;
  String? _error;

  static const int _maxPhotos = AccomplishmentReportRepositoryImpl.maxPhotos;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit(
    List<RecordedMaterial> materials,
    int openTasks,
    List<String> proofs,
  ) async {
    final notes = _notes.text.trim();
    if (notes.isEmpty || proofs.isEmpty) {
      setState(
        () => _error = notes.isEmpty
            ? 'Describe the work that was done.'
            : 'Upload proof on a task first: GSU needs at least one photo '
                  'of the finished work.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark complete?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your report goes to GSU for sign-off, and the requestor is '
              'told the work is done.',
            ),
            const SizedBox(height: 12),
            Text(_proofLine(proofs.length)),
            if (materials.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('These come off stock:'),
              for (final material in materials)
                Text(
                  '• ${formatQuantity(material.usage.quantityUsed)} '
                  '${material.usage.unitOfMeasurement} '
                  '${material.usage.itemName}',
                ),
            ],
            if (openTasks > 0) ...[
              const SizedBox(height: 12),
              Text(
                openTasks == 1
                    ? '1 task is not ticked off.'
                    : '$openTasks tasks are not ticked off.',
                style: TextStyle(color: AppColors.personnelUrgentText),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final reportId = _reportId ??= ref
        .read(accomplishmentReportRepositoryProvider)
        .newReportId();
    final result = await ref
        .read(personnelWorkControllerProvider)
        .submitAccomplishment(
          reportId: reportId,
          workOrderId: widget.workOrder.id,
          completionNotes: notes,
          photoUrls: proofs,
          materialsUsed: [for (final material in materials) material.usage],
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        showPersonnelMessage(
          context,
          'Report submitted. GSU will review it and sign it off.',
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  /// What goes with the report, in the confirmation.
  static String _proofLine(int count) => count == 1
      ? 'The proof photo from your task goes with it.'
      : 'The $count proof photos from your tasks go with it.';

  @override
  Widget build(BuildContext context) {
    final materials = switch (ref.watch(
      recordedMaterialsProvider(widget.workOrder.id),
    )) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <RecordedMaterial>[],
    };
    final tasks = switch (ref.watch(myTasksProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final task in value)
          if (task.workOrderId == widget.workOrder.id) task,
      ],
      _ => const <MaintenanceTask>[],
    };
    final openTasks = tasks
        .where((task) => task.status != TaskStatus.completed)
        .length;
    // Every proof photo on this work order's tasks, each once, in the
    // tasks' order; the report holds five.
    final allProofs = {for (final task in tasks) ...task.proofPhotoUrls}
        .toList(growable: false);
    final proofs = allProofs.take(_maxPhotos).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The completion notes, under the Work Order Form's name for the
        // box they fill, Work Details (2026-12-13).
        _Section(
          title: 'Work Details',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('What you did to fix it', style: AppType.bodySmall),
              const SizedBox(height: 8),
              TextField(
                controller: _notes,
                enabled: !_busy,
                minLines: 4,
                maxLines: 8,
                maxLength: AccomplishmentReportRepositoryImpl.notesLimit,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  hintText:
                      'e.g. Replaced both ballasts and tested the lights.',
                  filled: true,
                  fillColor: AppColors.personnelNotesFill,
                  counterText: '',
                  border: const OutlineInputBorder(
                    borderRadius: AppRadius.large,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              // The photos come from the tasks' Upload Proof (2026-12-10),
              // shown here so the worker sees what GSU will get.
              const SizedBox(height: 16),
              Text('PROOF PHOTOS', style: AppType.caps),
              const SizedBox(height: 8),
              if (proofs.isEmpty)
                const InlineNotice(
                  key: ValueKey('completion-needs-proof'),
                  tone: NoticeTone.warning,
                  message:
                      'None yet. Use Upload Proof on a task above: GSU needs '
                      'at least one photo of the finished work.',
                )
              else ...[
                ProofThumbnails(
                  key: const ValueKey('completion-proofs'),
                  urls: proofs,
                  size: 56,
                ),
                const SizedBox(height: 8),
                Text(
                  allProofs.length > _maxPhotos
                      ? 'The first $_maxPhotos of your ${allProofs.length} '
                            'proof photos go with this report, the most it '
                            'holds. All of them stay on their tasks.'
                      : proofs.length == 1
                      ? 'The proof photo from your task goes with this '
                            'report.'
                      : 'The ${proofs.length} proof photos from your tasks go '
                            'with this report.',
                  key: const ValueKey('completion-proof-line'),
                  style: AppTextStyles.personnelCardBody.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_error case final message?) ...[
          const SizedBox(height: 12),
          Text(
            message,
            style: AppTextStyles.personnelCardBody.copyWith(
              color: AppColors.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        // The diagnosis first (2026-12-05): the database refuses work
        // filed without one.
        if (!widget.workOrder.isDiagnosed) ...[
          const SizedBox(height: 16),
          const InlineNotice(
            tone: NoticeTone.warning,
            message:
                'Record the work description above before you mark the work '
                'complete: GSU needs to know what you found.',
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || !widget.workOrder.isDiagnosed || proofs.isEmpty
              ? null
              : () => _submit(materials, openTasks, proofs),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_circle_rounded),
          label: Text(_busy ? 'Submitting…' : 'Mark Complete'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryFill,
            foregroundColor: AppColors.onPrimary,
            minimumSize: const Size.fromHeight(56),
            textStyle: AppTextStyles.personnelSection.copyWith(
              color: Colors.white,
            ),
            shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
          ),
        ),
        // The rest of the form in plain words (2026-12-13): Inspected
        // by, then Conformed by and the rating.
        const SizedBox(height: 10),
        Semantics(
          label:
              'After you mark it complete, GSU inspects it, then the '
              'requester confirms and rates it.',
          excludeSemantics: true,
          child: Text(
            'After you mark it complete: GSU inspects it → the requester '
            'confirms and rates it',
            textAlign: TextAlign.center,
            style: AppType.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// The latest accomplishment report filed, and where its review stands
/// (5.B).
class _SubmittedReport extends StatelessWidget {
  const _SubmittedReport({required this.report, required this.workOrder});

  final AccomplishmentReport report;
  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('MMM d, h:mm a');
    final reviewedAt = report.reviewedAt;
    final verdict = switch ((reviewedAt, workOrder.status)) {
      (null, _) => 'Waiting for GSU to sign it off.',
      (final at?, WorkOrderStatus.completed) =>
        'Signed off ${when.format(at.toLocal())}.',
      (final at?, _) =>
        'Sent back ${when.format(at.toLocal())} — see GSU\'s note above.',
    };

    return _Section(
      title: 'Accomplishment Report',
      icon: Icons.assignment_turned_in_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Submitted ${when.format(report.submittedAt.toLocal())}. $verdict',
            style: AppTextStyles.personnelCardBody,
          ),
          const SizedBox(height: 12),
          Text(
            report.completionNotes,
            style: AppTextStyles.personnelSubtitle.copyWith(
              color: AppColors.personnelTitle,
            ),
          ),
          if (report.photoUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            ProofThumbnails(urls: report.photoUrls),
          ],
        ],
      ),
    );
  }
}
