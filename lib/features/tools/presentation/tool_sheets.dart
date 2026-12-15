import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/item_condition.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/action_sheet.dart';
import '../../qr_codes/presentation/qr_scanner_screen.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/personnel/personnel_providers.dart';
import '../../work_orders/presentation/personnel/personnel_work_controller.dart';
import '../../work_orders/presentation/personnel/widgets/personnel_widgets.dart';
import '../data/models/tool.dart';
import '../data/models/tool_loan.dart';
import '../data/models/tool_request.dart';
import 'widgets/tool_work_order_field.dart';

/// The technician's side of a tool changing hands (Objective 5.C; since
/// 2026-11-16 every hand-over is confirmed with the code scanned from the
/// tool itself). Not in the design: plain sheets in the app's style,
/// flagged.

final DateFormat _when = DateFormat('MMM d, h:mm a');

/// Scans a code and finds the tool it is on: the code as read, and the
/// tool, or null when the code is on no tool. Null altogether when the
/// technician backs out of the scanner.
Future<(String, Tool?)?> _scanTool(BuildContext context, WidgetRef ref) async {
  final raw = await ref.read(personnelScanLauncherProvider)(context);
  final code = raw?.trim() ?? '';
  if (code.isEmpty) return null;
  final found = await ref.read(toolRepositoryProvider).getToolByQrCode(code);
  return (code, found.fold<Tool?>((tool) => tool, (_) => null));
}

/// What the database says when the wrong code is scanned, said before
/// asking it: "That is Hammer Drill (TL-0006), not Multimeter (TL-0001)."
String _wrongTool(Tool? scanned, String name, String toolCode) =>
    scanned == null
    ? 'That code is not on $name ($toolCode). Scan the QR code on $name.'
    : 'That is ${scanned.name} (${scanned.toolCode}), not $name ($toolCode). '
          'Scan the QR code on $name.';

/// Opens the scanner, then the borrow sheet for the tool scanned:
/// [workOrderId] preselects the work it is for. The technician's own way
/// to take a tool off the shelf (5.C).
Future<void> scanToBorrow(
  BuildContext context,
  WidgetRef ref, {
  String? workOrderId,
}) async {
  final scan = await _scanTool(context, ref);
  if (scan == null || !context.mounted) return;
  final (code, tool) = scan;
  if (tool == null) {
    showPersonnelMessage(context, 'That code is not on any tool.');
    return;
  }
  await showBorrowToolSheet(
    context,
    tool: tool,
    scannedCode: code,
    workOrderId: workOrderId,
  );
}

/// Opens the scanner, then — when the scanned tool is the one on [loan] —
/// the return sheet. [request] is GSU's request for it back, if any.
/// [problem]: the sheet reports something wrong with the tool, which goes
/// back broken, and so to repair (2026-12-05). True once the
/// tool is returned.
Future<bool> scanToReturn(
  BuildContext context,
  WidgetRef ref,
  ToolLoan loan, {
  ToolRequest? request,
  bool problem = false,
}) async {
  final scan = await _scanTool(context, ref);
  if (scan == null || !context.mounted) return false;
  final (code, tool) = scan;
  if (tool?.id != loan.toolId) {
    final own = await ref.read(toolRepositoryProvider).getToolById(loan.toolId);
    if (!context.mounted) return false;
    showPersonnelMessage(
      context,
      _wrongTool(
        tool,
        loan.toolName,
        own.fold((own) => own.toolCode, (_) => request?.toolCode ?? '—'),
      ),
    );
    return false;
  }
  return showReturnToolSheet(
    context,
    loan,
    scannedCode: code,
    request: request,
    problem: problem,
  );
}

/// Return tools (2026-12-05; redesign Phase 4): one scan after another,
/// each matched to whichever of [loans] it is, until the technician is
/// done or nothing is left out. In place of a Scan to return on every row.
Future<void> returnToolsByScan(
  BuildContext context,
  WidgetRef ref, {
  required List<ToolLoan> loans,
  Map<String, ToolRequest> requests = const {},
}) async {
  final left = [...loans];
  while (left.isNotEmpty) {
    final scan = await _scanTool(context, ref);
    if (scan == null || !context.mounted) return;
    final (code, tool) = scan;
    final loan = left.where((loan) => loan.toolId == tool?.id).firstOrNull;
    if (loan == null) {
      showPersonnelMessage(
        context,
        tool == null
            ? 'That code is not on any tool.'
            : '${tool.name} (${tool.toolCode}) is not out with you.',
      );
    } else if (await showReturnToolSheet(
      context,
      loan,
      scannedCode: code,
      request: requests[loan.id],
    )) {
      left.remove(loan);
    }
    if (left.isEmpty || !context.mounted) return;
    final next = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Return another tool?'),
        content: Text(
          left.length == 1
              ? '${left.single.toolName} is still out with you.'
              : '${left.length} tools are still out with you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Done'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialog).pop(true),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan next'),
          ),
        ],
      ),
    );
    if (next != true || !context.mounted) return;
  }
}

/// Opens the scanner, then — when the scanned tool is the one GSU checked
/// out to the technician — the sheet to confirm receiving it.
Future<void> scanToConfirmCheckOut(
  BuildContext context,
  WidgetRef ref,
  ToolRequest request,
) async {
  final scan = await _scanTool(context, ref);
  if (scan == null || !context.mounted) return;
  final (code, tool) = scan;
  if (tool?.id != request.toolId) {
    showPersonnelMessage(
      context,
      _wrongTool(tool, request.toolName, request.toolCode),
    );
    return;
  }
  await showConfirmCheckOutSheet(context, request, scannedCode: code);
}

Future<T?> _sheet<T>(BuildContext context, Widget sheet) {
  // A message still showing would sit over the sheet (Objective 7.B).
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: sheet,
    ),
  );
}

// ---------------------------------------------------------------- borrowing

/// Borrowing [tool], whose code [scannedCode] was just scanned (5.C);
/// [workOrderId] preselects the work it is for.
Future<void> showBorrowToolSheet(
  BuildContext context, {
  required Tool tool,
  required String scannedCode,
  String? workOrderId,
}) => _sheet(
  context,
  _BorrowToolSheet(
    tool: tool,
    scannedCode: scannedCode,
    workOrderId: workOrderId,
  ),
);

class _BorrowToolSheet extends ConsumerStatefulWidget {
  const _BorrowToolSheet({
    required this.tool,
    required this.scannedCode,
    required this.workOrderId,
  });

  final Tool tool;
  final String scannedCode;
  final String? workOrderId;

  @override
  ConsumerState<_BorrowToolSheet> createState() => _BorrowToolSheetState();
}

class _BorrowToolSheetState extends ConsumerState<_BorrowToolSheet> {
  late String? _workOrder = widget.workOrderId;
  bool _busy = false;
  String? _error;

  Future<void> _borrow(List<WorkOrder>? open) async {
    final tool = widget.tool;
    final workOrder = ToolWorkOrderField.settle(_workOrder, open);
    if (workOrder == null) {
      setState(() => _error = ToolWorkOrderField.ask);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(personnelWorkControllerProvider)
        .borrowTool(
          toolId: tool.id,
          scannedCode: widget.scannedCode,
          workOrderId: ToolWorkOrderField.idOf(workOrder),
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        showPersonnelMessage(
          context,
          'Request sent. Wait for GSU to confirm before you take '
          '${tool.name}.',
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
    final tool = widget.tool;
    final open = switch (ref.watch(myWorkOrdersProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final order in value)
          if (MyWork.isOpen(order.status)) order,
      ],
      _ => null,
    };

    return _SheetBody(
      title: 'Borrow a tool',
      intro:
          'This sends GSU a request. Wait for GSU to confirm before you take '
          'the tool; it is then recorded against you, with the condition it '
          'is in now.',
      children: [
        PersonnelCard(
          color: AppColors.personnelTile,
          child: ToolSummary(tool: tool),
        ),
        const SizedBox(height: 16),
        ToolWorkOrderField(
          orders: open,
          choice: _workOrder,
          onChanged: _busy
              ? null
              : (choice) => setState(() {
                  _workOrder = choice;
                  _error = null;
                }),
        ),
        _ErrorLine(_error),
        const SizedBox(height: 16),
        _SheetButton(
          label: _busy ? 'Saving…' : 'Borrow',
          onPressed: _busy || !tool.status.isIssuable
              ? null
              : () => _borrow(open),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- receiving

/// Collecting the tool of GSU's checkout [request], just scanned with
/// [scannedCode]. The technician may take it once GSU confirms
/// (2026-12-16).
Future<void> showConfirmCheckOutSheet(
  BuildContext context,
  ToolRequest request, {
  required String scannedCode,
}) => _sheet(
  context,
  _ConfirmCheckOutSheet(request: request, scannedCode: scannedCode),
);

class _ConfirmCheckOutSheet extends ConsumerStatefulWidget {
  const _ConfirmCheckOutSheet({
    required this.request,
    required this.scannedCode,
  });

  final ToolRequest request;
  final String scannedCode;

  @override
  ConsumerState<_ConfirmCheckOutSheet> createState() =>
      _ConfirmCheckOutSheetState();
}

class _ConfirmCheckOutSheetState extends ConsumerState<_ConfirmCheckOutSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(personnelWorkControllerProvider)
        .confirmCheckOut(
          requestId: widget.request.id,
          scannedCode: widget.scannedCode,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        showPersonnelMessage(
          context,
          'Request sent. Wait for GSU to confirm before you take '
          '${widget.request.toolName}.',
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) => _SheetBody(
    title: 'Collect ${widget.request.toolName}',
    intro:
        'You scanned ${widget.scannedCode}, the code on the tool GSU '
        'checked out to you. Tell GSU you are here for it, then wait for '
        'GSU to confirm before you take it.',
    children: [
      ToolRequestCard(request: widget.request),
      _ErrorLine(_error),
      const SizedBox(height: 16),
      _SheetButton(
        label: _busy ? 'Saving…' : 'Collect',
        onPressed: _busy ? null : _confirm,
      ),
    ],
  );
}

// ---------------------------------------------------------------- returning

/// Returning [loan]'s tool, just scanned with [scannedCode]: what
/// condition it comes back in, and a note (5.C). Broken sends it to repair
/// rather than back on the shelf. [request] is GSU's request for it back,
/// if there is one; the return confirms it.
/// True once the tool is returned. [problem]: reporting something wrong
/// with it — Broken is chosen, and the note says what is wrong.
Future<bool> showReturnToolSheet(
  BuildContext context,
  ToolLoan loan, {
  required String scannedCode,
  ToolRequest? request,
  bool problem = false,
}) async =>
    await _sheet<bool>(
      context,
      _ReturnToolSheet(
        loan: loan,
        scannedCode: scannedCode,
        request: request,
        problem: problem,
      ),
    ) ??
    false;

class _ReturnToolSheet extends ConsumerStatefulWidget {
  const _ReturnToolSheet({
    required this.loan,
    required this.scannedCode,
    required this.request,
    this.problem = false,
  });

  final ToolLoan loan;
  final String scannedCode;
  final ToolRequest? request;
  final bool problem;

  @override
  ConsumerState<_ReturnToolSheet> createState() => _ReturnToolSheetState();
}

class _ReturnToolSheetState extends ConsumerState<_ReturnToolSheet> {
  late ItemCondition? _condition = widget.problem
      ? ItemCondition.broken
      : widget.loan.conditionOnBorrow.asChoice;
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _return() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final notes = _notes.text.trim();
    final condition = _condition;
    if (condition == null) {
      setState(() {
        _busy = false;
        _error = 'Choose the condition it is in now.';
      });
      return;
    }
    if (widget.problem && notes.isEmpty) {
      setState(() {
        _busy = false;
        _error = 'Say what is wrong with it, so GSU knows what to repair.';
      });
      return;
    }
    final result = await ref
        .read(personnelWorkControllerProvider)
        .returnTool(
          loanId: widget.loan.id,
          scannedCode: widget.scannedCode,
          condition: condition,
          notes: notes.isEmpty ? null : notes,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop(true);
        showPersonnelMessage(
          context,
          condition == ItemCondition.broken
              ? 'Scanned for repair. GSU confirms the return once they have '
                    '${widget.loan.toolName}.'
              : 'Scanned. GSU confirms the return once they have '
                    '${widget.loan.toolName}.',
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
    final loan = widget.loan;
    final request = widget.request;
    return _SheetBody(
      title: widget.problem
          ? 'Report a problem with ${loan.toolName}'
          : 'Return ${loan.toolName}',
      intro: widget.problem
          ? 'You scanned ${widget.scannedCode}. A broken tool goes to '
                'repair; choose Fair if it still works. Say what is wrong, '
                'and confirm once you have handed it back; GSU then confirms '
                'it has it.'
          : 'You scanned ${widget.scannedCode}. Borrowed '
                '${_when.format(loan.borrowedAt.toLocal())} in '
                '${loan.conditionOnBorrow.label.toLowerCase()} condition. '
                'Confirm only once you have handed it back to GSU; GSU then '
                'confirms it has it.',
      children: [
        if (request != null) ...[
          ToolRequestCard(request: request),
          const SizedBox(height: 16),
        ],
        Text('CONDITION NOW', style: AppTextStyles.personnelChip),
        const SizedBox(height: 8),
        // Chips, not one segmented bar, which cut the names off on a
        // phone (2026-12-16).
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final condition in ItemCondition.choices)
              ChoiceChip(
                key: ValueKey('condition-${condition.id}'),
                label: Text(condition.label),
                selected: _condition == condition,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _condition = condition),
              ),
          ],
        ),
        if (_condition?.meaning case final meaning?) ...[
          const SizedBox(height: 8),
          Text(meaning, style: AppTextStyles.personnelCardBody),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _notes,
          enabled: !_busy,
          maxLines: 3,
          maxLength: 300,
          decoration: InputDecoration(
            labelText: widget.problem
                ? 'What is wrong with it'
                : 'Notes (optional)',
            hintText: widget.problem
                ? 'e.g. The display flickers and the probes are loose'
                : 'Anything GSU should know about it',
            border: const OutlineInputBorder(),
          ),
        ),
        _ErrorLine(_error),
        const SizedBox(height: 12),
        _SheetButton(
          label: _busy ? 'Saving…' : 'Confirm return',
          onPressed: _busy ? null : _return,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- pieces

/// What GSU asked, as the technician reads it: collect or return, the
/// tool, when, why, the message, and how it stands now. What the
/// technician has scanned waits for GSU to confirm it (2026-12-13).
class ToolRequestCard extends StatelessWidget {
  const ToolRequestCard({required this.request, this.onActions, super.key});

  final ToolRequest request;

  /// Opens what can be done about it (2026-12-05: one ⋮, and the card
  /// itself, in place of a full-width scan button on every card). Null
  /// shows the card alone, as the return sheet and the scan result do.
  final VoidCallback? onActions;

  @override
  Widget build(BuildContext context) {
    final status = request.statusAt(DateTime.now());
    final late = status == ToolTransactionStatus.overdue;
    final when = switch ((request.kind, request.scannedAt)) {
      (_, final scanned?) when request.isScanned =>
        'Scanned ${_when.format(scanned.toLocal())} · '
            '${request.kind == ToolRequestKind.checkOut ? 'Wait for GSU to confirm before you take it' : 'GSU confirms once they have it back'}',
      (ToolRequestKind.checkOut, _) => [
        if (request.checkoutAt case final at?)
          'Collect ${_when.format(at.toLocal())}',
        if (request.dueAt case final at?)
          'back by ${_when.format(at.toLocal())}',
      ].join(' · '),
      (ToolRequestKind.checkIn, _) => switch (request.dueAt) {
        final due? => 'Return by ${_when.format(due.toLocal())}',
        null => 'Handed back',
      },
    };
    final heading = switch ((request.kind, request.isScanned)) {
      (ToolRequestKind.checkOut, true) =>
        request.isOwn ? 'You asked to borrow it' : 'You scanned it to collect',
      (ToolRequestKind.checkIn, true) => 'You scanned it to return',
      (ToolRequestKind.checkOut, false) => 'GSU checked out to you',
      (ToolRequestKind.checkIn, false) => 'GSU asks for it back',
    };
    return PersonnelCard(
      edge: late ? AppColors.error : AppColors.accentGold,
      onTap: onActions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(heading, style: AppTextStyles.personnelChip),
              ),
              PersonnelChip(
                status.label,
                background: late
                    ? AppColors.personnelUrgentFill
                    : AppColors.personnelStockFill,
                foreground: late
                    ? AppColors.personnelUrgentText
                    : AppColors.personnelStockText,
              ),
              if (onActions case final open?)
                RowActionsButton(rowName: request.toolName, onPressed: open),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${request.toolName} · ${request.toolCode}',
            style: AppTextStyles.personnelCardTitle,
          ),
          const SizedBox(height: 2),
          Text(when, style: AppTextStyles.personnelCardBody),
          // A purpose the technician's own scan wrote says nothing new.
          if (request.purpose case final purpose? when !request.isOwn) ...[
            const SizedBox(height: 4),
            Text('For: $purpose', style: AppTextStyles.personnelCardBody),
          ],
          if (request.workOrderId case final id?)
            Text(
              'Work order ${DisplayId.workOrder(id)}',
              style: AppTextStyles.personnelCardBody,
            ),
          if (request.message case final message?) ...[
            const SizedBox(height: 4),
            Text(
              '“$message”',
              style: AppTextStyles.personnelCardBody.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What can be done about GSU's [request] (2026-12-05): confirm a
/// checkout or a return by scanning the tool, or open its work order.
Future<void> showToolRequestActions(
  BuildContext context,
  WidgetRef ref,
  ToolRequest request, {
  ToolLoan? loan,
}) => showActionSheet(
  context,
  title: request.toolName,
  subtitle: request.kind == ToolRequestKind.checkOut
      ? 'GSU checked it out to you'
      : 'GSU asks for it back',
  actions: [
    if (request.kind == ToolRequestKind.checkOut)
      SheetAction(
        label: 'Collect by scanning',
        detail: 'Scan the tool at the GSU store',
        icon: Icons.qr_code_scanner_rounded,
        onSelected: () => scanToConfirmCheckOut(context, ref, request),
      )
    else if (loan != null) ...[
      SheetAction(
        label: 'Return by scanning',
        detail: 'Scan the tool as you hand it back',
        icon: Icons.qr_code_scanner_rounded,
        onSelected: () => scanToReturn(context, ref, loan, request: request),
      ),
      SheetAction(
        label: 'Report a problem',
        detail: 'Return it for repair, saying what is wrong',
        icon: Icons.report_problem_rounded,
        onSelected: () =>
            scanToReturn(context, ref, loan, request: request, problem: true),
      ),
    ],
    if (request.workOrderId case final id?)
      SheetAction(
        label: 'Open work order ${DisplayId.workOrder(id)}',
        icon: Icons.assignment_rounded,
        onSelected: () => context.push(RoutePaths.personnelWorkOrderFor(id)),
      ),
  ],
);

/// A tool the technician has out, as one row (2026-12-05): its name, since
/// when and for what, whether GSU wants it back, and a ⋮.
class ToolLoanRow extends StatelessWidget {
  const ToolLoanRow({
    required this.loan,
    required this.onActions,
    this.returnRequest,
    super.key,
  });

  final ToolLoan loan;
  final ToolRequest? returnRequest;
  final VoidCallback onActions;

  /// Late back: past its return date, or GSU's.
  static bool isLate(ToolLoan loan, ToolRequest? request, DateTime now) {
    final due = request?.dueAt ?? loan.expectedReturnAt;
    return due != null && due.isBefore(now);
  }

  @override
  Widget build(BuildContext context) {
    final request = returnRequest;
    // Handed back and scanned: GSU has yet to confirm (2026-12-13).
    final handedBack = request?.isScanned ?? false;
    final late = !handedBack && isLate(loan, request, DateTime.now());
    final due = request?.dueAt ?? loan.expectedReturnAt;
    return InkWell(
      onTap: onActions,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loan.toolName, style: AppTextStyles.personnelCardTitle),
                  const SizedBox(height: 2),
                  Text(
                    [
                      'Since ${_when.format(loan.borrowedAt.toLocal())}',
                      if (loan.workOrderId case final id?)
                        'for ${DisplayId.workOrder(id)}',
                    ].join(' · '),
                    style: AppTextStyles.personnelCardBody,
                  ),
                  if (handedBack) ...[
                    const SizedBox(height: 6),
                    PersonnelChip(
                      'Handed back · waiting for GSU to confirm',
                      icon: Icons.hourglass_top_rounded,
                      background: AppColors.personnelStockFill,
                      foreground: AppColors.personnelStockText,
                    ),
                  ] else if (request != null || due != null) ...[
                    const SizedBox(height: 6),
                    PersonnelChip(
                      [
                        if (request != null) 'GSU wants it back',
                        if (due != null)
                          '${late ? 'was due' : 'by'} ${_when.format(due.toLocal())}',
                      ].join(' · '),
                      icon: late ? Icons.schedule_rounded : Icons.event_rounded,
                      background: late
                          ? AppColors.personnelUrgentFill
                          : AppColors.personnelStockFill,
                      foreground: late
                          ? AppColors.personnelUrgentText
                          : AppColors.personnelStockText,
                    ),
                  ],
                ],
              ),
            ),
            RowActionsButton(rowName: loan.toolName, onPressed: onActions),
          ],
        ),
      ),
    );
  }
}

/// What can be done with a tool the technician has out (2026-12-05):
/// return it by scanning, report a problem with it, see its details, or
/// open the work order it is for.
Future<void> showToolLoanActions(
  BuildContext context,
  WidgetRef ref,
  ToolLoan loan, {
  ToolRequest? returnRequest,
}) => showActionSheet(
  context,
  title: loan.toolName,
  subtitle: (returnRequest?.isScanned ?? false)
      ? 'Handed back; GSU confirms the return once they have it'
      : 'Since ${_when.format(loan.borrowedAt.toLocal())}',
  actions: [
    if (!(returnRequest?.isScanned ?? false)) ...[
      SheetAction(
        label: 'Return by scanning',
        detail: 'Scan the tool as you hand it back',
        icon: Icons.qr_code_scanner_rounded,
        onSelected: () =>
            scanToReturn(context, ref, loan, request: returnRequest),
      ),
      SheetAction(
        label: 'Report a problem',
        detail: 'Return it for repair, saying what is wrong',
        icon: Icons.report_problem_rounded,
        onSelected: () => scanToReturn(
          context,
          ref,
          loan,
          request: returnRequest,
          problem: true,
        ),
      ),
    ],
    SheetAction(
      label: 'View details',
      icon: Icons.info_outline_rounded,
      onSelected: () =>
          showToolLoanDetails(context, loan, returnRequest: returnRequest),
    ),
    if (loan.workOrderId case final id?)
      SheetAction(
        label: 'Open work order ${DisplayId.workOrder(id)}',
        icon: Icons.assignment_rounded,
        onSelected: () => context.push(RoutePaths.personnelWorkOrderFor(id)),
      ),
  ],
);

/// A borrowed tool's record: when, in what condition, until when, for
/// what, and GSU's request for it back if there is one.
Future<void> showToolLoanDetails(
  BuildContext context,
  ToolLoan loan, {
  ToolRequest? returnRequest,
}) => _sheet<void>(
  context,
  _SheetBody(
    title: loan.toolName,
    intro: 'Out with you since ${_when.format(loan.borrowedAt.toLocal())}.',
    children: [
      _DetailLine('Condition when borrowed', loan.conditionOnBorrow.label),
      _DetailLine('Return by', switch (loan.expectedReturnAt) {
        final at? => _when.format(at.toLocal()),
        null => 'No date set',
      }),
      if (loan.workOrderId case final id?)
        _DetailLine('For', 'Work order ${DisplayId.workOrder(id)}'),
      if (loan.notes case final notes?) _DetailLine('Notes', notes),
      if (returnRequest != null) ...[
        const SizedBox(height: 12),
        ToolRequestCard(request: returnRequest),
      ],
      const SizedBox(height: 8),
    ],
  ),
);

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: AppTextStyles.personnelChip),
        const SizedBox(height: 2),
        Text(value, style: AppTextStyles.personnelCardTitle),
      ],
    ),
  );
}

/// A tool's name, code, condition and where it is kept.
class ToolSummary extends StatelessWidget {
  const ToolSummary({required this.tool, super.key});

  final Tool tool;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.handyman_rounded, color: AppColors.personnelTitle),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tool.name, style: AppTextStyles.personnelCardTitle),
            const SizedBox(height: 2),
            Text(
              [
                tool.toolCode,
                '${tool.condition.label} condition',
                ?tool.storageLocation,
              ].join(' · '),
              style: AppTextStyles.personnelCardBody,
            ),
          ],
        ),
      ),
      PersonnelChip(
        tool.status.label,
        background: tool.status.isIssuable
            ? AppColors.personnelStockFill
            : AppColors.personnelUrgentFill,
        foreground: tool.status.isIssuable
            ? AppColors.personnelStockText
            : AppColors.personnelUrgentText,
      ),
    ],
  );
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.title,
    required this.intro,
    required this.children,
  });

  final String title;
  final String intro;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppTextStyles.personnelSection),
            const SizedBox(height: 4),
            Text(intro, style: AppTextStyles.personnelCardBody),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        message,
        style: AppTextStyles.personnelCardBody.copyWith(color: AppColors.error),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.textPrimary,
      minimumSize: const Size.fromHeight(48),
    ),
    child: Text(label),
  );
}
