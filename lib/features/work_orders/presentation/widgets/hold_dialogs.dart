import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/feedback_states.dart';
import '../../data/models/work_order.dart';
import '../workflow_controller.dart';
import 'hold_form.dart';

/// GSU puts work on hold, or resumes it, from the console (2026-12-10):
/// a card dropped on On hold, or off it onto In progress, the card's ⋮
/// menu, and the work order's page. The database checks the rest: only
/// work in progress goes on hold, and it takes a reason.

/// Asks why, then puts [workOrder] on hold. True once it is; false when
/// cancelled. The dialog stays open, with what was typed, when the
/// database refuses.
Future<bool> showHoldDialog(BuildContext context, WorkOrder workOrder) async {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final held = await showDialog<bool>(
    context: context,
    builder: (_) => _HoldDialog(workOrder: workOrder),
  );
  return held ?? false;
}

/// Asks first, showing why it was held, then resumes [workOrder]. True
/// once it has.
Future<bool> showResumeDialog(BuildContext context, WorkOrder workOrder) async {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final resumed = await showDialog<bool>(
    context: context,
    builder: (_) => _ResumeDialog(workOrder: workOrder),
  );
  return resumed ?? false;
}

class _HoldDialog extends ConsumerStatefulWidget {
  const _HoldDialog({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_HoldDialog> createState() => _HoldDialogState();
}

class _HoldDialogState extends ConsumerState<_HoldDialog> {
  final _details = TextEditingController();
  HoldReason? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(workflowControllerProvider)
        .hold(widget.workOrder.id, _reason!.compose(_details.text));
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
    final workOrder = widget.workOrder;
    final ready = HoldReason.ready(_reason, _details.text);
    return AlertDialog(
      key: const ValueKey('hold-dialog'),
      title: const Text('Put the work on hold'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${DisplayId.workOrder(workOrder.id)} · ${workOrder.title}',
                style: AppType.bodySmall.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: 8),
              Text(
                'What is the work waiting for? The technician is told to '
                'stop, and the requestor sees the reason on their report.',
                style: AppType.body,
              ),
              const SizedBox(height: 8),
              HoldReasonFields(
                reason: _reason,
                onReason: (reason) => setState(() {
                  _reason = reason;
                  _error = null;
                }),
                details: _details,
                onDetailsChanged: () => setState(() => _error = null),
                enabled: !_busy,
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
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('hold-confirm'),
          onPressed: _busy || !ready ? null : _submit,
          child: Text(_busy ? 'Saving…' : 'Put on hold'),
        ),
      ],
    );
  }
}

class _ResumeDialog extends ConsumerStatefulWidget {
  const _ResumeDialog({required this.workOrder});

  final WorkOrder workOrder;

  @override
  ConsumerState<_ResumeDialog> createState() => _ResumeDialogState();
}

class _ResumeDialogState extends ConsumerState<_ResumeDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(workflowControllerProvider)
        .resume(widget.workOrder.id);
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
    final workOrder = widget.workOrder;
    return AlertDialog(
      key: const ValueKey('resume-dialog'),
      title: const Text('Resume the work?'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${DisplayId.workOrder(workOrder.id)} · ${workOrder.title}',
              style: AppType.bodySmall.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            InlineNotice(
              tone: NoticeTone.warning,
              icon: Icons.pause_circle_rounded,
              title: 'On hold',
              message: workOrder.holdReason ?? 'No reason was given.',
            ),
            const SizedBox(height: 12),
            Text(
              'It goes back to In progress. The technician is told to carry '
              'on, and the requestor that the work has resumed.',
              style: AppType.body,
            ),
            if (_error case final message?) ...[
              const SizedBox(height: 8),
              Text(
                message,
                style: AppType.bodySmall.copyWith(color: AppColors.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('resume-confirm'),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Resuming…' : 'Resume work'),
        ),
      ],
    );
  }
}
