import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/action_sheet.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../shells/personnel/personnel_shell.dart';
import '../../inventory/data/models/inventory_item.dart';
import '../../tools/data/models/tool_loan.dart';
import '../../tools/data/models/tool_request.dart';
import '../../tools/presentation/tool_sheets.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/personnel/personnel_providers.dart';
import '../../work_orders/presentation/personnel/widgets/personnel_widgets.dart';
import '../data/models/recorded_material.dart';
import 'material_sheets.dart';

/// The Materials tab (Objective 5.C; Chris's export Group 43): what GSU is
/// waiting on, the tools the technician has out, and the materials
/// recorded on each open work order.
///
/// Since 2026-12-05 (redesign Phase 4) each part is a section with its
/// count, the most urgent first, and each row has its facts and one ⋮:
/// no scan button on every row. The page's one scan of its own is Return
/// tools, which returns several in a row; the bar's gold + scans anything.
///
/// Group 43 also draws pre-assigned materials and material requests; both
/// belong to Objective 6 (Chris, 2026-10-12), on each work order's
/// Request Materials page, which a job's ⋮ opens.
class PersonnelMaterialsScreen extends ConsumerWidget {
  const PersonnelMaterialsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: EdgeInsets.fromLTRB(16, 20, 16, personnelBottomInset(context)),
    children: [
      Semantics(
        header: true,
        child: Text(
          'Materials & Tools',
          style: AppTextStyles.personnelGreeting,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Record what you use on each job, and the tools you borrow. '
        'Tap + to scan a material or tool.',
        style: AppTextStyles.personnelSubtitle,
      ),
      const _WaitingForYou(),
      const _WaitingForGsu(),
      const SizedBox(height: AppSpacing.xl),
      const _ToolsWithYou(),
      const SizedBox(height: AppSpacing.xl),
      const _MaterialsUsed(),
    ],
  );
}

/// A section's title with how many it holds, and its one action if it has
/// one.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {required this.count, this.action});

  final String title;
  final int? count;
  final Widget? action;

  @override
  Widget build(BuildContext context) => PersonnelSectionTitle(
    title,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (count case final n?) CountBadge(count: n, showZero: true),
        if (action case final action?) ...[
          const SizedBox(width: AppSpacing.sm),
          action,
        ],
      ],
    ),
  );
}

/// What GSU has asked of the technician about tools and is still waiting
/// for (2026-11-16): a tool to collect, a tool to bring back, the late
/// ones first, then the soonest due. Nothing shows when nothing waits.
class _WaitingForYou extends ConsumerWidget {
  const _WaitingForYou();

  /// Late first, then by when it is due.
  static int _urgency(ToolRequest a, ToolRequest b) {
    final now = DateTime.now();
    final lateA = a.statusAt(now) == ToolTransactionStatus.overdue;
    final lateB = b.statusAt(now) == ToolTransactionStatus.overdue;
    if (lateA != lateB) return lateA ? -1 : 1;
    final whenA = a.dueAt ?? a.checkoutAt ?? a.requestedAt;
    final whenB = b.dueAt ?? b.checkoutAt ?? b.requestedAt;
    return whenA.compareTo(whenB);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = switch (ref.watch(myToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final request in value)
          if (request.isPending) request,
      ]..sort(_urgency),
      _ => const <ToolRequest>[],
    };
    final loans = switch (ref.watch(myToolLoansProvider)) {
      AsyncData(value: Success(:final value)) => {
        for (final loan in value) loan.id: loan,
      },
      _ => const <String, ToolLoan>{},
    };
    if (waiting.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xl),
        _SectionHeader('Waiting for you', count: waiting.length),
        const SizedBox(height: 12),
        for (final request in waiting) ...[
          ToolRequestCard(
            request: request,
            onActions: () => showToolRequestActions(
              context,
              ref,
              request,
              loan: loans[request.loanId],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// The tools the technician has scanned, to collect or to hand back,
/// that GSU has yet to confirm (2026-12-13, the administrator's
/// feedback): nothing to do but wait for the custodian. Nothing shows
/// when nothing waits.
class _WaitingForGsu extends ConsumerWidget {
  const _WaitingForGsu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scanned = switch (ref.watch(myToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => [
        for (final request in value)
          if (request.isScanned) request,
      ],
      _ => const <ToolRequest>[],
    };
    if (scanned.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xl),
        _SectionHeader('Waiting for GSU', count: scanned.length),
        const SizedBox(height: 4),
        Text(
          'You scanned these. Wait for GSU to confirm before you take a '
          'tool; a return counts once GSU has it back.',
          style: AppTextStyles.personnelCardBody,
        ),
        const SizedBox(height: 12),
        for (final request in scanned) ...[
          ToolRequestCard(request: request),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// The tools out with the technician: GSU's requests for them back and
/// the late ones first, then the oldest borrowed. Return tools scans them
/// back one after another; one handed back and waiting for GSU is not
/// scanned again.
class _ToolsWithYou extends ConsumerWidget {
  const _ToolsWithYou();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Returns asked for or scanned, by the loan they would close.
    final returnRequests = switch (ref.watch(myToolRequestsProvider)) {
      AsyncData(value: Success(:final value)) => {
        for (final request in value)
          if (request.isOpen && request.kind == ToolRequestKind.checkIn)
            request.loanId!: request,
      },
      _ => const <String, ToolRequest>{},
    };
    final loansValue = ref.watch(myToolLoansProvider);
    final loans = switch (loansValue) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    // Still to hand back: not already scanned and waiting for GSU.
    final toReturn = [
      for (final loan in loans ?? const <ToolLoan>[])
        if (!(returnRequests[loan.id]?.isScanned ?? false)) loan,
    ];
    final now = DateTime.now();
    int urgency(ToolLoan a, ToolLoan b) {
      int rank(ToolLoan loan) {
        final request = returnRequests[loan.id];
        if (ToolLoanRow.isLate(loan, request, now)) return 0;
        return request != null ? 1 : 2;
      }

      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.borrowedAt.compareTo(b.borrowedAt);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          'Tools with you',
          count: loans?.length,
          action: toReturn.isNotEmpty
              ? TextButton.icon(
                  onPressed: () => returnToolsByScan(
                    context,
                    ref,
                    loans: toReturn,
                    requests: returnRequests,
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Return tools'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                )
              : null,
        ),
        const SizedBox(height: 12),
        AsyncValueView<List<ToolLoan>>(
          value: loansValue,
          loading: Skeleton.cards(count: 1, height: 72),
          onRetry: () => ref.invalidate(myToolLoansProvider),
          isEmpty: (loans) => loans.isEmpty,
          emptyIcon: Icons.handyman_rounded,
          emptyMessage:
              'You have no tools out. Tap + to scan a tool, or borrow one '
              'from a work order.',
          data: (list) {
            final sorted = [...list]..sort(urgency);
            return PersonnelCard(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Column(
                children: [
                  for (final loan in sorted) ...[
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
                    if (loan != sorted.last) const Divider(height: 8),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// The materials recorded on each open work order, as one card per job.
class _MaterialsUsed extends ConsumerWidget {
  const _MaterialsUsed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(myWorkOrdersProvider);
    final open = switch (orders) {
      AsyncData(value: Success(:final value)) => [
        for (final order in value)
          if (MyWork.isOpen(order.status)) order,
      ],
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader('Materials used on open jobs', count: open?.length),
        const SizedBox(height: 12),
        AsyncValueView<List<WorkOrder>>(
          value: orders,
          loading: Skeleton.cards(count: 2, height: 72),
          onRetry: () => ref.invalidate(myWorkOrdersProvider),
          isEmpty: (list) => !list.any((order) => MyWork.isOpen(order.status)),
          emptyIcon: Icons.inventory_2_rounded,
          emptyMessage: 'No open work orders to record materials on.',
          data: (list) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final order in list)
                if (MyWork.isOpen(order.status)) ...[
                  _WorkOrderMaterials(workOrder: order),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One open job's recorded materials (Group 43): its number and place,
/// then each item with its amount and stock. The job's ⋮ records a
/// material, asks GSU for more, or opens the job; each material's ⋮
/// changes its amount or removes it.
class _WorkOrderMaterials extends ConsumerWidget {
  const _WorkOrderMaterials({required this.workOrder});

  final WorkOrder workOrder;

  void _jobActions(BuildContext context) => showActionSheet(
    context,
    title: DisplayId.workOrder(workOrder.id),
    subtitle: [?workOrder.facilityName, workOrder.title].join(' - '),
    actions: [
      SheetAction(
        label: 'Record a material used',
        detail: 'Or scan its code with the gold +',
        icon: Icons.add_rounded,
        onSelected: () =>
            showRecordMaterialSheet(context, workOrderId: workOrder.id),
      ),
      SheetAction(
        label: 'Request materials',
        detail: 'Ask GSU for what the job still needs',
        icon: Icons.add_shopping_cart_rounded,
        onSelected: () => context.push(
          RoutePaths.personnelWorkOrderMaterialsFor(workOrder.id),
        ),
      ),
      SheetAction(
        label: 'Open work order',
        icon: Icons.assignment_rounded,
        onSelected: () =>
            context.push(RoutePaths.personnelWorkOrderFor(workOrder.id)),
      ),
    ],
  );

  void _materialActions(
    BuildContext context,
    WidgetRef ref,
    RecordedMaterial material,
  ) => showActionSheet(
    context,
    title: material.usage.itemName,
    subtitle:
        '${formatQuantity(material.usage.quantityUsed)} '
        '${material.usage.unitOfMeasurement} on '
        '${DisplayId.workOrder(workOrder.id)}',
    actions: [
      SheetAction(
        label: 'Change amount',
        icon: Icons.edit_rounded,
        onSelected: () => editRecordedMaterial(
          context,
          ref,
          workOrderId: workOrder.id,
          material: material,
        ),
      ),
      SheetAction(
        label: 'Remove',
        detail:
            'Take it off this job; nothing comes off stock until you '
            'submit the job',
        icon: Icons.delete_outline_rounded,
        destructive: true,
        onSelected: () => removeRecordedMaterial(
          context,
          ref,
          workOrderId: workOrder.id,
          material: material,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = switch (ref.watch(inventoryItemsProvider)) {
      AsyncData(value: Success(:final value)) => {
        for (final item in value) item.id: item,
      },
      _ => const <String, InventoryItem>{},
    };
    final name = DisplayId.workOrder(workOrder.id);

    return PersonnelCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.push(
                    RoutePaths.personnelWorkOrderFor(workOrder.id),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: AppTextStyles.personnelWorkOrderId.copyWith(
                            color: AppColors.trackingAccentText,
                          ),
                        ),
                        Text(
                          [
                            ?workOrder.facilityName,
                            workOrder.title,
                          ].join(' - '),
                          style: AppTextStyles.personnelCardTitle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              RowActionsButton(
                rowName: name,
                onPressed: () => _jobActions(context),
              ),
            ],
          ),
          const Divider(height: 12),
          AsyncValueView<List<RecordedMaterial>>(
            value: ref.watch(recordedMaterialsProvider(workOrder.id)),
            loadingHeight: 40,
            onRetry: () =>
                ref.invalidate(recordedMaterialsProvider(workOrder.id)),
            isEmpty: (list) => list.isEmpty,
            emptyIcon: Icons.inventory_2_rounded,
            emptyMessage:
                'Nothing recorded yet. Record a material from the ⋮, or scan '
                'its code with the gold +.',
            data: (list) => Column(
              children: [
                for (final material in list)
                  InkWell(
                    onTap: () => _materialActions(context, ref, material),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  material.usage.itemName,
                                  style: AppTextStyles.personnelCardTitle,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Text(
                                      '${formatQuantity(material.usage.quantityUsed)} '
                                      '${material.usage.unitOfMeasurement}',
                                      style: AppTextStyles.personnelCardBody
                                          .copyWith(
                                            color: AppColors.trackingAccentText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    if (stock[material.inventoryItemId]
                                        case final item?) ...[
                                      const SizedBox(width: AppSpacing.sm),
                                      StockChip(item: item),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          RowActionsButton(
                            rowName: material.usage.itemName,
                            onPressed: () =>
                                _materialActions(context, ref, material),
                          ),
                        ],
                      ),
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
