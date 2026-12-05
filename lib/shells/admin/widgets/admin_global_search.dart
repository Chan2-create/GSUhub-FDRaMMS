import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/motion.dart';
import '../../../features/damage_reports/data/models/damage_report.dart';
import '../../../features/damage_reports/presentation/report_providers.dart';
import '../../../features/facilities/data/models/building.dart';
import '../../../features/facilities/presentation/facility_directory.dart';
import '../../../features/user_management/data/models/app_user.dart';
import '../../../features/user_management/presentation/personnel_directory_providers.dart';
import '../../../features/work_orders/data/models/work_order.dart';
import '../../../features/work_orders/presentation/work_order_providers.dart';
import '../console_shortcuts.dart';
import '../global_search.dart';
import '../shell/bar_controls.dart';
import '../shell/shell_icon.dart';

/// The top bar's search (2026-12-01; restyled 2026-12-04): report and
/// work-order numbers, locations and buildings, reporters and utility
/// personnel. A field with the "/" key cap; typing opens a panel under
/// it with the answers grouped, the matching letters in bold, and the
/// keys that work there at its foot: the arrows move, Enter opens, Esc
/// closes. It waits for a pause in the typing before searching, and
/// searches the lists the console already holds, so it is quick and
/// finds only what the administrator may open.
///
/// [iconOnly] is the magnifier where the bar is short of room; the field
/// is then at the head of the panel.
class AdminGlobalSearch extends ConsumerStatefulWidget {
  const AdminGlobalSearch({
    super.key,
    this.iconOnly = false,
    this.width = BarMetrics.searchWidth,
  });

  final bool iconOnly;

  /// The field's width in the bar.
  final double width;

  /// The pause in typing before it searches.
  static const Duration debounce = Duration(milliseconds: 200);

  static const String hint = 'Search the console';

  @override
  ConsumerState<AdminGlobalSearch> createState() => _AdminGlobalSearchState();
}

class _AdminGlobalSearchState extends ConsumerState<AdminGlobalSearch> {
  final _search = TextEditingController();
  final _focus = FocusNode(debugLabel: 'console search');
  final _popover = GlobalKey<BarPopoverState>();
  final _rows = <int, GlobalKey>{};
  Timer? _debounce;
  String? _resolvedQuery;

  /// The answer the arrow keys are on.
  int _highlight = 0;

  @override
  void initState() {
    super.initState();
    // The / shortcut (2026-12-02).
    ref.listenManual(consoleSearchRequestsProvider, (_, _) {
      if (!mounted) return;
      if (!widget.iconOnly) _focus.requestFocus();
      _openPanel();
    });
    // Keep the lists the search reads warm while the header is shown.
    ref
      ..listenManual(reportsStreamProvider, (_, _) {})
      ..listenManual(workOrdersStreamProvider, (_, _) {})
      ..listenManual(buildingsProvider, (_, _) {})
      ..listenManual(activeStaffProvider, (_, _) {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<T> _value<T>(AsyncValue<Result<List<T>>> value) => switch (value) {
    AsyncData(value: Success(:final value)) => value,
    _ => const [],
  };

  /// The answers for what was typed, once the typing has paused.
  List<SearchHit> get _hits {
    final query = _search.text;
    if (query.trim().length < 2 || _resolvedQuery != query) return const [];
    return searchConsole(
      query,
      reports: _value<DamageReport>(ref.read(reportsStreamProvider)),
      workOrders: _value<WorkOrder>(ref.read(workOrdersStreamProvider)),
      buildings: _value<Building>(ref.read(buildingsProvider)),
      personnel: _value<AppUser>(ref.read(activeStaffProvider)),
    );
  }

  void _openPanel() {
    final popover = _popover.currentState;
    if (popover != null && !popover.isOpen) popover.open();
  }

  void _onQueryChanged(String query) {
    _openPanel();
    _debounce?.cancel();
    setState(() {
      _resolvedQuery = null;
      _highlight = 0;
    });
    _debounce = Timer(AdminGlobalSearch.debounce, () {
      if (!mounted || _search.text != query) return;
      setState(() => _resolvedQuery = query);
    });
  }

  void _move(int by) {
    final count = _hits.length;
    if (count == 0) return;
    setState(() => _highlight = (_highlight + by) % count);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _rows[_highlight]?.currentContext;
      if (row != null && row.mounted) {
        Scrollable.ensureVisible(
          row,
          duration: motionDuration(context, ShellMetrics.stateDuration),
          alignmentPolicy: by > 0
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  void _submit() {
    final hits = _hits;
    if (hits.isEmpty) return;
    _open(hits[_highlight.clamp(0, hits.length - 1)]);
  }

  void _dismiss() {
    _popover.currentState?.close();
    _focus.unfocus();
  }

  void _open(SearchHit hit) {
    _popover.currentState?.close();
    _debounce?.cancel();
    _search.clear();
    _resolvedQuery = null;
    _highlight = 0;
    _focus.unfocus();
    final name = hit.personnelSearch;
    if (name != null) {
      ref.read(personnelDirectoryViewProvider.notifier).setSearch(name);
    }
    GoRouter.of(context).go(hit.path);
  }

  Widget _field({required double width, bool autofocus = false}) =>
      _SearchField(
        key: widget.iconOnly ? null : const ValueKey('admin-global-search-bar'),
        controller: _search,
        focusNode: _focus,
        width: width,
        autofocus: autofocus,
        onTap: _openPanel,
        onChanged: _onQueryChanged,
        onSubmitted: _submit,
        onMove: _move,
        onEscape: _dismiss,
      );

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final panelWidth = widget.iconOnly
        ? (screen - 2 * BarMetrics.paddingCompact).clamp(
            0.0,
            BarMetrics.searchPanelWidth,
          )
        : BarMetrics.searchPanelWidth;

    return BarPopover(
      key: _popover,
      width: panelWidth,
      // Typing goes on in the field; the narrow panel's own field takes
      // focus as it opens.
      takeFocus: false,
      edge: widget.iconOnly ? PopoverEdge.end : PopoverEdge.start,
      onClose: _rows.clear,
      panel: (context, close) => _Panel(
        query: _search.text,
        resolved: _resolvedQuery == _search.text,
        hits: _hits,
        highlight: _highlight,
        rowKey: (i) => _rows.putIfAbsent(i, GlobalKey.new),
        onOpen: _open,
        compact: widget.iconOnly,
        field: widget.iconOnly
            ? Padding(
                padding: const EdgeInsets.all(BarMetrics.controlPadding),
                child: _field(
                  width: panelWidth - 2 * BarMetrics.controlPadding,
                  autofocus: true,
                ),
              )
            : null,
      ),
      builder: (context, open, toggle) => widget.iconOnly
          ? BarIconButton(
              key: const ValueKey('admin-global-search-trigger'),
              icon: ShellIcons.search,
              tooltip: 'Search',
              open: open,
              onPressed: toggle,
            )
          : _field(width: widget.width),
    );
  }
}

/// The field: a magnifier, the text, and a clear button once something is
/// typed. Drawn as the sidebar's search is (2026-12-04): a raised field on
/// a hairline edge, its icon at the frame's one size, no key cap ("/"
/// still opens it). Its edge and magnifier darken under the pointer; while
/// typing, the edge takes the focus colour with a soft halo.
class _SearchField extends StatefulWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.width,
    required this.onTap,
    required this.onChanged,
    required this.onSubmitted,
    required this.onMove,
    required this.onEscape,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final double width;
  final bool autofocus;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final ValueChanged<int> onMove;
  final VoidCallback onEscape;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_redraw);
    widget.focusNode.addListener(_redraw);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    widget.focusNode.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus;
    final empty = widget.controller.text.isEmpty;
    return MouseRegion(
      cursor: SystemMouseCursors.text,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: motionDuration(context, ShellMetrics.stateDuration),
        width: widget.width,
        height: BarMetrics.control,
        padding: EdgeInsetsDirectional.only(
          start: BarMetrics.controlPadding,
          end: empty ? BarMetrics.controlPadding : BarMetrics.popoverInset,
        ),
        decoration: BoxDecoration(
          color: BarColors.surface,
          borderRadius: const BorderRadius.all(
            Radius.circular(BarMetrics.controlRadius),
          ),
          border: Border.all(
            color: focused
                ? BarColors.focusRing
                : _hovered
                ? BarColors.fieldHover
                : BarColors.border,
          ),
          boxShadow: focused
              ? [
                  BoxShadow(
                    color: BarColors.focusHalo,
                    spreadRadius: ShellMetrics.focusRingWidth,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            ShellIcon(
              ShellIcons.search,
              size: barControlIcon(context),
              color: focused || _hovered
                  ? BarColors.iconActive
                  : BarColors.icon,
            ),
            const SizedBox(width: BarMetrics.iconGap),
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                      widget.onMove(1),
                  const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                      widget.onMove(-1),
                  const SingleActivator(LogicalKeyboardKey.escape):
                      widget.onEscape,
                },
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  autofocus: widget.autofocus,
                  onTap: widget.onTap,
                  onChanged: widget.onChanged,
                  onSubmitted: (_) => widget.onSubmitted(),
                  textInputAction: TextInputAction.search,
                  style: BarText.control,
                  cursorColor: BarColors.focusRing,
                  decoration: InputDecoration.collapsed(
                    hintText: AdminGlobalSearch.hint,
                    hintStyle: BarText.hint,
                  ),
                ),
              ),
            ),
            if (!empty) ...[
              const SizedBox(width: BarMetrics.iconGap),
              BarPressable(
                onPressed: () {
                  widget.controller.clear();
                  widget.onChanged('');
                  widget.focusNode.requestFocus();
                },
                radius: BarMetrics.kbdRadius,
                builder: (context, hovered, focused) => Tooltip(
                  message: 'Clear the search',
                  child: Container(
                    width: BarMetrics.kbdHeight + BarMetrics.iconGapTight,
                    height: BarMetrics.kbdHeight + BarMetrics.iconGapTight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hovered ? BarColors.hover : Colors.transparent,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(BarMetrics.kbdRadius),
                      ),
                    ),
                    foregroundDecoration: focusRing(
                      focused: focused,
                      radius: BarMetrics.kbdRadius,
                      color: BarColors.focusRing,
                    ),
                    child: ShellIcon(
                      ShellIcons.clear,
                      size: BarMetrics.iconSmall,
                      color: BarColors.icon,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The panel under the field: what to type, the search under way, the
/// answers, or none; and the keys that work, at its foot.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.query,
    required this.resolved,
    required this.hits,
    required this.highlight,
    required this.rowKey,
    required this.onOpen,
    required this.compact,
    this.field,
  });

  final String query;
  final bool resolved;
  final List<SearchHit> hits;
  final int highlight;
  final GlobalKey Function(int index) rowKey;
  final ValueChanged<SearchHit> onOpen;
  final bool compact;
  final Widget? field;

  static const String tooShort =
      'Type at least two letters: a report or work-order number, a '
      'location, a building or a name.';

  @override
  Widget build(BuildContext context) {
    final term = query.trim();
    final Widget body;
    if (term.length < 2) {
      body = const _Start();
    } else if (!resolved) {
      body = const _Searching();
    } else if (hits.isEmpty) {
      body = _NoHits(term);
    } else {
      body = _Hits(
        hits: hits,
        term: term,
        highlight: highlight,
        rowKey: rowKey,
        onOpen: onOpen,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?field,
        if (field != null)
          Divider(height: 1, thickness: 1, color: BarColors.border),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxHeight: BarMetrics.searchPanelHeight,
          ),
          child: body,
        ),
        Divider(height: 1, thickness: 1, color: BarColors.border),
        _KeyHints(compact: compact),
      ],
    );
  }
}

/// Before two letters: what can be found, and how.
class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: BarMetrics.popoverPadding),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PopoverLabel('Search for'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BarMetrics.popoverPadding,
          ),
          child: Wrap(
            spacing: BarMetrics.gap,
            runSpacing: BarMetrics.gap,
            children: [for (final group in SearchGroup.values) _Scope(group)],
          ),
        ),
        const SizedBox(height: BarMetrics.controlPadding),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BarMetrics.popoverPadding,
          ),
          child: Text(_Panel.tooShort, style: BarText.caption),
        ),
      ],
    ),
  );
}

/// One kind of answer, as a quiet chip.
class _Scope extends StatelessWidget {
  const _Scope(this.group);

  final SearchGroup group;

  @override
  Widget build(BuildContext context) => Container(
    height: BarMetrics.control - BarMetrics.gap,
    padding: const EdgeInsets.symmetric(horizontal: BarMetrics.rowPadding),
    decoration: BoxDecoration(
      color: BarColors.field,
      borderRadius: const BorderRadius.all(
        Radius.circular(BarMetrics.rowRadius),
      ),
      border: Border.all(color: BarColors.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ShellIcon(
          searchGroupIcon(group),
          size: BarMetrics.iconSmall,
          color: BarColors.tileIcon,
        ),
        const SizedBox(width: BarMetrics.iconGap),
        Text(group.label, style: BarText.control),
      ],
    ),
  );
}

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(BarMetrics.popoverPadding),
    child: Row(
      children: [
        SizedBox.square(
          dimension: BarMetrics.iconSmall,
          child: CircularProgressIndicator(
            strokeWidth: ShellMetrics.focusRingWidth,
            color: BarColors.icon,
          ),
        ),
        const SizedBox(width: BarMetrics.controlPadding),
        Text('Searching…', style: BarText.caption),
      ],
    ),
  );
}

class _NoHits extends StatelessWidget {
  const _NoHits(this.term);

  final String term;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(BarMetrics.emptyPadding),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: BarMetrics.emptyIcon,
          height: BarMetrics.emptyIcon,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BarColors.tile,
            shape: BoxShape.circle,
          ),
          child: ShellIcon(
            ShellIcons.noResults,
            size: BarMetrics.icon,
            color: BarColors.icon,
          ),
        ),
        const SizedBox(height: BarMetrics.controlPadding),
        Text(
          'Nothing found for "$term".',
          style: BarText.rowTitleStrong,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: BarMetrics.iconGapTight),
        Text(
          'Try a report or work-order number, a building or a name.',
          style: BarText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// The answers, by group, each group's count at its end.
class _Hits extends StatelessWidget {
  const _Hits({
    required this.hits,
    required this.term,
    required this.highlight,
    required this.rowKey,
    required this.onOpen,
  });

  final List<SearchHit> hits;
  final String term;
  final int highlight;
  final GlobalKey Function(int index) rowKey;
  final ValueChanged<SearchHit> onOpen;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    SearchGroup? group;
    for (final (i, hit) in hits.indexed) {
      if (hit.group != group) {
        final current = group = hit.group;
        children.add(
          KeyedSubtree(
            key: ValueKey('admin-global-search-group-${current.name}'),
            child: PopoverLabel(
              current.label,
              trailing: Text(
                '${hits.where((hit) => hit.group == current).length}',
                style: BarText.group,
              ),
            ),
          ),
        );
      }
      final selected = i == highlight;
      children.add(
        PopoverRow(
          key: rowKey(i),
          title: hit.title,
          titleWidget: _Marked(text: hit.title, term: term),
          caption: hit.subtitle.isEmpty ? null : hit.subtitle,
          leading: IconTile(searchGroupIcon(hit.group)),
          highlighted: selected,
          trailing: selected
              ? const Kbd('Enter', icon: ShellIcons.enterKey)
              : null,
          onTap: () => onOpen(hit),
        ),
      );
    }
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.only(bottom: BarMetrics.popoverInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// [text] with the letters that matched [term] in bold.
class _Marked extends StatelessWidget {
  const _Marked({required this.text, required this.term});

  final String text;
  final String term;

  @override
  Widget build(BuildContext context) {
    final base = BarText.rowTitle.copyWith(color: BarText.crumb.color);
    final strong = BarText.rowTitleStrong;
    final at = text.toLowerCase().indexOf(term.toLowerCase());
    return Text.rich(
      at < 0
          ? TextSpan(text: text, style: strong)
          : TextSpan(
              style: base,
              children: [
                TextSpan(text: text.substring(0, at)),
                TextSpan(
                  text: text.substring(at, at + term.length),
                  style: strong,
                ),
                TextSpan(text: text.substring(at + term.length)),
              ],
            ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// The panel's foot: the keys that work in it.
class _KeyHints extends StatelessWidget {
  const _KeyHints({required this.compact});

  /// The narrow panel leaves out the command palette's key.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget hint(List<Widget> keys, String what) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final key in keys) ...[
          key,
          const SizedBox(width: BarMetrics.iconGapTight),
        ],
        Text(what, style: BarText.caption),
      ],
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BarMetrics.popoverPadding,
          vertical: BarMetrics.rowPadding,
        ),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: BarMetrics.groupGap,
                runSpacing: BarMetrics.gap,
                children: [
                  hint(const [
                    Kbd('Up', icon: ShellIcons.arrowUp),
                    Kbd('Down', icon: ShellIcons.arrowDown),
                  ], 'to move'),
                  hint(const [
                    Kbd('Enter', icon: ShellIcons.enterKey),
                  ], 'to open'),
                  hint(const [Kbd('Esc')], 'to close'),
                ],
              ),
            ),
            if (!compact) hint(const [Kbd('Ctrl K')], 'commands'),
          ],
        ),
      ),
    );
  }
}

/// Each group's icon: the sidebar's, for the same things.
String searchGroupIcon(SearchGroup group) => switch (group) {
  SearchGroup.reports => ShellIcons.reports,
  SearchGroup.workOrders => ShellIcons.workOrders,
  SearchGroup.buildings => ShellIcons.facilities,
  SearchGroup.people => ShellIcons.user,
};
