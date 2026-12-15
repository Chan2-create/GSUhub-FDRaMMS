import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/initials.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/sideways_scroll.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';

/// The pieces the console's Inventory page is drawn with (2026-12-05,
/// the command-center redesign): the same tokens, controls and table
/// shape as the Dashboard and Damage Reports, so the three read as one
/// console. Presentation only: every action still goes through the
/// inventory and tools controllers and dialogs it always did.

const double _px = 1 / ShellMetrics.consoleScale;

/// "PENDING CONFIRMATION" → "Pending confirmation"; "Check-Out" →
/// "Check-out". The data's own label stays as it is.
String sentenceCase(String label) => label.isEmpty
    ? label
    : label[0].toUpperCase() + label.substring(1).toLowerCase();

/// The page's main action: navy, filled, the toolbar's height.
ButtonStyle inventoryPrimaryButtonStyle({bool compact = false}) => ButtonStyle(
  minimumSize: WidgetStatePropertyAll(
    Size(0, compact ? 32 * _px : ReportsDeskMetrics.toolbarHeight),
  ),
  padding: WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
  ),
  visualDensity: VisualDensity.standard,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.disabled)
        ? DashColors.track
        : states.contains(WidgetState.hovered)
        ? Color.alphaBlend(
            Colors.white.withValues(alpha: 0.08),
            AppColors.primaryFill,
          )
        : AppColors.primaryFill,
  ),
  // Disabled reads as "not yet", in grey (2026-12-05): a pale navy looked
  // like a button still loading.
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.disabled)
        ? AppColors.textMuted
        : BrandColors.white,
  ),
  side: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? BorderSide(
            color: DashColors.focusRing,
            width: ReportsDeskMetrics.focusWidth,
          )
        : BorderSide.none,
  ),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        compact ? DashMetrics.controlRadius : ReportsDeskMetrics.controlRadius,
      ),
    ),
  ),
  textStyle: WidgetStatePropertyAll(DashText.button),
  elevation: const WidgetStatePropertyAll(0),
);

/// A quiet text action in the primary colour: "Check in", "Cancel".
ButtonStyle inventoryQuietButtonStyle({Color? color}) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 32 * _px)),
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
  visualDensity: VisualDensity.standard,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  foregroundColor: WidgetStatePropertyAll(color ?? DashColors.focusRing),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.hovered)
        ? DashColors.filterSelected
        : Colors.transparent,
  ),
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.all(
        Radius.circular(DashMetrics.controlRadius),
      ),
    ),
  ),
  textStyle: WidgetStatePropertyAll(DashText.button),
);

// --- tabs ------------------------------------------------------------------

/// The page's tabs: a row of names over a hairline, the open one in the
/// primary over a 2px rule, each with its icon; a tab may carry a count
/// of what waits on it, in the amber of "waiting". Read out as "Requests
/// (1)".
class InventoryDeskTabs<T> extends StatelessWidget {
  const InventoryDeskTabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.labelOf,
    this.iconOf,
    this.countOf,
    this.markedOf,
    this.dense = false,
    this.markLabel = 'unsaved changes',
    this.markTooltip = 'Unsaved changes',
    super.key,
  });

  final List<T> tabs;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T tab) labelOf;

  /// Each tab's glyph; none when null (Settings' eight tabs, 2026-12-05,
  /// which must all fit in a row).
  final String Function(T tab)? iconOf;
  final int? Function(T tab)? countOf;

  /// Narrower tabs, for a row with many.
  final bool dense;

  /// Whether the tab carries an amber dot: something on it is not saved
  /// (Settings, 2026-12-05).
  final bool Function(T tab)? markedOf;

  /// What a screen reader says of a marked tab, after its name.
  final String markLabel;

  /// The dot's tooltip.
  final String markTooltip;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: DashColors.rule)),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, tab) in tabs.indexed) ...[
            if (i > 0) const SizedBox(width: 4 * _px),
            _DeskTab(
              label: labelOf(tab),
              icon: iconOf?.call(tab),
              dense: dense,
              count: countOf?.call(tab),
              marked: markedOf?.call(tab) ?? false,
              markLabel: markLabel,
              markTooltip: markTooltip,
              selected: tab == selected,
              onTap: () => onSelected(tab),
            ),
          ],
        ],
      ),
    ),
  );
}

class _DeskTab extends StatefulWidget {
  const _DeskTab({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
    this.dense = false,
    this.marked = false,
    this.markLabel = '',
    this.markTooltip = '',
  });

  final String label;
  final String? icon;
  final int? count;
  final bool dense;
  final bool marked;
  final String markLabel;
  final String markTooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DeskTab> createState() => _DeskTabState();
}

class _DeskTabState extends State<_DeskTab> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final count = widget.count;
    final active = selected || _hovered;
    final ink = selected
        ? AppColors.primary
        : active
        ? AppColors.textPrimary
        : AppColors.textSecondary;
    final duration = motionDuration(context, DashMetrics.stateDuration);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        if (count == null) widget.label else '${widget.label} ($count)',
        if (widget.marked) widget.markLabel,
      ].join(', '),
      onTap: selected ? null : widget.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: selected ? null : widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(DashMetrics.controlRadius),
          ),
          child: AnimatedContainer(
            duration: duration,
            curve: DashMetrics.stateCurve,
            height: 44 * _px,
            padding: EdgeInsets.symmetric(
              horizontal: (widget.dense ? 10 : 14) * _px,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? AppColors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            foregroundDecoration: _focused && keyboardFocus
                ? BoxDecoration(
                    border: Border.all(
                      color: DashColors.focusRing,
                      width: DashMetrics.focusRing,
                    ),
                    borderRadius: BorderRadius.circular(
                      DashMetrics.controlRadius,
                    ),
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon case final icon?) ...[
                  ShellIcon(icon, size: 16 * _px, color: ink),
                  const SizedBox(width: 8 * _px),
                ],
                AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: DashMetrics.stateCurve,
                  style: DashText.button.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  child: Text(widget.label),
                ),
                if (count != null) ...[
                  const SizedBox(width: 8 * _px),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20 * _px),
                    height: 20 * _px,
                    padding: const EdgeInsets.symmetric(horizontal: 6 * _px),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: DashColors.toneFill(DashTone.waiting),
                      borderRadius: BorderRadius.circular(10 * _px),
                    ),
                    child: Text(
                      '$count',
                      style: DashText.meta.copyWith(
                        color: DashColors.toneInk(DashTone.waiting),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (widget.marked) ...[
                  const SizedBox(width: 8 * _px),
                  Tooltip(
                    message: widget.markTooltip,
                    child: Container(
                      width: 8 * _px,
                      height: 8 * _px,
                      decoration: BoxDecoration(
                        color: DashColors.toneDot(DashTone.waiting),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- filters ---------------------------------------------------------------

/// A list's filter: a 32px pill, its count after the name, the chosen one
/// in navy's lightest step. The Dashboard's "Needs attention" draws the
/// same.
class InventoryFilterPill extends StatefulWidget {
  const InventoryFilterPill({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.count,
    this.tone,
    this.solid = false,
    super.key,
  });

  final String label;
  final int? count;
  final bool selected;

  /// The chosen one in solid navy. For a dialog, whose tinted ground the
  /// light step all but disappears into.
  final bool solid;
  final VoidCallback onPressed;

  /// A dot before the name, in this tone, while the count is above zero.
  final DashTone? tone;

  @override
  State<InventoryFilterPill> createState() => _InventoryFilterPillState();
}

class _InventoryFilterPillState extends State<InventoryFilterPill> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final count = widget.count;
    final tone = widget.tone;
    final solid = selected && widget.solid;
    final ink = solid
        ? AppColors.textOnDark
        : selected
        ? AppColors.primary
        : AppColors.textSecondary;
    final radius = BorderRadius.circular(DashMetrics.filterHeight / 2);
    final ring = _focused && keyboardFocus;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: count == null ? widget.label : '${widget.label}, $count',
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
          splashFactory: NoSplash.splashFactory,
          child: AnimatedContainer(
            duration: motionDuration(context, DashMetrics.stateDuration),
            curve: DashMetrics.stateCurve,
            height: DashMetrics.filterHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.filterPadding,
            ),
            decoration: BoxDecoration(
              color: solid
                  ? AppColors.primaryFill
                  : selected
                  ? DashColors.filterSelected
                  : _hovered
                  ? DashColors.hoverFill
                  : DashColors.surface,
              borderRadius: radius,
              border: Border.all(
                color: ring
                    ? DashColors.focusRing
                    : selected
                    ? Colors.transparent
                    : DashColors.outline,
                width: ring ? DashMetrics.focusRing : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tone != null && (count ?? 0) > 0) ...[
                  Container(
                    width: DashMetrics.statusDot - 2,
                    height: DashMetrics.statusDot - 2,
                    decoration: BoxDecoration(
                      color: DashColors.toneDot(tone),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  widget.label,
                  style: DashText.segment.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: DashMetrics.headerGap + 2),
                  Text(
                    '$count',
                    style: DashText.meta.copyWith(
                      color: selected ? ink : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The toolbar's search: the Damage Reports field, filled, a clear button
/// once something is typed.
class InventorySearchField extends StatefulWidget {
  const InventorySearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
    this.width = ReportsDeskMetrics.searchWidth,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// Enter, and the clear button: for a search that waits a moment after
  /// typing, these apply it at once.
  final ValueChanged<String>? onSubmitted;
  final double width;

  @override
  State<InventorySearchField> createState() => _InventorySearchFieldState();
}

class _InventorySearchFieldState extends State<InventorySearchField> {
  late bool _empty = widget.controller.text.isEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final empty = widget.controller.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ReportsDeskMetrics.controlRadius),
      borderSide: BorderSide(color: ReportsDeskColors.border),
    );
    final muted = DashColors.toneInk(DashTone.ended);
    return SizedBox(
      width: widget.width,
      height: ReportsDeskMetrics.inputHeight,
      child: TextField(
        controller: widget.controller,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: TextInputAction.search,
        style: DashText.body,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: ReportsDeskColors.inputFill,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          hintText: widget.hint,
          hintStyle: DashText.caption,
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
            child: ShellIcon(ShellIcons.search, size: 16, color: muted),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: ReportsDeskMetrics.toolbarHeight,
            minHeight: ReportsDeskMetrics.inputHeight,
          ),
          suffixIcon: _empty
              ? null
              : IconButton(
                  tooltip: 'Clear the search',
                  onPressed: () {
                    widget.controller.clear();
                    widget.onChanged('');
                    widget.onSubmitted?.call('');
                  },
                  icon: ShellIcon(ShellIcons.clear, size: 16, color: muted),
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

// --- the table -------------------------------------------------------------

/// One column: its name in the header, its share of the width (or a
/// fixed [width], for a row's buttons), and how its cells sit.
class InventoryColumn {
  const InventoryColumn(
    this.label, {
    this.flex = 10,
    this.width,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final String label;
  final int flex;
  final double? width;
  final AlignmentGeometry alignment;

  /// [child] in this column's room: its fixed width, or its share.
  Widget sized(Widget child) {
    final width = this.width;
    return width == null
        ? Expanded(flex: flex, child: child)
        : SizedBox(width: width, child: child);
  }
}

/// The console's table, as Damage Reports draws it: a header on the
/// track's fill, 64px rows over hairlines, the row under the pointer
/// lit. Narrower than [minWidth], it scrolls sideways inside its card;
/// the page itself never does. The [footer] stays put as it scrolls.
class InventoryTable extends StatelessWidget {
  const InventoryTable({
    required this.columns,
    required this.minWidth,
    required this.children,
    this.footer,
    super.key,
  });

  final List<InventoryColumn> columns;
  final double minWidth;

  /// [InventoryTableRow]s, or one [InventoryTableState].
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.max(constraints.maxWidth, minWidth);
      final table = SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: ReportsDeskMetrics.tableHeaderHeight,
              decoration: BoxDecoration(
                color: ReportsDeskColors.headerFill,
                border: Border(
                  top: BorderSide(color: ReportsDeskColors.divider),
                  bottom: BorderSide(color: ReportsDeskColors.divider),
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: ReportsDeskMetrics.tableCellPadding,
              ),
              child: Row(
                children: [
                  for (final column in columns)
                    column.sized(
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ReportsDeskMetrics.tableCellPadding,
                        ),
                        child: Align(
                          alignment: column.alignment,
                          child: ExcludeSemantics(
                            excluding: column.label.isEmpty,
                            child: Text(
                              column.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DashText.caption.copyWith(
                                color: DashColors.toneInk(DashTone.ended),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ...children,
          ],
        ),
      );
      final body = width > constraints.maxWidth
          ? SidewaysScroll(child: table)
          : table;
      final footer = this.footer;
      return footer == null
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [body, footer],
            );
    },
  );
}

/// One row: [cells] laid out by [columns], lit under the pointer; a
/// press anywhere but a button opens [onTap].
class InventoryTableRow extends StatefulWidget {
  const InventoryTableRow({
    required this.columns,
    required this.cells,
    this.onTap,
    this.highlight,
    super.key,
  });

  final List<InventoryColumn> columns;
  final List<Widget> cells;
  final VoidCallback? onTap;

  /// A thin bar at the row's start in this colour: a material that needs
  /// ordering.
  final Color? highlight;

  @override
  State<InventoryTableRow> createState() => _InventoryTableRowState();
}

class _InventoryTableRowState extends State<InventoryTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlight = widget.highlight;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        mouseCursor: widget.onTap == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        hoverColor: Colors.transparent,
        focusColor: DashColors.hoverFill,
        highlightColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        child: AnimatedContainer(
          duration: motionDuration(context, DashMetrics.stateDuration),
          curve: DashMetrics.stateCurve,
          constraints: const BoxConstraints(
            minHeight: ReportsDeskMetrics.tableRowHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ReportsDeskMetrics.tableCellPadding,
            vertical: 8 * _px,
          ),
          decoration: BoxDecoration(
            color: _hovered ? ReportsDeskColors.hoverFill : DashColors.surface,
            border: Border(
              bottom: BorderSide(color: ReportsDeskColors.divider),
            ),
          ),
          foregroundDecoration: highlight == null
              ? null
              : BoxDecoration(
                  border: Border(left: BorderSide(color: highlight, width: 2)),
                ),
          child: Row(
            children: [
              for (var i = 0; i < widget.cells.length; i++)
                widget.columns[i].sized(
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ReportsDeskMetrics.tableCellPadding,
                    ),
                    child: Align(
                      alignment: widget.columns[i].alignment,
                      child: widget.cells[i],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the table says in place of rows: empty, or could not load.
class InventoryTableState extends StatelessWidget {
  const InventoryTableState({
    required this.message,
    this.icon = ShellIcons.noResults,
    this.danger = false,
    this.action,
    super.key,
  });

  final String message;
  final String icon;
  final bool danger;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: ReportsDeskMetrics.tableStateHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48 * _px,
                height: 48 * _px,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: danger
                      ? DashColors.toneFill(DashTone.danger)
                      : ReportsDeskColors.inputFill,
                  shape: BoxShape.circle,
                ),
                child: ShellIcon(
                  icon,
                  size: 22 * _px,
                  color: DashColors.toneInk(
                    danger ? DashTone.danger : DashTone.ended,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: DashText.body.copyWith(color: AppColors.textSecondary),
                ),
              ),
              if (action != null) ...[const SizedBox(height: 12), action],
            ],
          ),
        ),
      ),
    );
  }
}

/// Five rows' shape while the table loads.
class InventorySkeletonRows extends StatelessWidget {
  const InventorySkeletonRows({this.count = 4, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          Container(
            height: ReportsDeskMetrics.tableRowHeight,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ReportsDeskColors.divider),
              ),
            ),
            child: const Row(
              children: [
                SkeletonBox(width: 40, height: 40, radius: 8),
                SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonLine(widthFactor: 0.6, height: 14),
                      SizedBox(height: 8),
                      SkeletonLine(widthFactor: 0.4, height: 12),
                    ],
                  ),
                ),
                SizedBox(width: 24),
                Expanded(child: SkeletonLine(widthFactor: 0.7, height: 14)),
                SizedBox(width: 24),
                SkeletonBox(width: 80, height: 24, radius: 12),
              ],
            ),
          ),
      ],
    ),
  );
}

/// "1–10 of 24", and the page's arrows, under a table.
class InventoryPager extends StatelessWidget {
  const InventoryPager({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.noun,
    required this.onPage,
    this.plural,
    super.key,
  });

  final int page;
  final int pageSize;
  final int total;

  /// "material": pluralised by the count.
  final String noun;

  /// The plural when it is not [noun] with an "s": "entries".
  final String? plural;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final first = total == 0 ? 0 : page * pageSize + 1;
    final last = math.min((page + 1) * pageSize, total);
    final pages = math.max(1, (total / pageSize).ceil());
    final muted = DashColors.toneInk(DashTone.ended);
    Widget arrow(
      String tooltip,
      String icon,
      VoidCallback? onPressed,
    ) => Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 32 * _px,
        height: 32 * _px,
        child: OutlinedButton(
          onPressed: onPressed,
          style: reportsDeskToolbarButtonStyle().copyWith(
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: const WidgetStatePropertyAll(Size(32 * _px, 32 * _px)),
          ),
          child: ShellIcon(
            icon,
            size: 14,
            color: onPressed == null ? muted.withValues(alpha: 0.45) : muted,
          ),
        ),
      ),
    );
    return Container(
      constraints: const BoxConstraints(
        minHeight: ReportsDeskMetrics.tableFooterHeight,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              total == 0
                  ? 'No ${plural ?? '${noun}s'}'
                  : 'Showing $first–$last of $total '
                        '${total == 1 ? noun : plural ?? '${noun}s'}',
              style: DashText.caption.copyWith(
                color: muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (pages > 1) ...[
            arrow(
              'Previous page',
              ShellIcons.chevronLeft,
              page > 0 ? () => onPage(page - 1) : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${page + 1} / $pages',
                style: DashText.meta.copyWith(color: AppColors.textPrimary),
              ),
            ),
            arrow(
              'Next page',
              ShellIcons.arrowRight,
              page < pages - 1 ? () => onPage(page + 1) : null,
            ),
          ],
        ],
      ),
    );
  }
}

// --- cells -----------------------------------------------------------------

/// A row's two lines: the name over a quiet second line.
class InventoryTwoLine extends StatelessWidget {
  const InventoryTwoLine({
    required this.title,
    this.subtitle,
    this.note,
    this.titleStyle,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// A third line, for what must not be cut off the end of [subtitle]: the
  /// work order a tool is out for.
  final String? note;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              titleStyle ?? DashText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        for (final line in [subtitle, note])
          if (line != null && line.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.caption.copyWith(
                color: DashColors.toneInk(DashTone.ended),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
      ],
    );
  }
}

/// A row's icon button: 32px, a muted glyph, a tooltip that names what it
/// acts on ("Edit LED Bulbs").
class InventoryRowIconButton extends StatelessWidget {
  const InventoryRowIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.danger = false,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints.tightFor(
      width: 32 * _px,
      height: 32 * _px,
    ),
    padding: EdgeInsets.zero,
    iconSize: 18 * _px,
    style: ButtonStyle(
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(DashMetrics.controlRadius),
          ),
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? (danger ? DashColors.toneInk(DashTone.danger) : AppColors.primary)
            : DashColors.toneInk(DashTone.ended),
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? (danger
                  ? DashColors.toneFill(DashTone.danger)
                  : DashColors.filterSelected)
            : Colors.transparent,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    icon: Icon(icon),
  );
}

/// A person's initials in a 28px circle, navy's lightest step.
class InventoryAvatarDot extends StatelessWidget {
  const InventoryAvatarDot({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 28 * _px,
      height: 28 * _px,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DashColors.filterSelected,
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsOf(name),
        style: DashText.meta.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
          fontSize: 11 * _px,
        ),
      ),
    ),
  );
}
