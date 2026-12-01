import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/section_card.dart';
import '../../preferences/data/models/admin_preferences.dart';
import 'dashboard_layout.dart';

/// Edit dashboard (2026-12-02): each widget shown or hidden, moved up or
/// down with buttons (the keyboard's way to reorder), and Reset to
/// default. Every change is saved with the administrator's account at
/// once, so the arrangement follows them to another computer.
class DashboardEditPanel extends ConsumerWidget {
  const DashboardEditPanel({super.key});

  static String _zoneOf(DashboardWidget widget) => switch (widget.zone) {
    DashboardZone.full => 'Across the page',
    DashboardZone.main => 'Main column',
    DashboardZone.side => 'Side column',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(dashboardLayoutProvider);

    Future<void> save(DashboardLayout next) async {
      final result = await ref
          .read(adminPreferencesRepositoryProvider)
          .setPreference(
            AdminPreferences.dashboardLayoutKey,
            next.toPreference(),
          );
      if (result case Error(:final failure) when context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }

    final order = layout.order;
    return SectionCard(
      title: 'Edit dashboard',
      subtitle:
          'Show, hide and reorder the widgets. Saved with your account, '
          'so they stay this way on any computer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, widget) in order.indexed)
            Container(
              key: ValueKey('dashboard-edit-${widget.name}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: !layout.hidden.contains(widget),
                    onChanged: (_) => save(layout.toggle(widget)),
                    semanticLabel: 'Show ${widget.label}',
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          style: AppTextStyles.tableCell.copyWith(
                            color: layout.hidden.contains(widget)
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(_zoneOf(widget), style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Move ${widget.label} up',
                    onPressed: i == 0
                        ? null
                        : () => save(layout.move(widget, -1)),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Move ${widget.label} down',
                    onPressed: i == order.length - 1
                        ? null
                        : () => save(layout.move(widget, 1)),
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: layout.isStandard
                    ? null
                    : () => save(DashboardLayout.standard),
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset to default'),
              ),
              Text(
                'Across-the-page widgets run the full width; main and side '
                'widgets between them share a row on a wide screen.',
                style: AppTextStyles.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
