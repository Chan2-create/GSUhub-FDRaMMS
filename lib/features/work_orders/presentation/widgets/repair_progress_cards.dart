import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/feedback_states.dart';
import '../../../../core/widgets/photo_thumbnail.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../classification/presentation/classification_providers.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../../../user_management/presentation/personnel_providers.dart';
import '../../data/models/work_order.dart';
import '../work_order_detail_controller.dart';
import '../workflow_controller.dart';

final DateFormat _when = DateFormat('MMM d, y · h:mm a');

void _tell(BuildContext context, Result<void> result, String success) {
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

/// The technician's diagnosis, and the hold while there is one
/// (2026-12-05), on the console's work order and report pages. GSU reads
/// the diagnosis; it is recorded on the technician's phone. A hold can be
/// lifted here too, once what the work waited for has come.
class WorkOrderDiagnosisCard extends ConsumerStatefulWidget {
  const WorkOrderDiagnosisCard({required this.workOrder, super.key});

  final WorkOrder workOrder;

  @override
  ConsumerState<WorkOrderDiagnosisCard> createState() =>
      _WorkOrderDiagnosisCardState();
}

class _WorkOrderDiagnosisCardState
    extends ConsumerState<WorkOrderDiagnosisCard> {
  bool _busy = false;

  Future<void> _resume() async {
    setState(() => _busy = true);
    final result = await ref
        .read(workflowControllerProvider)
        .resume(widget.workOrder.id);
    if (!mounted) return;
    setState(() => _busy = false);
    _tell(context, result, 'The work is back in progress.');
  }

  @override
  Widget build(BuildContext context) {
    final workOrder = widget.workOrder;
    final names = ref.watch(personnelNamesProvider);
    final diagnosis = workOrder.diagnosis;
    final by = workOrder.diagnosedBy;
    final at = workOrder.diagnosedAt;

    return SectionCard(
      title: 'Diagnosis',
      subtitle: 'What the technician found. Recorded on their phone.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (diagnosis == null)
            Text(
              workOrder.status == WorkOrderStatus.pending
                  ? 'Recorded once the work starts.'
                  : 'Not recorded yet. The technician records it before '
                        'putting the work on hold or marking it complete.',
              style: AppType.body.copyWith(color: AppColors.textMuted),
            )
          else ...[
            Text(diagnosis, style: AppTextStyles.fieldValue),
            if (at != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                [
                  if (by != null) names[by] ?? 'The technician',
                  _when.format(at.toLocal()),
                ].join(' · '),
                style: AppType.bodySmall.copyWith(color: AppColors.textMuted),
              ),
            ],
          ],
          if (workOrder.status == WorkOrderStatus.onHold) ...[
            const SizedBox(height: AppSpacing.lg),
            InlineNotice(
              tone: NoticeTone.warning,
              icon: Icons.pause_circle_rounded,
              title: workOrder.heldAt == null
                  ? 'On hold'
                  : 'On hold since ${_when.format(workOrder.heldAt!.toLocal())}',
              message: workOrder.holdReason ?? 'No reason was given.',
              action: TextButton(
                onPressed: _busy ? null : _resume,
                child: const Text('Resume work'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The diagnosis card for a report's work order, read live.
class ReportWorkOrderDiagnosisCard extends ConsumerWidget {
  const ReportWorkOrderDiagnosisCard({required this.workOrderId, super.key});

  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(workOrderDetailProvider(workOrderId))) {
        AsyncData(value: Success(:final value)) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: WorkOrderDiagnosisCard(workOrder: value),
        ),
        _ => const SizedBox.shrink(),
      };
}

/// "Conformed by" (2026-12-05): the requestor's answer to "is it fixed?"
/// once the work is signed off, on the console's report page. Not fixed
/// offers Reopen for rework: the work goes back to the technician.
class RequestorConfirmationCard extends ConsumerStatefulWidget {
  const RequestorConfirmationCard({required this.report, super.key});

  final DamageReport report;

  /// Whether the report has reached the question at all.
  static bool appliesTo(DamageReport report) =>
      report.requestorConfirmation != null ||
      report.status == ReportStatus.completed;

  @override
  ConsumerState<RequestorConfirmationCard> createState() =>
      _RequestorConfirmationCardState();
}

class _RequestorConfirmationCardState
    extends ConsumerState<RequestorConfirmationCard> {
  bool _busy = false;

  Future<void> _reopen() async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _ReopenDialog(),
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(workflowControllerProvider)
        .reopenForRework(widget.report.id, note: note.isEmpty ? null : note);
    if (!mounted) return;
    setState(() => _busy = false);
    _tell(
      context,
      result,
      'Reopened. The technician has the work again, and the requestor '
      'is told.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final at = report.confirmedAt;
    final on = at == null ? '' : ' on ${_when.format(at.toLocal())}';

    final Widget body = switch (report.requestorConfirmation) {
      null => () {
        final days = ref
            .watch(repairConfirmationSettingsProvider)
            .autoConfirmWorkingDays;
        return InlineNotice(
          icon: Icons.hourglass_top_rounded,
          title: 'Waiting for ${report.reporterName}',
          message:
              'Asked whether the repair is fixed. GSUhub confirms it after '
              '$days working ${days == 1 ? 'day' : 'days'} with no answer.',
        );
      }(),
      RepairConfirmation.fixed => InlineNotice(
        tone: NoticeTone.success,
        icon: Icons.verified_rounded,
        title: report.confirmedAutomatically
            ? 'Confirmed automatically$on'
            : 'Confirmed fixed by ${report.reporterName}$on',
        message: report.confirmedAutomatically
            ? 'The requestor did not answer in time.'
            : 'The requestor checked the repair.',
      ),
      RepairConfirmation.notFixed => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InlineNotice(
            tone: NoticeTone.danger,
            icon: Icons.report_rounded,
            title: '${report.reporterName} says it is not fixed$on',
            message: report.confirmationNote ?? 'No reason was given.',
          ),
          if (report.confirmationPhotoUrl case final url?) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: PhotoThumbnail(
                url: url,
                width: 120,
                height: 90,
                semanticLabel: "The requestor's photo of what is still wrong",
              ),
            ),
          ],
          if (report.status == ReportStatus.completed) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('reopen-for-rework'),
                onPressed: _busy ? null : _reopen,
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('Reopen for rework'),
              ),
            ),
          ],
        ],
      ),
    };

    return SectionCard(
      title: "Requestor's confirmation",
      subtitle: '"Conformed by" on the job order: is it fixed?',
      child: body,
    );
  }
}

/// The optional note to the technician when work is reopened.
class _ReopenDialog extends StatefulWidget {
  const _ReopenDialog();

  @override
  State<_ReopenDialog> createState() => _ReopenDialogState();
}

class _ReopenDialogState extends State<_ReopenDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reopen for rework?'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'The work order goes back to In Progress with the same '
            'technician, who is told. The requestor is told too, and is '
            'asked again once the work is signed off.',
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _note,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Note to the technician (optional)',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_note.text.trim()),
        child: const Text('Reopen for rework'),
      ),
    ],
  );
}
