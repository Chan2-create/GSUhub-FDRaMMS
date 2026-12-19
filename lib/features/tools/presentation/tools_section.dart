import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/enums/item_condition.dart';
import '../../../core/enums/tool_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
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
import 'widgets/decline_tool_dialog.dart';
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

/// What the Tools tab lists (the GSU Administrator, 2026-12-14: show the
/// tools not yet returned).
enum ToolFilter {
  all('All'),
  notReturned('Not yet returned'),
  inRepair('In repair');

  const ToolFilter(this.label);

  final String label;

  bool admits(Tool tool) => switch (this) {
    ToolFilter.all => true,
    ToolFilter.notReturned => tool.status == ToolStatus.borrowed,
    ToolFilter.inRepair => tool.status == ToolStatus.inRepair,
  };

  /// What an empty list says.
  String get empty => switch (this) {
    ToolFilter.all =>
      'No tools yet. Register the store’s tools with Add new tool.',
    ToolFilter.notReturned => 'Every tool has been returned.',
    ToolFilter.inRepair => 'No tool is in repair.',
  };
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
  ToolTransactionStatus.declined ||
  ToolTransactionStatus.expired => DashTone.ended,
};

/// "Tool assets & tracking", the tools half of the console's Inventory
/// page (Figure 15; Objective 6.B): every tool, its status and condition,
/// who has it, its QR label, and Check out, Check in and Delete.
///
/// Restyled on 2026-12-05 in the Dashboard's and Damage Reports' look.
///
/// Since 2026-12-16 the table filters to the tools not yet returned,
/// longest out first, or those in repair, and says under each name since
/// when the tool is out and for which work order. What waits is on the
/// tool's own line, the lines to confirm first: the two cards that listed
/// it above the table, and repeated its buttons, are gone.
class ToolsSection extends ConsumerStatefulWidget {
  const ToolsSection({
    required this.onFilter,
    this.filter = ToolFilter.all,
    super.key,
  });

  final ToolFilter filter;
  final ValueChanged<ToolFilter> onFilter;

  static Key filterKey(ToolFilter filter) =>
      ValueKey('tools-filter-${filter.name}');

  @override
  ConsumerState<ToolsSection> createState() => _ToolsSectionState();
}

class _ToolsSectionState extends ConsumerState<ToolsSection> {
  static const int _pageSize = 10;
  int _page = 0;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Tool', flex: 28),
    InventoryColumn('Status', flex: 14),
    InventoryColumn('Condition', flex: 11),
    InventoryColumn('Current user', flex: 29),
    InventoryColumn('QR', flex: 7, alignment: AlignmentDirectional.center),
    InventoryColumn(
      '',
      width: 232 / ShellMetrics.consoleScale,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  static final DateFormat _day = DateFormat('MMM d');
  static final DateFormat _time = DateFormat('MMM d, h:mm a');

  @override
  void didUpdateWidget(ToolsSection old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter) _page = 0;
  }

  /// "since Dec 3": since when a tool is out; "overdue since Dec 5" once
  /// its return date has passed.
  static String _outSince(ToolLoan loan, DateTime now) => loan.isOverdue(now)
      ? 'overdue since ${_day.format(loan.expectedReturnAt!.toLocal())}'
      : 'since ${_day.format(loan.borrowedAt.toLocal())}';

  /// Under the name on a line with an open request: what the technician
  /// asked or was asked, and since when.
  static String _asked(ToolRequest request) {
    String at(String what, DateTime? when) =>
        when == null ? what : '$what · ${_time.format(when.toLocal())}';
    return switch ((request.kind, request.isScanned)) {
      (ToolRequestKind.checkOut, true) => at(
        'wants to borrow',
        request.scannedAt,
      ),
      (ToolRequestKind.checkIn, true) => at('returning', request.scannedAt),
      (ToolRequestKind.checkOut, false) => at('to collect', request.checkoutAt),
      (ToolRequestKind.checkIn, false) => switch (request.dueAt) {
        final due? => 'return by ${_time.format(due.toLocal())}',
        null => 'asked to return it',
      },
    };
  }

  /// The line below it: the work order, and for a return the condition the
  /// technician gave.
  static String? _note(ToolRequest? request, ToolLoan? loan) {
    final workOrder = switch (loan?.workOrderId ?? request?.workOrderId) {
      final id? => DisplayId.workOrder(id),
      null => null,
    };
    final condition = switch (request?.returnCondition) {
      null => null,
      ItemCondition.broken => 'says it is broken',
      final condition => 'says ${condition.label.toLowerCase()} condition',
    };
    final parts = [?workOrder, ?condition];
    return parts.isEmpty ? null : parts.join(' · ');
  }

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
    // What waits on a technician or on GSU, on the row it concerns.
    final open = switch (ref.watch(openToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <ToolRequest>[],
    };
    final waiting = {for (final request in open) request.toolId: request};
    // Scanned by the technician, for the custodian to confirm (2026-12-13).
    final toConfirm = open.where((request) => request.isScanned).length;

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
        DashboardCard(
          title: 'Tool assets & tracking',
          subtitle: tools == null
              ? 'Every tool, where it is, and who has it.'
              : [
                  '${tools.length} tool${tools.length == 1 ? '' : 's'}',
                  if ((out ?? 0) > 0) '$out out or reserved',
                  if (toConfirm > 0) '$toConfirm to confirm',
                ].join(' · '),
          contentPadding: EdgeInsets.zero,
          trailing: FilledButton.icon(
            onPressed: () => showToolFormDialog(context),
            style: inventoryPrimaryButtonStyle(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add new tool'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DashMetrics.cardPadding,
                  DashMetrics.bodyGap,
                  DashMetrics.cardPadding,
                  DashMetrics.bodyGap,
                ),
                child: Wrap(
                  spacing: DashMetrics.controlGap,
                  runSpacing: DashMetrics.controlGap,
                  children: [
                    for (final filter in ToolFilter.values)
                      InventoryFilterPill(
                        key: ToolsSection.filterKey(filter),
                        label: filter.label,
                        count: tools?.where(filter.admits).length,
                        tone: switch (filter) {
                          // Where a tool to confirm is, whatever is chosen.
                          ToolFilter.all =>
                            toConfirm > 0 ? DashTone.waiting : null,
                          ToolFilter.notReturned => DashTone.active,
                          ToolFilter.inRepair => DashTone.waiting,
                        },
                        selected: widget.filter == filter,
                        onPressed: () => widget.onFilter(filter),
                      ),
                  ],
                ),
              ),
              _table(
                context,
                value,
                _shown(tools, loans, open),
                loans,
                waiting,
                names,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The tools the filter admits: first what waits for GSU to confirm, the
  /// latest scan at the top, then what waits for a technician, then the
  /// rest by tool ID. Those not yet returned go by how long they have been
  /// out, the longest first, after the ones to confirm.
  List<Tool>? _shown(
    List<Tool>? tools,
    Map<String, ToolLoan> loans,
    List<ToolRequest> open,
  ) {
    if (tools == null) return null;
    // What GSU has to confirm leads whatever the filter (2026-12-19):
    // under Not yet returned, a tool a technician asked to borrow is only
    // reserved, so its Confirm was hidden while "1 to confirm" was shown.
    final toConfirm = {
      for (final request in open)
        if (request.isScanned) request.toolId,
    };
    final shown = tools
        .where(
          (tool) => widget.filter.admits(tool) || toConfirm.contains(tool.id),
        )
        .toList();
    final byId = {for (final tool in shown) tool.id: tool};
    final scanned = [
      for (final request in open)
        if (request.isScanned) request,
    ]..sort((a, b) => _scan(b).compareTo(_scan(a)));
    final first = [for (final request in scanned) ?byId.remove(request.toolId)];
    if (widget.filter == ToolFilter.notReturned) {
      DateTime? since(Tool tool) => loans[tool.currentLoanId]?.borrowedAt;
      final rest = byId.values.toList()
        ..sort((a, b) {
          final (one, other) = (since(a), since(b));
          if (one == null || other == null) {
            return one == other ? 0 : (one == null ? 1 : -1);
          }
          return one.compareTo(other);
        });
      return [...first, ...rest];
    }
    for (final request in open) {
      if (byId.remove(request.toolId) case final tool?) first.add(tool);
    }
    return [...first, ...byId.values];
  }

  static DateTime _scan(ToolRequest request) =>
      request.scannedAt ?? request.requestedAt;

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
      return InventoryTable(
        columns: _columns,
        minWidth: 880,
        children: [
          InventoryTableState(
            icon: ShellIcons.tool,
            message: widget.filter.empty,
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
    final toConfirm = request != null && request.isScanned;

    return InventoryTableRow(
      key: ValueKey(tool.id),
      columns: _columns,
      highlight: toConfirm ? DashColors.toneDot(DashTone.waiting) : null,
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
        if (toConfirm)
          const ToneChip(label: 'To confirm', tone: DashTone.waiting)
        else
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
                  // Reserved, not lent: the name is who asked for it, or
                  // who is to collect it.
                  subtitle: request != null
                      ? _asked(request)
                      : loan == null
                      ? null
                      : _outSince(loan, DateTime.now()),
                  note: _note(request, loan),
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
            _toolEnd(context, tool, holderName, request),
          ],
        ),
      ],
    );
  }

  /// Since 2026-11-16 neither button moves the tool: Check out asks a
  /// technician to collect it, Check in asks for it back, and each waits
  /// for the technician to scan the tool. While one waits, the row says
  /// so. Once the technician has scanned it, the row offers Confirm
  /// (2026-12-13).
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
      ToolStatus.reserved || ToolStatus.borrowed when request != null => () {
        final status = request.statusAt(DateTime.now());
        return Tooltip(
          message: request.kind == ToolRequestKind.checkOut
              ? '${toolRequestTiming(request)}. Waiting for '
                    '${holderName ?? 'the technician'} to scan it.'
              : '${toolRequestTiming(request)}. It is back once '
                    '${holderName ?? 'the technician'} scans it.',
          child: Text(
            status == ToolTransactionStatus.pendingConfirmation
                ? 'Waiting for scan'
                : toolTransactionLabel(status),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.button.copyWith(
              color: DashColors.toneInk(toolTransactionTone(status)),
            ),
          ),
        );
      }(),
      // Its request is still loading.
      ToolStatus.reserved => Text(
        'Reserved',
        style: DashText.button.copyWith(color: muted),
      ),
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
      ToolStatus.inRepair => TextButton(
        onPressed: () => bringBackFromRepair(context, ref, tool),
        style: inventoryQuietButtonStyle(),
        child: const Text('Back from repair'),
      ),
      ToolStatus.retired => Text(
        'Retired',
        style: DashText.button.copyWith(color: muted),
      ),
    };
  }

  /// The end of a tool's line: Delete, or while a request about the tool
  /// is open, the × that turns it down (2026-12-16).
  Widget _toolEnd(
    BuildContext context,
    Tool tool,
    String? holderName,
    ToolRequest? request,
  ) {
    if (request == null) {
      return InventoryRowIconButton(
        tooltip: 'Delete ${tool.name}',
        icon: Icons.delete_outline_rounded,
        danger: true,
        onPressed: () => showDeleteToolDialog(context, tool),
      );
    }
    final checkOut = request.kind == ToolRequestKind.checkOut;
    final (tooltip, open) = switch ((request.isScanned, checkOut)) {
      (true, true) => (
        'Decline ${holderName ?? 'the technician'}’s request',
        showDeclineCheckoutDialog,
      ),
      (true, false) => ('Not received yet', showNotReceivedDialog),
      (false, true) => (
        'Cancel the checkout of ${tool.name}',
        showCancelToolRequestDialog,
      ),
      (false, false) => (
        'Cancel the return of ${tool.name}',
        showCancelToolRequestDialog,
      ),
    };
    return InventoryRowIconButton(
      tooltip: tooltip,
      icon: Icons.close_rounded,
      danger: true,
      onPressed: () => open(context, ref, request, technicianName: holderName),
    );
  }
}
