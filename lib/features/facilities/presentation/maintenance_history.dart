import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/quantity_format.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/status_chip.dart';
import '../../accomplishment/data/models/recorded_material.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/personnel/personnel_providers.dart';
import '../../work_orders/presentation/work_order_providers.dart';

/// What a maintenance history is for (2026-12-01).
enum HistoryScope { room, building, asset }

/// One damage report in a history, with its work order when it has one.
class HistoryEntry {
  const HistoryEntry({required this.report, this.workOrder});

  final DamageReport report;
  final WorkOrder? workOrder;
}

/// The reports about one room, building or piece of equipment, newest
/// first, each with its work order (2026-12-01). A building's are those
/// of its rooms ([roomBuildings]: each room's building id).
List<HistoryEntry> maintenanceHistoryOf({
  required HistoryScope scope,
  required String id,
  required List<DamageReport> reports,
  required List<WorkOrder> workOrders,
  Map<String, String> roomBuildings = const {},
}) {
  final byId = {for (final workOrder in workOrders) workOrder.id: workOrder};
  bool about(DamageReport report) => switch (scope) {
    HistoryScope.room => report.facilityId == id,
    HistoryScope.asset => report.assetId == id,
    HistoryScope.building => roomBuildings[report.facilityId] == id,
  };
  return [
    for (final report in reports)
      if (about(report))
        HistoryEntry(report: report, workOrder: byId[report.workOrderId]),
  ]..sort((a, b) => b.report.submittedAt.compareTo(a.report.submittedAt));
}

/// The maintenance history of [name] (2026-12-01): every report about it,
/// when it was filed, the work order, who did the work, the materials
/// used, and how it ended. Read-only; a report opens its page.
Future<void> showMaintenanceHistory(
  BuildContext context, {
  required HistoryScope scope,
  required String id,
  required String name,
}) => showDialog<void>(
  context: context,
  builder: (_) => _HistoryDialog(scope: scope, id: id, name: name),
);

class _HistoryDialog extends ConsumerWidget {
  const _HistoryDialog({
    required this.scope,
    required this.id,
    required this.name,
  });

  final HistoryScope scope;
  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(reportsStreamProvider);
    final workOrders = switch (ref.watch(workOrdersStreamProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <WorkOrder>[],
    };
    final rooms = scope == HistoryScope.building
        ? ref.watch(roomBuildingsProvider)
        : const <String, String>{};
    final assignees = ref.watch(reportAssigneesProvider);

    final Widget body = switch (reports) {
      AsyncData(value: Success(:final value)) => () {
        final entries = maintenanceHistoryOf(
          scope: scope,
          id: id,
          reports: value,
          workOrders: workOrders,
          roomBuildings: rooms,
        );
        if (entries.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No damage reports about it yet. Reports filed for it, and the '
              'work done on them, will be listed here.',
              style: AppType.bodySmall,
            ),
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const Divider(height: 24),
          itemBuilder: (context, i) => _EntryTile(
            entry: entries[i],
            doneBy: assignees[entries[i].report.id],
          ),
        );
      }(),
      AsyncData(value: Error(:final failure)) => Text(
        'Could not load the history: ${failure.message} Close this and '
        'try again.',
        style: AppType.bodySmall,
      ),
      AsyncError() => Text(
        'Could not load the history. Close this and try again.',
        style: AppType.bodySmall,
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };

    return AlertDialog(
      title: Text('Maintenance history: $name'),
      content: SizedBox(width: 640, height: 480, child: body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, this.doneBy});

  final HistoryEntry entry;
  final String? doneBy;

  static final DateFormat _day = DateFormat('MMM d, y');

  /// How the report ended, or where it stands.
  String get _outcome {
    final report = entry.report;
    final workOrder = entry.workOrder;
    if (report.rejectionReason case final reason?) return 'Rejected: $reason';
    final done = workOrder?.completedAt;
    if (done != null) return 'Completed ${_day.format(done.toLocal())}';
    return report.status.title;
  }

  @override
  Widget build(BuildContext context) {
    final report = entry.report;
    final workOrder = entry.workOrder;
    return InkWell(
      onTap: () {
        Navigator.of(context).pop();
        context.go(RoutePaths.adminReportDetailFor(report.id));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${DisplayId.report(report.id)} · ${report.title}',
                    style: AppType.label,
                  ),
                ),
                StatusChip.report(report.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                'Filed ${_day.format(report.submittedAt.toLocal())}',
                if (workOrder != null) DisplayId.workOrder(workOrder.id),
                if (doneBy != null) 'Done by $doneBy',
                _outcome,
              ].join(' · '),
              style: AppType.bodySmall,
            ),
            // What the technician found (2026-12-05): the history's most
            // useful line the next time it breaks.
            if (workOrder?.diagnosis case final diagnosis?) ...[
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Diagnosis: ',
                      style: AppType.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: diagnosis),
                  ],
                ),
                style: AppType.bodySmall,
              ),
            ],
            if (workOrder != null) _Materials(workOrderId: workOrder.id),
          ],
        ),
      ),
    );
  }
}

/// "Materials: LED bulb × 3 pc, Wire × 2 m", or nothing when none were
/// recorded.
class _Materials extends ConsumerWidget {
  const _Materials({required this.workOrderId});

  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final used = switch (ref.watch(recordedMaterialsProvider(workOrderId))) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <RecordedMaterial>[],
    };
    if (used.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        'Materials: ${used.map((m) => '${m.usage.itemName} × ${QuantityFormat.withUnit(m.usage.quantityUsed, m.usage.unitOfMeasurement)}').join(', ')}',
        style: AppType.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
