import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/damage_categories.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/filter_select.dart';
import '../../../../core/widgets/themed_svg.dart';
import '../../../facilities/data/models/building.dart';
import '../../../facilities/presentation/facility_directory.dart';
import '../report_providers.dart';
import 'report_table_tools.dart';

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
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderStrong),
          left: BorderSide(color: AppColors.borderStrong),
          right: BorderSide(color: AppColors.borderStrong),
          bottom: BorderSide(color: AppColors.borderStrong),
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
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
                colorMapper: themedSvgColors,
                'assets/icons/filter_list.svg',
                width: 18,
                height: 12,
                colorFilter: ColorFilter.mode(
                  AppColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(width: 12),
              Text('Filters:', style: AppTextStyles.filterLabel),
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
          // Building (2026-12-01): from the buildings table, matched
          // through each report's room.
          FilterSelect<String>(
            placeholder: 'Building',
            value: view.buildingId,
            onChanged: controller.setBuilding,
            options: [
              const FilterOption(value: null, label: 'All buildings'),
              for (final building in switch (ref.watch(buildingsProvider)) {
                AsyncData(value: Success(:final value)) => value,
                _ => const <Building>[],
              })
                FilterOption(value: building.id, label: building.name),
            ],
          ),
          const _SearchField(),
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
            child: Text('Clear all filters', style: AppTextStyles.linkText),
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
          // Waiting too long in one status (2026-12-01).
          FilterChip(
            label: const Text('Stuck'),
            avatar: const Icon(Icons.hourglass_bottom_rounded, size: 16),
            tooltip: 'Only reports waiting longer than Settings allows',
            selected: view.stuckOnly,
            onSelected: (stuck) => controller.setStuckOnly(stuckOnly: stuck),
          ),
          // Kept per administrator, in the database (2026-12-02).
          const SavedFiltersMenu(),
          const ReportColumnsMenu(),
        ],
      ),
    );
  }
}

/// Search by report number, title, description, location or reporter
/// (2026-12-01). The list narrows as the person types.
class _SearchField extends ConsumerStatefulWidget {
  const _SearchField();

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  late final TextEditingController _text = TextEditingController(
    text: ref.read(reportsViewProvider).search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Cleared or set elsewhere (Clear all filters, a link): follow it.
    ref.listen(reportsViewProvider.select((view) => view.search), (_, search) {
      if (search != _text.text) _text.text = search;
    });
    return SizedBox(
      width: 280,
      child: TextField(
        controller: _text,
        onChanged: ref.read(reportsViewProvider.notifier).setSearch,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Search ID, description, location, reporter',
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _text,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear the search',
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () {
                      _text.clear();
                      ref.read(reportsViewProvider.notifier).setSearch('');
                    },
                  ),
          ),
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
