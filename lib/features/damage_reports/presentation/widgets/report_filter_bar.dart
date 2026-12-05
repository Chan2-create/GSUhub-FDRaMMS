import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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
    final selectedStatuses = [
      for (final status in ReportStatus.values)
        if (view.statuses.contains(status)) status.title,
    ].join(', ');
    final filterLabelStyle = AppTextStyles.inputText.copyWith(
      color: AppColors.textPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.cardOutline),
          left: BorderSide(color: AppColors.cardOutline),
          right: BorderSide(color: AppColors.cardOutline),
          bottom: BorderSide(color: AppColors.cardOutline),
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      colorMapper: themedSvgColors,
                      'assets/icons/filter_list.svg',
                      width: 18,
                      height: 12,
                      colorFilter: ColorFilter.mode(
                        AppColors.primary,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Filters',
                      style: AppTextStyles.filterLabel.copyWith(
                        color: AppColors.primary,
                        fontSize: 14,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
              FilterSelect<DamageCategory>(
                placeholder: 'Damage Type',
                value: view.category,
                onChanged: controller.setCategory,
                style: FilterSelectStyle.dense,
                labelStyle: filterLabelStyle,
                options: [
                  const FilterOption(value: null, label: 'All damage types'),
                  for (final category in DamageCategory.values)
                    FilterOption(value: category, label: category.label),
                ],
              ),
              FilterSelect<PriorityLevel>(
                placeholder: 'Priority',
                menuMaxHeight: 320,
                value: view.priority,
                onChanged: controller.setPriority,
                style: FilterSelectStyle.dense,
                labelStyle: filterLabelStyle,
                options: [
                  const FilterOption(value: null, label: 'All priorities'),
                  for (final level in PriorityLevel.values)
                    FilterOption(value: level, label: level.label),
                ],
              ),
              FilterSelect<ReportStatus>(
                placeholder: 'Status',
                menuMaxHeight: 320,
                value: view.status,
                onChanged: controller.setStatus,
                style: FilterSelectStyle.dense,
                labelStyle: filterLabelStyle,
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
                menuMaxHeight: 320,
                value: view.buildingId,
                onChanged: controller.setBuilding,
                style: FilterSelectStyle.dense,
                labelStyle: filterLabelStyle,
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
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: AppColors.borderSubtle),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              // What a dashboard card's link may ask for that the dropdowns
              // cannot show (2026-12-01): several statuses, a filed-between
              // period. Each is a chip that takes itself away.
              if (view.statuses.length > 1)
                Tooltip(
                  message: 'Selected statuses: $selectedStatuses',
                  child: InputChip(
                    label: Text('Status · ${view.statuses.length} selected'),
                    onDeleted: () => controller.setStatus(null),
                    deleteButtonTooltipMessage: 'Remove the status filter',
                    backgroundColor: AppColors.primary.withValues(alpha: 0.07),
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.18),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              if (view.submittedFrom != null || view.submittedTo != null)
                InputChip(
                  label: Text('Filed: ${_period(view)}'),
                  onDeleted: controller.clearSubmitted,
                  deleteButtonTooltipMessage: 'Remove the date filter',
                  backgroundColor: AppColors.primary.withValues(alpha: 0.07),
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.18),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              TextButton.icon(
                onPressed: view.hasFilters ? controller.clearFilters : null,
                icon: Icon(
                  Icons.restart_alt_rounded,
                  size: 17,
                  color: view.hasFilters
                      ? AppColors.primary
                      : AppColors.textFaint,
                ),
                label: Text(
                  'Clear all filters',
                  style: AppTextStyles.linkText.copyWith(
                    color: view.hasFilters
                        ? AppColors.primary
                        : AppColors.textFaint,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              // The archive (2026-11-08): finished reports taken out of the
              // list. Reports are archived, never deleted.
              FilterChip(
                label: const Text('Archived'),
                avatar: Icon(
                  Icons.archive_outlined,
                  size: 16,
                  color: view.archived
                      ? AppColors.primary
                      : AppColors.textMuted,
                ),
                tooltip: view.archived
                    ? 'Back to the working list'
                    : 'Show archived reports',
                selected: view.archived,
                selectedColor: AppColors.primary.withValues(alpha: 0.08),
                checkmarkColor: AppColors.primary,
                side: BorderSide(
                  color: view.archived
                      ? AppColors.primary.withValues(alpha: 0.3)
                      : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                labelStyle: AppTextStyles.controlText,
                onSelected: (archived) =>
                    controller.setArchived(archived: archived),
              ),
              // Waiting too long in one status (2026-12-01).
              FilterChip(
                label: const Text('Stuck'),
                avatar: Icon(
                  Icons.hourglass_bottom_rounded,
                  size: 16,
                  color: view.stuckOnly
                      ? AppColors.primary
                      : AppColors.textMuted,
                ),
                tooltip: 'Only reports waiting longer than Settings allows',
                selected: view.stuckOnly,
                selectedColor: AppColors.primary.withValues(alpha: 0.08),
                checkmarkColor: AppColors.primary,
                side: BorderSide(
                  color: view.stuckOnly
                      ? AppColors.primary.withValues(alpha: 0.3)
                      : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                labelStyle: AppTextStyles.controlText,
                onSelected: (stuck) =>
                    controller.setStuckOnly(stuckOnly: stuck),
              ),
              // Kept per administrator, in the database (2026-12-02).
              const SavedFiltersMenu(),
              const ReportColumnsMenu(),
            ],
          ),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth.clamp(0, 300).toDouble()
            : 300.0;
        final border = OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        );
        return SizedBox(
          width: width,
          child: TextField(
            controller: _text,
            onChanged: ref.read(reportsViewProvider.notifier).setSearch,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppColors.surfaceMuted,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              hintText: 'Search ID, description, location, reporter',
              hintStyle: AppTextStyles.tableCellCaption.copyWith(fontSize: 13),
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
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
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        );
      },
    );
  }
}
