import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/enums/date_range_filter.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../../user_management/presentation/personnel_providers.dart';
import '../work_order_providers.dart';
import 'work_order_desk_parts.dart';

/// Work Order Management's controls (redesigned 2026-12-05): the search
/// and the Board/Table switch in the card's header, the status pills,
/// priority, period and Archived under it. Each filter applies as it
/// changes, and the search a moment after typing stops (2026-11-26); the
/// filters themselves are [workOrderFiltersProvider], as before.

/// "ID, staff or location", applied a moment after typing stops; Enter or
/// the clear button apply it at once.
class WorkOrderSearchField extends ConsumerStatefulWidget {
  const WorkOrderSearchField({this.width = ReportsDeskMetrics.searchWidth})
    : super(key: const ValueKey('work-order-search'));

  final double width;

  @override
  ConsumerState<WorkOrderSearchField> createState() =>
      _WorkOrderSearchFieldState();
}

class _WorkOrderSearchFieldState extends ConsumerState<WorkOrderSearchField> {
  late final _controller = TextEditingController(
    text: ref.read(workOrderFiltersProvider).search,
  );
  Timer? _debounce;

  /// How long the search waits after the last key before it narrows the
  /// list: not on every keystroke.
  static const Duration searchDelay = Duration(milliseconds: 300);

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(searchDelay, () {
      if (mounted) {
        ref.read(workOrderFiltersProvider.notifier).setSearch(value);
      }
    });
  }

  void _submitted(String value) {
    _debounce?.cancel();
    ref.read(workOrderFiltersProvider.notifier).setSearch(value);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // "Clear filters" empties the search from outside the box.
    ref.listen(workOrderFiltersProvider.select((filters) => filters.search), (
      _,
      search,
    ) {
      if (search.isEmpty && _controller.text.isNotEmpty) {
        _debounce?.cancel();
        _controller.clear();
      }
    });
    return _field();
  }

  Widget _field() => InventorySearchField(
    controller: _controller,
    hint: 'Search number, title, place or staff',
    width: widget.width,
    onChanged: _changed,
    onSubmitted: _submitted,
  );
}

/// Board or Table: the Dashboard's segmented control.
class WorkOrderViewToggle extends ConsumerWidget {
  const WorkOrderViewToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(workOrderViewModeProvider);
    final set = ref.read(workOrderViewModeProvider.notifier).set;
    return Semantics(
      container: true,
      label: 'View',
      child: Container(
        height: ReportsDeskMetrics.toolbarHeight,
        padding: const EdgeInsets.all(DashMetrics.segmentInset),
        decoration: BoxDecoration(
          color: DashColors.track,
          borderRadius: BorderRadius.circular(DashMetrics.trackRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Segment(
              label: 'Board',
              icon: Icons.view_kanban_outlined,
              selected: mode == WorkOrderViewMode.kanban,
              onPressed: () => set(WorkOrderViewMode.kanban),
            ),
            _Segment(
              label: 'Table',
              icon: Icons.table_rows_outlined,
              selected: mode == WorkOrderViewMode.table,
              onPressed: () => set(WorkOrderViewMode.table),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatefulWidget {
  const _Segment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_Segment> createState() => _SegmentState();
}

class _SegmentState extends State<_Segment> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final style = selected ? DashText.segmentSelected : DashText.segment;
    final radius = BorderRadius.circular(DashMetrics.segmentRadius);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: radius,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          child: AnimatedContainer(
            duration: motionDuration(context, DashMetrics.stateDuration),
            curve: DashMetrics.stateCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.segmentPadding,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? DashColors.segmentSelected
                  : _hovered
                  ? DashColors.segmentSelected.withValues(alpha: 0.5)
                  : Colors.transparent,
              borderRadius: radius,
              border: _focused && keyboardFocus
                  ? Border.all(
                      color: DashColors.focusRing,
                      width: DashMetrics.focusRing,
                    )
                  : null,
              boxShadow: selected ? DashShadows.raised : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: DashMetrics.controlIcon,
                  color: style.color ?? AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(widget.label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The status pills, each counting what the other filters leave, then
/// priority, period and Archived.
class WorkOrderFilterStrip extends ConsumerWidget {
  const WorkOrderFilterStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(workOrderFiltersProvider);
    final controller = ref.read(workOrderFiltersProvider.notifier);
    final archived = ref.watch(showArchivedWorkOrdersProvider);
    final names = ref.watch(personnelNamesProvider);
    final all = ref
        .watch(workOrdersStreamProvider)
        .value
        ?.fold((list) => list, (_) => null);

    // The pills count what the search, priority and period leave, whatever
    // the status: picking one shows how many of each there are.
    final unstatused = filters.copyWith(clearStatus: true);
    final pool = all
        ?.where(
          (workOrder) =>
              workOrder.isArchived == archived &&
              unstatused.matches(workOrder, assignees: names),
        )
        .toList(growable: false);
    int? countOf(WorkOrderStatus? status) => pool
        ?.where((workOrder) => status == null || workOrder.status == status)
        .length;

    return Wrap(
      key: const ValueKey('work-order-filter-strip'),
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DashMetrics.controlGroupGap,
      runSpacing: DashMetrics.controlGap * 1.5,
      children: [
        Wrap(
          spacing: DashMetrics.controlGap,
          runSpacing: DashMetrics.controlGap,
          children: [
            InventoryFilterPill(
              label: 'All',
              count: countOf(null),
              selected: filters.status == null,
              onPressed: () => controller.setStatus(null),
            ),
            for (final status in WorkOrderStatus.values)
              InventoryFilterPill(
                label: workOrderStatusName(status),
                count: countOf(status),
                tone: workOrderTone(status),
                selected: filters.status == status,
                onPressed: () => controller.setStatus(
                  filters.status == status ? null : status,
                ),
              ),
          ],
        ),
        Wrap(
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _ChoiceMenu<PriorityLevel?>(
              tooltip: 'Priority',
              prefix: 'Priority',
              icon: const Icon(Icons.filter_alt_outlined, size: 16),
              value: filters.priority,
              selected: filters.priority != null,
              onChanged: controller.setPriority,
              options: [
                (null, 'All priorities', AppColors.primary),
                for (final level in PriorityLevel.values)
                  (level, level.title, DashColors.priority(level)),
              ],
              shortLabel: (level) => level?.title ?? 'All',
            ),
            _ChoiceMenu<DateRangeFilter>(
              tooltip:
                  'Completed work is shown from this period; open work '
                  'always shows, however old.',
              prefix: 'Period',
              icon: ShellIcon(
                ShellIcons.calendar,
                size: 16,
                color: AppColors.textPrimary,
              ),
              value: filters.dateRange,
              selected: filters.dateRange != DateRangeFilter.last30,
              onChanged: (range) {
                if (range != null) controller.setDateRange(range);
              },
              options: [
                for (final range in DateRangeFilter.values)
                  (range, sentenceCase(range.label), null),
              ],
              shortLabel: (range) => sentenceCase(range?.label ?? ''),
            ),
            _ArchivedToggle(
              archived: archived,
              onChanged: (value) => ref
                  .read(showArchivedWorkOrdersProvider.notifier)
                  .set(archived: value),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Priority: All": the toolbar's button and its menu, the chosen option
/// ticked; an option may carry a dot in its colour.
class _ChoiceMenu<T> extends StatelessWidget {
  const _ChoiceMenu({
    required this.tooltip,
    required this.prefix,
    required this.icon,
    required this.value,
    required this.selected,
    required this.onChanged,
    required this.options,
    required this.shortLabel,
  });

  final String tooltip;
  final String prefix;
  final Widget icon;
  final T? value;
  final bool selected;
  final ValueChanged<T?> onChanged;
  final List<(T?, String, Color?)> options;
  final String Function(T? value) shortLabel;

  @override
  Widget build(BuildContext context) {
    Widget option((T?, String, Color?) entry) {
      final (optionValue, label, dot) = entry;
      return MenuItemButton(
        style: reportsDeskMenuItemStyle(),
        leadingIcon: dot == null
            ? null
            : Container(
                width: DashMetrics.statusDot,
                height: DashMetrics.statusDot,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
        trailingIcon: value == optionValue
            ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
            : const SizedBox(width: 16),
        onPressed: () => onChanged(optionValue),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 140),
          child: Text(label),
        ),
      );
    }

    return MenuAnchor(
      style: barPopoverStyle(),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final entry in options) option(entry)],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(selected: selected),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTheme.merge(
                data: IconThemeData(color: AppColors.textPrimary),
                child: icon,
              ),
              const SizedBox(width: 8),
              Text('$prefix: ${shortLabel(value)}'),
              const SizedBox(width: 6),
              ShellIcon(
                ShellIcons.chevronDown,
                size: 14,
                color: DashColors.toneInk(DashTone.ended),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Completed work taken off the board (2026-11-08). Work orders are
/// archived, never deleted.
class _ArchivedToggle extends StatelessWidget {
  const _ArchivedToggle({required this.archived, required this.onChanged});

  final bool archived;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: archived ? 'Back to the board' : 'Show archived work orders',
    child: Semantics(
      toggled: archived,
      child: OutlinedButton(
        onPressed: () => onChanged(!archived),
        style: reportsDeskToolbarButtonStyle(selected: archived),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShellIcon(
              ShellIcons.inbox,
              size: 16,
              color: archived
                  ? DashColors.focusRing
                  : DashColors.toneInk(DashTone.ended),
            ),
            const SizedBox(width: 8),
            Text('Archived', style: DashText.button),
          ],
        ),
      ),
    ),
  );
}
