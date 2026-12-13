import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/enums/tool_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../inventory/presentation/widgets/material_dialogs.dart';
import '../../qr_codes/domain/personnel_scan_resolver.dart';
import '../../qr_codes/presentation/qr_label.dart';
import '../../qr_codes/presentation/qr_label_actions.dart';
import '../../qr_codes/presentation/qr_scanner_screen.dart';
import '../../qr_codes/presentation/scan_result_screen.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../data/models/tool.dart';
import '../data/models/tool_loan.dart';
import '../data/models/tool_request.dart';
import 'tool_providers.dart';
import 'widgets/tool_dialogs.dart';
import 'widgets/tool_request_widgets.dart';

/// Figure 15's Scan QR: finds a material or tool by its label and opens
/// its record. In the page's header since 2026-12-05, since a label may
/// be either; what it does is unchanged.
Future<void> scanInventoryLabel(BuildContext context, WidgetRef ref) async {
  final code = await ref.read(consoleScanLauncherProvider)(context);
  if (code == null || !context.mounted) return;
  final match = await ref.read(personnelScanResolverProvider).resolve(code);
  if (!context.mounted) return;
  switch (match) {
    case Success(value: MaterialMatch(:final item)):
      await showMaterialDetailsDialog(context, item.id);
    case Success(value: ToolMatch(:final tool)):
      await showToolDetailsDialog(context, tool.id);
    case Success(value: PlaceMatch(:final place)):
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'That is the label of ${place.facility.buildingName}'
            '${place.facility.roomIdentifier == null ? '' : ', ${place.facility.roomIdentifier}'}'
            '. Rooms are on the Facilities page.',
          ),
        ),
      );
    case Error(:final failure):
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failure.message),
          backgroundColor: AppColors.error,
        ),
      );
  }
}

/// A tool's status, as a tone: on the shelf green, waiting on someone or
/// on its repair amber, out with a technician navy, retired neutral. Red
/// is kept for danger (2026-12-05); a tool being fixed is not one.
DashTone toolStatusTone(ToolStatus status) => switch (status) {
  ToolStatus.available => DashTone.done,
  ToolStatus.reserved => DashTone.waiting,
  ToolStatus.borrowed => DashTone.active,
  ToolStatus.inRepair => DashTone.waiting,
  ToolStatus.retired => DashTone.ended,
};

/// A tool request's state in sentence case, GSU kept in capitals.
String toolTransactionLabel(ToolTransactionStatus status) =>
    status == ToolTransactionStatus.awaitingGsu
    ? status.label
    : sentenceCase(status.label);

/// A tool request's state, as a tone.
DashTone toolTransactionTone(ToolTransactionStatus status) => switch (status) {
  ToolTransactionStatus.pendingConfirmation ||
  ToolTransactionStatus.awaitingReturn ||
  ToolTransactionStatus.awaitingGsu => DashTone.waiting,
  ToolTransactionStatus.overdue => DashTone.danger,
  ToolTransactionStatus.borrowed => DashTone.active,
  ToolTransactionStatus.returned => DashTone.done,
  ToolTransactionStatus.cancelled ||
  ToolTransactionStatus.expired => DashTone.ended,
};

/// "Tool assets & tracking", the tools half of the console's Inventory
/// page (Figure 15; Objective 6.B): every tool, its status and condition,
/// who has it, its QR label, and Check out, Check in and Delete.
///
/// Restyled on 2026-12-05 in the Dashboard's and Damage Reports' look:
/// the requests waiting on a technician in a card above, the tools in the
/// console's table below. What each button does is unchanged.
class ToolsSection extends ConsumerStatefulWidget {
  const ToolsSection({super.key});

  @override
  ConsumerState<ToolsSection> createState() => _ToolsSectionState();
}

class _ToolsSectionState extends ConsumerState<ToolsSection> {
  static const int _pageSize = 10;
  int _page = 0;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Tool', flex: 26),
    InventoryColumn('Status', flex: 15),
    InventoryColumn('Condition', flex: 12),
    InventoryColumn('Current user', flex: 20),
    InventoryColumn('QR', flex: 7, alignment: AlignmentDirectional.center),
    InventoryColumn(
      '',
      width: 232 / ShellMetrics.consoleScale,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(allToolsProvider);
    final loans = switch (ref.watch(openLoansProvider)) {
      AsyncData(value: Success(:final value)) => {
        for (final loan in value) loan.id: loan,
      },
      _ => const <String, ToolLoan>{},
    };
    final names = ref.watch(personnelNamesProvider);
    // What waits on a technician (2026-11-16): above the table, and on
    // each row it concerns.
    final open = switch (ref.watch(openToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <ToolRequest>[],
    };
    final waiting = {for (final request in open) request.toolId: request};
    // Scanned by the technician, for the custodian to confirm (2026-12-13).
    final toConfirm = [
      for (final request in open)
        if (request.isScanned) request,
    ];
    final forTechnician = [
      for (final request in open)
        if (request.isPending) request,
    ];

    final tools = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final out = tools
        ?.where(
          (tool) =>
              tool.status == ToolStatus.borrowed ||
              tool.status == ToolStatus.reserved,
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (toConfirm.isNotEmpty) ...[
          _WaitingRequests(requests: toConfirm, names: names, confirming: true),
          const SizedBox(height: DashMetrics.gutter),
        ],
        if (forTechnician.isNotEmpty) ...[
          _WaitingRequests(requests: forTechnician, names: names),
          const SizedBox(height: DashMetrics.gutter),
        ],
        DashboardCard(
          title: 'Tool assets & tracking',
          subtitle: tools == null
              ? 'Every tool, where it is, and who has it.'
              : [
                  '${tools.length} tool${tools.length == 1 ? '' : 's'}',
                  if ((out ?? 0) > 0) '$out out or reserved',
                ].join(' · '),
          contentPadding: const EdgeInsets.only(top: DashMetrics.bodyGap),
          trailing: FilledButton.icon(
            onPressed: () => showToolFormDialog(context),
            style: inventoryPrimaryButtonStyle(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add new tool'),
          ),
          child: _table(context, value, tools, loans, waiting, names),
        ),
      ],
    );
  }

  Widget _table(
    BuildContext context,
    AsyncValue<Result<List<Tool>>> value,
    List<Tool>? tools,
    Map<String, ToolLoan> loans,
    Map<String, ToolRequest> waiting,
    Map<String, String> names,
  ) {
    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    if (failure != null) {
      return InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [
          InventoryTableState(
            message: failure,
            icon: ShellIcons.cancelled,
            danger: true,
            action: OutlinedButton(
              onPressed: () => ref.invalidate(allToolsProvider),
              style: reportsDeskToolbarButtonStyle(),
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }
    if (tools == null) {
      return const InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [InventorySkeletonRows()],
      );
    }
    if (tools.isEmpty) {
      return const InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [
          InventoryTableState(
            icon: ShellIcons.tool,
            message:
                'No tools yet. Register the store’s tools with Add new tool.',
          ),
        ],
      );
    }

    final pages = (tools.length / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final rows = tools.skip(page * _pageSize).take(_pageSize);
    return InventoryTable(
      columns: _columns,
      minWidth: 880,
      footer: InventoryPager(
        page: page,
        pageSize: _pageSize,
        total: tools.length,
        noun: 'tool',
        onPage: (page) => setState(() => _page = page),
      ),
      children: [
        for (final tool in rows)
          _toolRow(context, tool, loans, waiting[tool.id], names),
      ],
    );
  }

  Widget _toolRow(
    BuildContext context,
    Tool tool,
    Map<String, ToolLoan> loans,
    ToolRequest? request,
    Map<String, String> names,
  ) {
    // Reserved: the technician it waits for, though they do not have it
    // yet (2026-11-16).
    final holder =
        tool.currentHolderId ??
        (tool.status == ToolStatus.reserved ? request?.personnelId : null);
    final holderName = holder == null ? null : names[holder] ?? 'A technician';
    final loan = tool.currentLoanId == null ? null : loans[tool.currentLoanId];
    final muted = DashColors.toneInk(DashTone.ended);

    return InventoryTableRow(
      key: ValueKey(tool.id),
      columns: _columns,
      onTap: () => showToolDetailsDialog(context, tool.id),
      cells: [
        Row(
          children: [
            Container(
              width: 40 / ShellMetrics.consoleScale,
              height: 40 / ShellMetrics.consoleScale,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ReportsDeskColors.inputFill,
                border: Border.all(color: ReportsDeskColors.divider),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.handyman_outlined, size: 18, color: muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InventoryTwoLine(
                title: tool.name,
                subtitle: tool.toolCode,
              ),
            ),
          ],
        ),
        ToneChip(label: tool.status.label, tone: toolStatusTone(tool.status)),
        Text(
          tool.condition.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashText.body,
        ),
        if (holderName == null)
          Text('—', style: DashText.body.copyWith(color: muted))
        else
          Row(
            children: [
              InventoryAvatarDot(name: holderName),
              const SizedBox(width: 8),
              Expanded(
                child: InventoryTwoLine(
                  title: holderName,
                  // Reserved, not lent: the name is who is to collect it.
                  subtitle: tool.status == ToolStatus.reserved
                      ? 'to collect'
                      : null,
                  titleStyle: DashText.body,
                ),
              ),
            ],
          ),
        InventoryRowIconButton(
          tooltip: 'QR label for ${tool.toolCode}',
          icon: Icons.qr_code_2_rounded,
          onPressed: () => showQrLabelDialog(context, QrLabel.tool(tool)),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: _toolAction(context, tool, holderName, loan, request),
            ),
            const SizedBox(width: 4),
            InventoryRowIconButton(
              tooltip: 'Delete ${tool.name}',
              icon: Icons.delete_outline_rounded,
              danger: true,
              onPressed: () => showDeleteToolDialog(context, tool),
            ),
          ],
        ),
      ],
    );
  }

  /// Since 2026-11-16 neither button moves the tool: Check out asks a
  /// technician to collect it, Check in asks for it back, and each waits
  /// for the technician to scan the tool. While one waits, the row says
  /// so; a checkout still waiting can be cancelled from here. Once the
  /// technician has scanned it, the row offers Confirm (2026-12-13).
  Widget _toolAction(
    BuildContext context,
    Tool tool,
    String? holderName,
    ToolLoan? loan,
    ToolRequest? request,
  ) {
    final muted = DashColors.toneInk(DashTone.ended);
    return switch (tool.status) {
      ToolStatus.reserved || ToolStatus.borrowed
          when request != null && request.isScanned =>
        FilledButton(
          onPressed: () => showConfirmHandoverDialog(
            context,
            ref,
            request,
            technicianName: holderName,
          ),
          style: inventoryPrimaryButtonStyle(compact: true),
          child: Text(
            request.kind == ToolRequestKind.checkOut
                ? 'Confirm checkout'
                : 'Confirm return',
          ),
        ),
      ToolStatus.available => FilledButton(
        onPressed: () => showCheckOutDialog(context, tool),
        style: inventoryPrimaryButtonStyle(compact: true),
        child: const Text('Check out'),
      ),
      ToolStatus.reserved => Tooltip(
        message:
            'Waiting for ${holderName ?? 'the technician'} to scan it and '
            'confirm. Cancel to put it back on the shelf.',
        child: TextButton(
          onPressed: request == null
              ? null
              : () => showCancelToolRequestDialog(
                  context,
                  ref,
                  request,
                  technicianName: holderName,
                ),
          style: inventoryQuietButtonStyle(),
          child: const Text('Cancel request'),
        ),
      ),
      ToolStatus.borrowed when request != null => () {
        final status = request.statusAt(DateTime.now());
        return Tooltip(
          message:
              '${toolRequestTiming(request)}. It is back once '
              '${holderName ?? 'the technician'} scans it.',
          child: Text(
            toolTransactionLabel(status),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.button.copyWith(
              color: DashColors.toneInk(toolTransactionTone(status)),
            ),
          ),
        );
      }(),
      ToolStatus.borrowed => TextButton(
        onPressed: tool.currentLoanId == null
            ? null
            : () => showCheckInDialog(
                context,
                tool: tool,
                loanId: tool.currentLoanId!,
                loan: loan,
                holderName: holderName,
              ),
        style: inventoryQuietButtonStyle(),
        child: const Text('Check in'),
      ),
      ToolStatus.inRepair => Tooltip(
        message: 'In repair. Bring it back from its details.',
        child: Text('Locked', style: DashText.button.copyWith(color: muted)),
      ),
      ToolStatus.retired => Text(
        'Retired',
        style: DashText.button.copyWith(color: muted),
      ),
    };
  }
}

/// The requests still waiting for a technician (2026-11-16): what is out
/// for collection, what has been asked back, what is late. Each can be
/// cancelled. Hidden when nothing waits.
///
/// [confirming]: the hand-overs a technician has scanned, waiting for the
/// custodian (2026-12-13, the administrator's feedback): each is
/// confirmed, or marked not handed over.
class _WaitingRequests extends ConsumerWidget {
  const _WaitingRequests({
    required this.requests,
    required this.names,
    this.confirming = false,
  });

  final List<ToolRequest> requests;

  /// Technicians' names by id.
  final Map<String, String> names;

  final bool confirming;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final late = requests
        .where(
          (request) => request.statusAt(now) == ToolTransactionStatus.overdue,
        )
        .length;
    return DashboardCard(
      title: confirming
          ? 'Waiting for your confirmation'
          : 'Waiting for a technician',
      subtitle: confirming
          ? '${requests.length} hand-over${requests.length == 1 ? '' : 's'} '
                'scanned by the technician. Confirm each once the tool has '
                'changed hands.'
          : [
              '${requests.length} request${requests.length == 1 ? '' : 's'} '
                  'waiting for the technician to scan the tool',
              if (late > 0) '$late overdue',
            ].join(' · '),
      dividerUnderHeader: true,
      contentPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, request) in requests.indexed) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: DashColors.divider),
            _WaitingRow(
              request: request,
              technician: names[request.personnelId] ?? 'A technician',
              now: now,
              confirming: confirming,
            ),
          ],
        ],
      ),
    );
  }
}

class _WaitingRow extends ConsumerWidget {
  const _WaitingRow({
    required this.request,
    required this.technician,
    required this.now,
    this.confirming = false,
  });

  final ToolRequest request;
  final String technician;
  final DateTime now;
  final bool confirming;

  static final DateFormat _when = DateFormat('MMM d, h:mm a');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = request.statusAt(now);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          sentenceCase(request.kind.label),
          style: DashText.caption.copyWith(
            color: DashColors.toneInk(DashTone.ended),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${request.toolName} · ${request.toolCode}',
          style: DashText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          confirming
              ? [
                  technician,
                  if (request.scannedAt case final at?)
                    'scanned ${_when.format(at.toLocal())}',
                  if (request.returnCondition case final condition?)
                    'says ${condition.label.toLowerCase()} condition',
                  if (request.kind == ToolRequestKind.checkOut)
                    ?request.purpose,
                ].join(' · ')
              : [
                  technician,
                  toolRequestTiming(request),
                  ?request.purpose,
                ].join(' · '),
          style: DashText.caption,
        ),
        if (confirming && request.returnNotes != null) ...[
          const SizedBox(height: 2),
          Text(
            '“${request.returnNotes}”',
            style: DashText.caption.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
        if (request.message case final message?) ...[
          const SizedBox(height: 2),
          Text(
            '“$message”',
            style: DashText.caption.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ToneChip(
          label: toolTransactionLabel(status),
          tone: toolTransactionTone(status),
        ),
        const SizedBox(width: 8),
        if (confirming) ...[
          TextButton(
            onPressed: () => showRejectHandoverDialog(
              context,
              ref,
              request,
              technicianName: technician,
            ),
            style: inventoryQuietButtonStyle(),
            child: const Text('Not handed over'),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: () => showConfirmHandoverDialog(
              context,
              ref,
              request,
              technicianName: technician,
            ),
            style: inventoryPrimaryButtonStyle(compact: true),
            child: Text(
              request.kind == ToolRequestKind.checkOut
                  ? 'Confirm checkout'
                  : 'Confirm return',
            ),
          ),
        ] else
          TextButton(
            onPressed: () => showCancelToolRequestDialog(
              context,
              ref,
              request,
              technicianName: technician,
            ),
            style: inventoryQuietButtonStyle(),
            child: const Text('Cancel'),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DashMetrics.cardPadding,
        vertical: 14,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 560
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [details, const SizedBox(height: 8), actions],
              )
            : Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 12),
                  actions,
                ],
              ),
      ),
    );
  }
}
