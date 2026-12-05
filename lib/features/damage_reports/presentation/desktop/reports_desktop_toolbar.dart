import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/result.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../facilities/data/models/building.dart';
import '../../../facilities/presentation/facility_directory.dart';
import '../report_providers.dart';
import '../widgets/report_table_tools.dart';
import 'reports_desktop_tokens.dart';

class ReportsDesktopToolbar extends ConsumerWidget {
  const ReportsDesktopToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(reportsViewProvider);
    final controller = ref.read(reportsViewProvider.notifier);
    final buildings = switch (ref.watch(buildingsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Building>[],
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        const minSearchWidth = 220 / ShellMetrics.consoleScale;
        final searchWidth = math.min(
          ReportsDeskMetrics.searchWidth,
          math.max(minSearchWidth, constraints.maxWidth * 0.34),
        );
        final chips = _activeFilters(view, controller, buildings);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ReportsDeskMetrics.toolbarGap,
              runSpacing: ReportsDeskMetrics.toolbarGap,
              children: [
                _ReportSearchField(width: searchWidth),
                const _FiltersPopover(),
                _ToggleButton(
                  label: 'Archived',
                  tooltip: view.archived
                      ? 'Back to the working list'
                      : 'Show archived reports',
                  icon: ShellIcons.inbox,
                  selected: view.archived,
                  onPressed: () =>
                      controller.setArchived(archived: !view.archived),
                ),
                _ToggleButton(
                  label: 'Stuck',
                  tooltip: 'Only reports waiting longer than Settings allows',
                  icon: ShellIcons.overdue,
                  selected: view.stuckOnly,
                  onPressed: () =>
                      controller.setStuckOnly(stuckOnly: !view.stuckOnly),
                ),
                const SavedFiltersMenu(desktop: true),
                const ReportColumnsMenu(desktop: true),
              ],
            ),
            if (chips.isNotEmpty || view.hasFilters) ...[
              const SizedBox(height: ReportsDeskMetrics.toolbarGap),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ReportsDeskMetrics.toolbarGap,
                runSpacing: ReportsDeskMetrics.toolbarGap,
                children: [
                  ...chips,
                  if (view.hasFilters)
                    TextButton(
                      onPressed: controller.clearFilters,
                      style: ButtonStyle(
                        minimumSize: const WidgetStatePropertyAll(
                          Size(0, ReportsDeskMetrics.filterHeight),
                        ),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 8),
                        ),
                        foregroundColor: WidgetStatePropertyAll(
                          DashColors.focusRing,
                        ),
                        textStyle: WidgetStatePropertyAll(DashText.button),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              ReportsDeskMetrics.controlRadius,
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Clear all filters'),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _activeFilters(
    ReportsView view,
    ReportsViewController controller,
    List<Building> buildings,
  ) {
    final chips = <Widget>[];
    if (view.category case final category?) {
      chips.add(
        _DismissibleFilterChip(
          label: 'Damage type: ${category.label}',
          onRemove: () => controller.setCategory(null),
        ),
      );
    }
    if (view.priority case final priority?) {
      chips.add(
        _DismissibleFilterChip(
          label: 'Priority: ${priority.title}',
          onRemove: () => controller.setPriority(null),
        ),
      );
    }
    if (view.statuses.isNotEmpty) {
      final selected = [
        for (final status in ReportStatus.values)
          if (view.statuses.contains(status)) status.title,
      ];
      chips.add(
        _DismissibleFilterChip(
          label: view.statuses.length == 1
              ? 'Status: ${selected.single}'
              : 'Status: ${selected.length} selected',
          tooltip: selected.join(', '),
          onRemove: () => controller.setStatus(null),
        ),
      );
    }
    if (view.buildingId case final buildingId?) {
      final name = buildings
          .where((building) => building.id == buildingId)
          .map((building) => building.name)
          .firstOrNull;
      chips.add(
        _DismissibleFilterChip(
          label: 'Building: ${name ?? buildingId}',
          onRemove: () => controller.setBuilding(null),
        ),
      );
    }
    if (view.submittedFrom != null || view.submittedTo != null) {
      chips.add(
        _DismissibleFilterChip(
          label: 'Filed: ${_period(view)}',
          onRemove: controller.clearSubmitted,
        ),
      );
    }
    return chips;
  }

  String _period(ReportsView view) {
    final day = DateFormat('MMM d, y');
    final from = view.submittedFrom;
    final to = view.submittedTo?.subtract(const Duration(seconds: 1));
    if (from != null && to != null) {
      return '${day.format(from)} – ${day.format(to)}';
    }
    return from != null
        ? 'since ${day.format(from)}'
        : 'until ${day.format(to!)}';
  }
}

class _ReportSearchField extends ConsumerStatefulWidget {
  const _ReportSearchField({required this.width});

  final double width;

  @override
  ConsumerState<_ReportSearchField> createState() => _ReportSearchFieldState();
}

class _ReportSearchFieldState extends ConsumerState<_ReportSearchField> {
  late final TextEditingController _text = TextEditingController(
    text: ref.read(reportsViewProvider).search,
  )..addListener(_onText);

  /// Whether the field is empty: the clear button shows once it is not.
  late bool _empty = _text.text.isEmpty;

  void _onText() {
    final empty = _text.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  @override
  void dispose() {
    _text
      ..removeListener(_onText)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(reportsViewProvider.select((view) => view.search), (_, search) {
      if (search != _text.text) _text.text = search;
    });

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ReportsDeskMetrics.controlRadius),
      borderSide: BorderSide(color: ReportsDeskColors.border),
    );
    return SizedBox(
      width: widget.width,
      height: ReportsDeskMetrics.inputHeight,
      child: TextField(
        controller: _text,
        onChanged: ref.read(reportsViewProvider.notifier).setSearch,
        textInputAction: TextInputAction.search,
        style: DashText.body,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: ReportsDeskColors.inputFill,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          hintText: 'Search reports, issues, locations or reporters',
          hintStyle: DashText.caption,
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
            child: ShellIcon(
              ShellIcons.search,
              size: 16,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: ReportsDeskMetrics.toolbarHeight,
            minHeight: ReportsDeskMetrics.inputHeight,
          ),
          // Nothing at the end until something is typed: then a clear
          // button. No "/" key cap; the hint has the whole width.
          suffixIcon: _empty
              ? null
              : IconButton(
                  tooltip: 'Clear the search',
                  onPressed: () {
                    _text.clear();
                    ref.read(reportsViewProvider.notifier).setSearch('');
                  },
                  icon: ShellIcon(
                    ShellIcons.clear,
                    size: 16,
                    color: DashColors.toneInk(DashTone.ended),
                  ),
                ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: ReportsDeskMetrics.toolbarHeight,
            minHeight: ReportsDeskMetrics.inputHeight,
          ),
          border: border,
          enabledBorder: border,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              ReportsDeskMetrics.controlRadius,
            ),
            borderSide: BorderSide(
              color: ReportsDeskColors.focus,
              width: ReportsDeskMetrics.focusWidth,
            ),
          ),
        ),
      ),
    );
  }
}

class _FiltersPopover extends ConsumerStatefulWidget {
  const _FiltersPopover();

  @override
  ConsumerState<_FiltersPopover> createState() => _FiltersPopoverState();
}

class _FiltersPopoverState extends ConsumerState<_FiltersPopover> {
  final MenuController _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(reportsViewProvider);
    final controller = ref.read(reportsViewProvider.notifier);
    final buildings = switch (ref.watch(buildingsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Building>[],
    };

    return MenuAnchor(
      controller: _menu,
      style: barPopoverStyle(),
      menuChildren: [
        _filterSubmenu(
          title: 'Damage type',
          selectedLabel: view.category?.label ?? 'Any',
          menuChildren: [
            _filterOption(
              'All damage types',
              view.category == null,
              () => controller.setCategory(null),
            ),
            for (final category in DamageCategory.values)
              _filterOption(
                category.label,
                view.category == category,
                () => controller.setCategory(category),
              ),
          ],
        ),
        _filterSubmenu(
          title: 'Priority',
          selectedLabel: view.priority?.title ?? 'Any',
          menuChildren: [
            _filterOption(
              'All priorities',
              view.priority == null,
              () => controller.setPriority(null),
            ),
            for (final priority in PriorityLevel.values)
              _filterOption(
                priority.title,
                view.priority == priority,
                () => controller.setPriority(priority),
              ),
          ],
        ),
        _filterSubmenu(
          title: 'Status',
          selectedLabel: _statusLabel(view),
          menuChildren: [
            _filterOption(
              'All statuses',
              view.statuses.isEmpty,
              () => controller.setStatus(null),
            ),
            for (final status in ReportStatus.values)
              _filterOption(
                status.title,
                view.statuses.length == 1 && view.statuses.contains(status),
                () => controller.setStatus(status),
              ),
          ],
        ),
        _filterSubmenu(
          title: 'Building',
          selectedLabel: _buildingLabel(view.buildingId, buildings),
          menuChildren: [
            _filterOption(
              'All buildings',
              view.buildingId == null,
              () => controller.setBuilding(null),
            ),
            for (final building in buildings)
              _filterOption(
                building.name,
                view.buildingId == building.id,
                () => controller.setBuilding(building.id),
              ),
          ],
        ),
      ],
      builder: (context, controller, _) => _ToolbarButton(
        label: 'Filters',
        icon: null,
        chevron: true,
        expanded: controller.isOpen,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }

  String _statusLabel(ReportsView view) {
    if (view.statuses.isEmpty) return 'Any';
    if (view.statuses.length > 1) return '${view.statuses.length} selected';
    return view.statuses.single.title;
  }

  String _buildingLabel(String? id, List<Building> buildings) {
    if (id == null) return 'Any';
    return buildings
            .where((building) => building.id == id)
            .map((building) => building.name)
            .firstOrNull ??
        id;
  }

  Widget _filterSubmenu({
    required String title,
    required String selectedLabel,
    required List<Widget> menuChildren,
  }) => SubmenuButton(
    style: reportsDeskMenuItemStyle(),
    menuStyle: barPopoverStyle(),
    menuChildren: menuChildren,
    child: SizedBox(
      width: 268,
      child: Row(
        children: [
          Expanded(child: Text(title, style: DashText.body)),
          Text(selectedLabel, style: DashText.caption),
        ],
      ),
    ),
  );

  Widget _filterOption(String label, bool selected, VoidCallback onSelected) =>
      MenuItemButton(
        style: reportsDeskMenuItemStyle(),
        leadingIcon: selected
            ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
            : const SizedBox(width: 16),
        onPressed: () {
          onSelected();
          _menu.close();
        },
        child: SizedBox(
          width: 244,
          child: Text(
            label,
            style: DashText.body,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton({
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final String icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: _ToolbarButton(
      label: label,
      icon: icon,
      selected: selected,
      onPressed: onPressed,
      toggled: selected,
    ),
  );
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.selected = false,
    this.expanded = false,
    this.chevron = false,
    this.toggled,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final bool selected;
  final bool expanded;
  final bool chevron;
  final bool? toggled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: toggled,
    expanded: chevron ? expanded : null,
    enabled: onPressed != null,
    label: label,
    child: SizedBox(
      height: ReportsDeskMetrics.toolbarHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: reportsDeskToolbarButtonStyle(selected: selected),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final asset?)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ShellIcon(
                  asset,
                  size: 16,
                  color: selected
                      ? DashColors.focusRing
                      : DashColors.toneInk(DashTone.ended),
                ),
              ),
            Text(label, style: DashText.button),
            if (chevron) ...[
              const SizedBox(width: 8),
              ShellIcon(
                ShellIcons.chevronDown,
                size: 14,
                color: DashColors.toneInk(DashTone.ended),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _DismissibleFilterChip extends StatelessWidget {
  const _DismissibleFilterChip({
    required this.label,
    required this.onRemove,
    this.tooltip,
  });

  final String label;
  final String? tooltip;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final chip = Material(
      color: ReportsDeskColors.chipFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ReportsDeskMetrics.controlRadius),
        side: BorderSide(color: ReportsDeskColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: ReportsDeskMetrics.filterHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
              child: Text(
                label,
                style: DashText.caption.copyWith(
                  color: DashColors.toneInk(DashTone.ended),
                ),
              ),
            ),
            Tooltip(
              message: 'Remove $label filter',
              child: Semantics(
                button: true,
                label: 'Remove $label filter',
                child: InkWell(
                  onTap: onRemove,
                  mouseCursor: SystemMouseCursors.click,
                  hoverColor: ReportsDeskColors.hoverFill,
                  child: SizedBox(
                    width: ReportsDeskMetrics.filterHeight,
                    height: ReportsDeskMetrics.filterHeight,
                    child: Center(
                      child: ShellIcon(
                        ShellIcons.clear,
                        size: 14,
                        color: DashColors.toneInk(DashTone.ended),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final message = tooltip;
    return message == null ? chip : Tooltip(message: message, child: chip);
  }
}
