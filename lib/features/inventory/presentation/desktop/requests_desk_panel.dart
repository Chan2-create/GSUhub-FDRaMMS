import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/enums/material_request_status.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/utils/result.dart';
import '../../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../work_orders/presentation/work_order_providers.dart';
import '../../data/models/material_request.dart';
import '../inventory_providers.dart';
import '../widgets/request_review.dart';
import 'inventory_desk_parts.dart';

/// The Requests tab (2026-12-05): technicians' requests for materials in
/// one card, what waits for review first; Recently decided shows the
/// last five approved or declined. Approve and Decline open the review
/// dialog they always did.
class RequestsDeskPanel extends ConsumerStatefulWidget {
  const RequestsDeskPanel({super.key});

  @override
  ConsumerState<RequestsDeskPanel> createState() => _RequestsDeskPanelState();
}

class _RequestsDeskPanelState extends ConsumerState<RequestsDeskPanel> {
  bool _decided = false;

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(recentMaterialRequestsProvider);
    final titles = switch (ref.watch(workOrdersStreamProvider)) {
      AsyncData(value: Success(:final value)) => {
        for (final order in value) order.id: order.title,
      },
      _ => const <String, String>{},
    };
    final requests = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final pending = requests?.where((request) => request.isPending).toList();
    final decided = requests
        ?.where((request) => !request.isPending)
        .take(5)
        .toList();

    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };

    Widget body;
    if (failure != null) {
      body = InventoryTableState(
        message: failure,
        icon: ShellIcons.cancelled,
        danger: true,
        action: OutlinedButton(
          onPressed: () => ref.invalidate(recentMaterialRequestsProvider),
          style: reportsDeskToolbarButtonStyle(),
          child: const Text('Try again'),
        ),
      );
    } else if (requests == null) {
      body = const InventorySkeletonRows(count: 3);
    } else {
      final shown = _decided ? decided! : pending!;
      body = shown.isEmpty
          ? InventoryTableState(
              icon: ShellIcons.inbox,
              message: requests.isEmpty
                  ? 'No material has been requested yet. Technicians ask for '
                        'materials from a work order in the mobile app; the '
                        'requests arrive here.'
                  : _decided
                  ? 'Nothing has been decided yet.'
                  : 'No request is waiting for review.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, request) in shown.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, thickness: 1, color: DashColors.divider),
                  _RequestRow(
                    request: request,
                    workOrderTitle: titles[request.workOrderId],
                  ),
                ],
              ],
            );
    }

    return DashboardCard(
      title: 'Material requests',
      subtitle:
          'Technicians ask from a work order in the mobile app. Approving '
          'pre-assigns the materials; stock comes off when the work is '
          'reported.',
      dividerUnderHeader: true,
      contentPadding: EdgeInsets.zero,
      trailing: Wrap(
        spacing: DashMetrics.controlGap,
        runSpacing: DashMetrics.controlGap,
        children: [
          InventoryFilterPill(
            label: 'Waiting',
            count: pending?.length,
            tone: DashTone.waiting,
            selected: !_decided,
            onPressed: () => setState(() => _decided = false),
          ),
          InventoryFilterPill(
            label: 'Recently decided',
            count: decided?.length,
            selected: _decided,
            onPressed: () => setState(() => _decided = true),
          ),
        ],
      ),
      child: body,
    );
  }
}

/// One request: its number and state, who asked and when, for which work
/// order, what, and why; Approve and Decline while it waits.
class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request, this.workOrderTitle});

  final MaterialRequest request;
  final String? workOrderTitle;

  static const double _px = 1 / ShellMetrics.consoleScale;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (request.status) {
      MaterialRequestStatus.pending => ('Pending', DashTone.waiting),
      MaterialRequestStatus.approved => ('Approved', DashTone.done),
      MaterialRequestStatus.declined => ('Declined', DashTone.danger),
    };
    final muted = DashColors.toneInk(DashTone.ended);

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              DisplayId.materialRequest(request.id),
              style: DashText.caption.copyWith(
                color: muted,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            ToneChip(label: label, tone: tone),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          materialLinesSummary(request.items),
          style: DashText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${request.requestedByName} · '
              '${RelativeTime.ago(request.createdAt)}',
              style: DashText.caption,
            ),
            Text('·', style: DashText.caption),
            Semantics(
              link: true,
              child: InkWell(
                onTap: () => context.go(
                  RoutePaths.adminWorkOrderDetailFor(request.workOrderId),
                ),
                borderRadius: BorderRadius.circular(4),
                child: Text(
                  '${DisplayId.workOrder(request.workOrderId)}'
                  '${workOrderTitle == null ? '' : ' · $workOrderTitle'}',
                  style: DashText.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (request.note case final note?) ...[
          const SizedBox(height: 8),
          _Quote(text: note),
        ],
        if (request.adminNote case final note?) ...[
          const SizedBox(height: 6),
          Text(
            'GSU: “$note”',
            style: DashText.caption.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );

    final actions = request.isPending
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () =>
                    showReviewRequestDialog(context, request, approve: false),
                style: reportsDeskToolbarButtonStyle(),
                child: const Text('Decline'),
              ),
              FilledButton(
                onPressed: () =>
                    showReviewRequestDialog(context, request, approve: true),
                style: inventoryPrimaryButtonStyle(),
                child: const Text('Approve'),
              ),
            ],
          )
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DashMetrics.cardPadding,
        vertical: 16 * _px,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actions == null) return details;
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [details, const SizedBox(height: 12), actions],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: details),
              const SizedBox(width: 16),
              actions,
            ],
          );
        },
      ),
    );
  }
}

/// What the technician wrote, set off by a rule at its start.
class _Quote extends StatelessWidget {
  const _Quote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.only(start: 10, top: 2, bottom: 2),
    decoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(color: DashColors.outline, width: 2),
      ),
    ),
    child: Text(
      '“$text”',
      style: DashText.caption.copyWith(
        color: AppColors.textSecondary,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}
