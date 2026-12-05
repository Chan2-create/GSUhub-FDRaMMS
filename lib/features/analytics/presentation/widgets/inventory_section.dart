import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/di/service_providers.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/quantity_format.dart';
import '../../../../core/utils/result.dart';
import '../../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../../inventory/presentation/inventory_providers.dart';
import '../analytics_providers.dart';
import '../inventory_usage.dart';
import 'analytics_desk_parts.dart';

/// Analytics' Inventory section (Objective 6.C, Chris's decision
/// 2026-10-13): the materials used most in the period, and the inventory
/// report as a CSV. Restyled 2026-12-05 as a Dashboard card with its
/// ranked bars; the export is unchanged.
class InventoryAnalyticsSection extends ConsumerWidget {
  const InventoryAnalyticsSection({super.key});

  static const int _shown = 8;

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final (items, movements) = switch ((
      ref.read(inventoryItemsProvider).value,
      ref.read(inventoryMovementsProvider).value,
    )) {
      (Success(value: final items), Success(value: final movements)) => (
        items,
        movements,
      ),
      _ => (null, null),
    };
    if (items == null || movements == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('The inventory is still loading. Try again.'),
        ),
      );
      return;
    }
    final range = ref.read(analyticsRangeProvider);
    final now = DateTime.now();
    final name = InventoryUsage.fileName(range, now);
    final saved = await ref
        .read(fileDownloadServiceProvider)
        .saveText(
          fileName: name,
          contents: InventoryUsage.buildCsv(
            items: items,
            movements: movements,
            range: range,
            now: now,
          ),
        );
    messenger.showSnackBar(switch (saved) {
      Success() => SnackBar(content: Text('Inventory report saved to $name.')),
      Error(:final failure) => SnackBar(
        content: Text(failure.message),
        backgroundColor: AppColors.error,
      ),
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(analyticsRangeProvider).label.toLowerCase();
    final value = ref.watch(mostUsedMaterialsProvider);

    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    final uses = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };

    final Widget child;
    if (failure != null) {
      child = InventoryTableState(
        message: failure,
        icon: ShellIcons.cancelled,
        danger: true,
        action: OutlinedButton(
          onPressed: () => ref
            ..invalidate(inventoryMovementsProvider)
            ..invalidate(inventoryItemsProvider),
          style: reportsDeskToolbarButtonStyle(),
          child: const Text('Try again'),
        ),
      );
    } else if (uses == null) {
      child = const InventorySkeletonRows(count: 3);
    } else if (uses.isEmpty) {
      child = AnalyticsEmpty(
        'No materials were used in the $period.',
        icon: ShellIcons.inventory,
        height: 140,
      );
    } else {
      final shown = uses.take(_shown).toList();
      final peak = shown.first.jobs;
      child = Column(
        children: [
          for (final (i, use) in shown.indexed) ...[
            if (i > 0) const SizedBox(height: DashMetrics.bodyGap),
            _UseBar(use: use, fraction: peak == 0 ? 0 : use.jobs / peak),
          ],
        ],
      );
    }

    return DashboardCard(
      title: 'Most used materials',
      subtitle:
          'Materials deducted on accomplishment reports in the $period, '
          'by how many jobs used them.',
      trailing: OutlinedButton.icon(
        onPressed: () => _export(context, ref),
        style: reportsDeskToolbarButtonStyle(),
        icon: ShellIcon(
          ShellIcons.download,
          size: 16,
          color: AppColors.textPrimary,
        ),
        label: const Text('Export inventory report'),
      ),
      child: child,
    );
  }
}

class _UseBar extends StatelessWidget {
  const _UseBar({required this.use, required this.fraction});

  final MaterialUse use;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final value = use.value;
    final jobs = '${use.jobs} job${use.jobs == 1 ? '' : 's'}';
    return AnalyticsBarRow(
      label: use.name,
      value:
          '${QuantityFormat.withUnit(use.quantity, use.unit)} · $jobs'
          '${value == null ? '' : ' · ${QuantityFormat.pesos(value)}'}',
      semanticLabel:
          '${use.name}: ${QuantityFormat.withUnit(use.quantity, use.unit)} '
          'on $jobs',
      fraction: fraction,
      color: DashColors.series[1],
    );
  }
}
