import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../preferences/data/models/admin_preferences.dart';
import '../../preferences/presentation/preferences_providers.dart';
import 'widgets/settings_parts.dart';

/// What this week's summary would say, read when the tab opens.
final weeklySummaryPreviewProvider =
    FutureProvider.autoDispose<Result<WeeklySummary>>(
      (ref) =>
          ref.watch(adminPreferencesRepositoryProvider).weeklySummaryPreview(),
    );

/// Settings → Weekly summary (2026-12-02): the signed-in administrator's
/// own choice to get the week's figures by email, and on which day, with
/// a preview of what it would say. Saved at once, with their account.
///
/// Sending is not switched on yet: GSU has not chosen an email service
/// (docs/weekly_summary.md). The tab says so rather than let anyone wait
/// for an email that cannot come.
class WeeklySummarySettingsSection extends ConsumerWidget {
  const WeeklySummarySettingsSection({super.key});

  static String dayLabel(String day) => day[0].toUpperCase() + day.substring(1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = WeeklySummarySettings.of(
      ref.watch(adminPreferencesProvider),
    );

    Future<void> save(WeeklySummarySettings next) async {
      final result = await ref
          .read(adminPreferencesRepositoryProvider)
          .setPreference(
            AdminPreferences.weeklySummaryKey,
            next.toPreference(),
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.fold(
              (_) => next.enabled
                  ? 'Weekly summary on, every ${dayLabel(next.day)}.'
                  : 'Weekly summary off.',
              (failure) => failure.message,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Weekly summary',
          description:
              'The week\'s new reports, completed and overdue work, stuck '
              'reports, low-stock materials and the busiest buildings, by '
              'email, with a link to the dashboard. Your own choice: other '
              'administrators choose for themselves.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Email me a weekly summary'),
                value: settings.enabled,
                onChanged: (on) => save(settings.copyWith(enabled: on)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const ValueKey('weekly-summary-day'),
                initialValue: settings.day,
                decoration: const InputDecoration(
                  labelText: 'Day',
                  helperText: 'It covers the seven days before that morning.',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final day in weeklySummaryDays)
                    DropdownMenuItem(value: day, child: Text(dayLabel(day))),
                ],
                onChanged: settings.enabled
                    ? (day) {
                        if (day != null) save(settings.copyWith(day: day));
                      }
                    : null,
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.statusWorkingFill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.statusWorkingInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Emails are not being sent yet: GSU has still to '
                          'choose an email service. Your choice is saved and '
                          'applies once it is set up.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.statusWorkingInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SettingsGroup(
          title: 'This week\'s summary',
          description: 'What the email would say if it went out now.',
          child: AsyncValueView<WeeklySummary>(
            value: ref.watch(weeklySummaryPreviewProvider),
            onRetry: () => ref.invalidate(weeklySummaryPreviewProvider),
            data: (summary) => _Preview(summary: summary),
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.summary});

  final WeeklySummary summary;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.tableCell)),
          Text(
            value,
            style: AppTextStyles.tableCell.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    Widget list(String title, List<String> items, String empty) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          if (items.isEmpty)
            Text(empty, style: AppTextStyles.bodySmall)
          else
            for (final item in items)
              Text('• $item', style: AppTextStyles.tableCell),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line('New reports', '${summary.newReports}'),
        line('Completed work orders', '${summary.completed}'),
        line('Overdue work orders', '${summary.overdue}'),
        line('Stuck reports', '${summary.stuck}'),
        list('Low on stock', summary.lowStock, 'Nothing.'),
        list('Most open reports', summary.topBuildings, 'None open.'),
      ],
    );
  }
}
