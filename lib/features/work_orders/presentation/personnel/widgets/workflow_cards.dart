import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_typography.dart';
import '../../../../../core/enums/work_order_status.dart';
import '../../../../../core/utils/quantity_format.dart';
import '../../../../../core/utils/result.dart';
import '../../../../../core/widgets/action_sheet.dart';
import '../../../../../core/widgets/feedback_states.dart';
import '../../../../../core/widgets/text_entry_sheet.dart';
import '../../../../inventory/data/models/material_balance.dart';
import '../../../data/models/work_order.dart';
import '../../workflow_controller.dart';
import 'personnel_widgets.dart';

/// The steps GSU's job order form adds to the technician's work order
/// (2026-12-05): the diagnosis, putting the work on hold and resuming it,
/// and returning the material that was not used.

/// Asks for the diagnosis and records it.
Future<void> recordDiagnosis(
  BuildContext context,
  WidgetRef ref,
  WorkOrder workOrder,
) async {
  final saved = await showTextEntrySheet(
    context,
    title: workOrder.isDiagnosed ? 'Change the diagnosis' : 'Diagnosis',
    intro:
        'What you found: the cause of the damage. GSU and the requestor see '
        'it on the report.',
    label: 'What you found',
    hint: 'e.g. Two ballasts are burnt out; the wiring is fine.',
    initial: workOrder.diagnosis,
    maxLength: 1000,
    submitLabel: 'Save diagnosis',
    onSubmit: (text) => ref
        .read(workflowControllerProvider)
        .recordDiagnosis(workOrder.id, text),
  );
  if (saved && context.mounted) {
    showPersonnelMessage(context, 'Diagnosis saved.');
  }
}

/// The diagnosis on the work order, and the way to record or change it.
class DiagnosisCard extends ConsumerWidget {
  const DiagnosisCard({required this.workOrder, super.key});

  final WorkOrder workOrder;

  bool get _editable =>
      workOrder.status == WorkOrderStatus.inProgress ||
      workOrder.status == WorkOrderStatus.onHold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diagnosis = workOrder.diagnosis;
    final at = workOrder.diagnosedAt;
    return PersonnelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PersonnelSectionTitle(
            'Diagnosis',
            trailing: _editable
                ? TextButton.icon(
                    onPressed: () => recordDiagnosis(context, ref, workOrder),
                    icon: Icon(
                      workOrder.isDiagnosed
                          ? Icons.edit_rounded
                          : Icons.add_rounded,
                      size: 18,
                    ),
                    label: Text(workOrder.isDiagnosed ? 'Change' : 'Record'),
                    style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (diagnosis != null && diagnosis.trim().isNotEmpty) ...[
            Text(diagnosis, style: AppType.bodyLarge),
            if (at != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Recorded ${DateFormat('MMM d, h:mm a').format(at.toLocal())}',
                style: AppType.bodySmall,
              ),
            ],
          ] else
            Text(
              workOrder.status == WorkOrderStatus.pending
                  ? 'Start the work, then record what you find.'
                  : 'What did you find? Record the cause before you put the '
                        'work on hold or submit it.',
              style: AppType.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// Put on hold, or the reason it is on hold and Resume (2026-12-05).
class HoldControls extends ConsumerStatefulWidget {
  const HoldControls({required this.workOrder, super.key});

  final WorkOrder workOrder;

  @override
  ConsumerState<HoldControls> createState() => _HoldControlsState();
}

class _HoldControlsState extends ConsumerState<HoldControls> {
  bool _busy = false;

  Future<void> _hold() async {
    final workOrder = widget.workOrder;
    if (!workOrder.isDiagnosed) {
      showPersonnelMessage(
        context,
        'Record the diagnosis first: what you found.',
        isError: true,
      );
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    final held = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: _HoldSheet(
          onSubmit: (reason) =>
              ref.read(workflowControllerProvider).hold(workOrder.id, reason),
        ),
      ),
    );
    if ((held ?? false) && mounted) {
      showPersonnelMessage(context, 'On hold. GSU and the requestor are told.');
    }
  }

  Future<void> _resume() async {
    setState(() => _busy = true);
    final result = await ref
        .read(workflowControllerProvider)
        .resume(widget.workOrder.id);
    if (!mounted) return;
    setState(() => _busy = false);
    reportOutcome(context, result, success: 'Work resumed.');
  }

  @override
  Widget build(BuildContext context) => switch (widget.workOrder.status) {
    WorkOrderStatus.inProgress => OutlinedButton.icon(
      onPressed: _hold,
      icon: const Icon(Icons.pause_circle_rounded),
      label: const Text('Put on hold'),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
    WorkOrderStatus.onHold => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InlineNotice(
          tone: NoticeTone.warning,
          icon: Icons.pause_circle_rounded,
          title: 'On hold',
          message: widget.workOrder.holdReason ?? 'No reason was given.',
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: _busy ? null : _resume,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(_busy ? 'Resuming…' : 'Resume work'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    ),
    _ => const SizedBox.shrink(),
  };
}

/// Why work is on hold: GSU's usual reasons, or another in the
/// technician's words (2026-12-05).
enum HoldReason {
  parts('Parts not available'),
  equipment('Equipment not available'),
  access('Waiting for access'),
  other('Other');

  const HoldReason(this.label);

  final String label;

  /// The reason as stored and shown: the choice, with any details after
  /// it; for Other, the details alone.
  String compose(String details) {
    final more = details.trim();
    if (this == HoldReason.other) return more;
    return more.isEmpty ? label : '$label: $more';
  }
}

/// Put the work on hold: a reason picked, details when "Other". Stays
/// open, with the reason, when the database refuses.
class _HoldSheet extends StatefulWidget {
  const _HoldSheet({required this.onSubmit});

  final Future<Result<void>> Function(String reason) onSubmit;

  @override
  State<_HoldSheet> createState() => _HoldSheetState();
}

class _HoldSheetState extends State<_HoldSheet> {
  final _details = TextEditingController();
  HoldReason? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  bool get _ready =>
      _reason != null &&
      (_reason != HoldReason.other || _details.text.trim().isNotEmpty);

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onSubmit(_reason!.compose(_details.text));
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop(true);
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final other = _reason == HoldReason.other;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text('Put the work on hold', style: AppType.title),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'What is the work waiting for? GSU is told, and the requestor '
              'sees the reason on their report.',
              style: AppType.body,
            ),
            const SizedBox(height: AppSpacing.md),
            RadioGroup<HoldReason>(
              groupValue: _reason,
              onChanged: (reason) {
                if (_busy) return;
                setState(() => _reason = reason);
              },
              child: Column(
                children: [
                  for (final reason in HoldReason.values)
                    RadioListTile<HoldReason>(
                      key: ValueKey('hold-${reason.name}'),
                      value: reason,
                      title: Text(reason.label),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const ValueKey('hold-details'),
              controller: _details,
              enabled: !_busy,
              minLines: 2,
              maxLines: 4,
              maxLength: 400,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: other
                    ? 'What is it waiting for?'
                    : 'Details (optional)',
                hintText: other
                    ? 'e.g. The room is locked until the exam ends'
                    : 'e.g. A replacement ballast from the supplier',
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                error,
                style: AppType.bodySmall.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _busy || !_ready ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_busy ? 'Saving…' : 'Put on hold'),
            ),
          ],
        ),
      ),
    );
  }
}

/// What GSU issued for the job, and what is left to return
/// (2026-12-05). Nothing shows until something is issued.
class IssuedMaterialsCard extends ConsumerWidget {
  const IssuedMaterialsCard({required this.workOrder, super.key});

  final WorkOrder workOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issued = switch (ref.watch(
      materialReconciliationProvider(workOrder.id),
    )) {
      AsyncData(value: Success(:final value)) => [
        for (final balance in value)
          if (balance.issued > 0) balance,
      ],
      _ => const <MaterialBalance>[],
    };
    if (issued.isEmpty) return const SizedBox.shrink();
    final canReturn = workOrder.status != WorkOrderStatus.pending;

    return PersonnelCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: PersonnelSectionTitle('Issued to you'),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(
              'What GSU handed over for this job. Return what you did not '
              'use: used and returned never come to more than was issued.',
              style: AppType.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final balance in issued)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(balance.itemName, style: AppType.subtitle),
                        const SizedBox(height: 2),
                        Text(
                          'Issued ${QuantityFormat.amount(balance.issued)} · '
                          'used ${QuantityFormat.amount(balance.used)} · '
                          'returned ${QuantityFormat.amount(balance.returned)} '
                          '${balance.unitOfMeasurement}',
                          style: AppType.bodySmall,
                        ),
                        if (balance.unused > 0) ...[
                          const SizedBox(height: 4),
                          PersonnelChip(
                            '${QuantityFormat.withUnit(balance.unused, balance.unitOfMeasurement)} unused',
                            background: AppColors.personnelStockFill,
                            foreground: AppColors.personnelStockText,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (canReturn && balance.unused > 0)
                    RowActionsButton(
                      rowName: balance.itemName,
                      onPressed: () => showActionSheet(
                        context,
                        title: balance.itemName,
                        subtitle:
                            '${QuantityFormat.withUnit(balance.unused, balance.unitOfMeasurement)} '
                            'unused',
                        actions: [
                          SheetAction(
                            label: 'Return unused',
                            detail: 'Back to the GSU store',
                            icon: Icons.keyboard_return_rounded,
                            onSelected: () => showReturnUnusedSheet(
                              context,
                              workOrderId: workOrder.id,
                              balance: balance,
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
    );
  }
}

/// How much of [balance] goes back, and a note.
Future<void> showReturnUnusedSheet(
  BuildContext context, {
  required String workOrderId,
  required MaterialBalance balance,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheet) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
    child: _ReturnUnused(workOrderId: workOrderId, balance: balance),
  ),
);

class _ReturnUnused extends ConsumerStatefulWidget {
  const _ReturnUnused({required this.workOrderId, required this.balance});

  final String workOrderId;
  final MaterialBalance balance;

  @override
  ConsumerState<_ReturnUnused> createState() => _ReturnUnusedState();
}

class _ReturnUnusedState extends ConsumerState<_ReturnUnused> {
  late final _quantity = TextEditingController(
    text: QuantityFormat.amount(widget.balance.unused),
  );
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(_quantity.text.trim());

  Future<void> _return() async {
    final amount = _amount;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter how much you are returning.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(workflowControllerProvider)
        .returnUnused(
          workOrderId: widget.workOrderId,
          inventoryItemId: widget.balance.inventoryItemId,
          quantity: amount,
          note: _note.text,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        showPersonnelMessage(
          context,
          '${QuantityFormat.withUnit(amount, widget.balance.unitOfMeasurement)} '
          'of ${widget.balance.itemName} returned. GSU has been told.',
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
    final balance = widget.balance;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text('Return ${balance.itemName}', style: AppType.title),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${QuantityFormat.withUnit(balance.unused, balance.unitOfMeasurement)} '
              'unused: ${QuantityFormat.amount(balance.issued)} issued, '
              '${QuantityFormat.amount(balance.used)} used, '
              '${QuantityFormat.amount(balance.returned)} returned.',
              style: AppType.body,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _quantity,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: InputDecoration(
                labelText: 'Returning',
                suffixText: balance.unitOfMeasurement,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _note,
              enabled: !_busy,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                error,
                style: AppType.bodySmall.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _busy ? null : _return,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_busy ? 'Returning…' : 'Return to the store'),
            ),
          ],
        ),
      ),
    );
  }
}
