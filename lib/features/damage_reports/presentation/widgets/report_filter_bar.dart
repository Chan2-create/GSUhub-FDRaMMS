import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/damage_categories.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/widgets/filter_select.dart';
import '../report_providers.dart';

/// Damage Type / Priority / Status filters and "Clear all filters"
/// (Figma `198:2794`).
///
/// The damage types are the manuscript's seven categories, not the
/// mockup's "HVAC / Furniture / Mechanical" — those are placeholders, and
/// a filter offering a category no report can carry would never match.
class ReportFilterBar extends ConsumerWidget {
  const ReportFilterBar({super.key});

  /// "Nov 1 – Dec 1, 2026", "since Nov 1", "until Dec 1".
  static String _period(ReportsView view) {
    final day = DateFormat('MMM d, y');
    final from = view.submittedFrom;
    // The end is exclusive; the last day shown is the one before it.
    final to = view.submittedTo?.subtract(const Duration(seconds: 1));
    if (from != null && to != null) {
      return '${day.format(from)} – ${day.format(to)}';
    }
    return from != null
        ? 'since ${day.format(from)}'
        : 'until ${day.format(to!)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(reportsViewProvider);
    final controller = ref.read(reportsViewProvider.notifier);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderStrong),
          left: BorderSide(color: AppColors.borderStrong),
          right: BorderSide(color: AppColors.borderStrong),
          bottom: BorderSide(color: AppColors.borderStrong),
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 13),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 12,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(
                'assets/icons/filter_list.svg',
                width: 18,
                height: 12,
                colorFilter: const ColorFilter.mode(
                  AppColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(width: 12),
              const Text('Filters:', style: AppTextStyles.filterLabel),
            ],
          ),
          FilterSelect<DamageCategory>(
            placeholder: 'Damage Type',
            value: view.category,
            onChanged: controller.setCategory,
            options: [
              const FilterOption(value: null, label: 'All damage types'),
              for (final category in DamageCategory.values)
                FilterOption(value: category, label: category.label),
            ],
          ),
          FilterSelect<PriorityLevel>(
            placeholder: 'Priority',
            value: view.priority,
            onChanged: controller.setPriority,
            options: [
              const FilterOption(value: null, label: 'All priorities'),
              for (final level in PriorityLevel.values)
                FilterOption(value: level, label: level.label),
            ],
          ),
          FilterSelect<ReportStatus>(
            placeholder: 'Status',
            value: view.status,
            onChanged: controller.setStatus,
            options: [
              const FilterOption(value: null, label: 'All status'),
              for (final status in ReportStatus.values)
                FilterOption(value: status, label: status.label),
            ],
          ),
          // What a dashboard card's link may ask for that the dropdowns
          // cannot show (2026-12-01): several statuses, a filed-between
          // period. Each is a chip that takes itself away.
          if (view.statuses.length > 1)
            InputChip(
              label: Text(
                'Status: ${[for (final status in ReportStatus.values)
                  if (view.statuses.contains(status)) status.title].join(', ')}',
              ),
              onDeleted: () => controller.setStatus(null),
              deleteButtonTooltipMessage: 'Remove the status filter',
            ),
          if (view.submittedFrom != null || view.submittedTo != null)
            InputChip(
              label: Text('Filed: ${_period(view)}'),
              onDeleted: controller.clearSubmitted,
              deleteButtonTooltipMessage: 'Remove the date filter',
            ),
          TextButton(
            onPressed: view.hasFilters ? controller.clearFilters : null,
            child: const Text(
              'Clear all filters',
              style: AppTextStyles.linkText,
            ),
          ),
          // The archive (2026-11-08): finished reports taken out of the
          // list. Reports are archived, never deleted.
          FilterChip(
            label: const Text('Archived'),
            tooltip: view.archived
                ? 'Back to the working list'
                : 'Show archived reports',
            selected: view.archived,
            onSelected: (archived) =>
                controller.setArchived(archived: archived),
          ),
        ],
      ),
    );
  }
}
