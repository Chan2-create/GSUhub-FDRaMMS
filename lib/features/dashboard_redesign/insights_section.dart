import 'package:flutter/material.dart';

import 'app_table.dart';
import 'app_theme.dart';
import 'dashboard_strings.dart';
import 'dashboard_widgets.dart';
import 'models.dart';

/// The month's reports broken down by status, category or building: a
/// stacked bar and a table of counts and shares. Empty rows stay hidden
/// unless asked for; reports left out of the counts are noted, with why.
class InsightsSection extends StatefulWidget {
  const InsightsSection({
    required this.breakdowns,
    required this.excluded,
    super.key,
  });

  final List<InsightBreakdown> breakdowns;

  /// Reports left out of every count.
  final int excluded;

  @override
  State<InsightsSection> createState() => _InsightsSectionState();
}

class _InsightsSectionState extends State<InsightsSection>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: widget.breakdowns.length,
    vsync: this,
  )..addListener(_onTab);

  bool _showEmpty = false;

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTab)
      ..dispose();
    super.dispose();
  }

  /// The tabs' own width: each label and its padding.
  double _tabsWidth(BuildContext context) {
    final tabTheme = TabBarTheme.of(context);
    final style = tabTheme.labelStyle ?? Theme.of(context).textTheme.labelLarge;
    final padding = tabTheme.labelPadding?.horizontal ?? 32;
    final scaler = MediaQuery.textScalerOf(context);
    var width = 0.0;
    for (final b in widget.breakdowns) {
      final painter = TextPainter(
        text: TextSpan(text: b.tab, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      width += painter.width.ceilToDouble() + padding;
      painter.dispose();
    }
    return width + 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final breakdown = widget.breakdowns[_tabs.index];
    final total = breakdown.total;
    final rows = breakdown.counts
        .where((c) => _showEmpty || c.count > 0)
        .toList();

    return DashboardSection(
      title: DashboardStrings.insightsTitle,
      subtitle: DashboardStrings.insightsPeriod,
      // A scrollable TabBar fills whatever width it is given; sized to
      // its tabs, it sits at the head's end.
      trailing: SizedBox(
        width: _tabsWidth(context),
        child: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            for (final b in widget.breakdowns) Tab(height: 32, text: b.tab),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$total', style: text.titleLarge?.tabular),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DashboardStrings.insightsTotalSuffix,
                        style: text.bodySmall,
                      ),
                    ),
                    _ExcludedNote(count: widget.excluded),
                  ],
                ),
                const SizedBox(height: 12),
                StackedBar(counts: breakdown.counts),
              ],
            ),
          ),
          const Divider(),
          AppTable(
            emptyText: DashboardStrings.insightsEmpty,
            columns: const [
              AppTableColumn(label: DashboardStrings.columnBreakdown, flex: 3),
              AppTableColumn(
                label: DashboardStrings.columnCount,
                width: 48,
                align: CellAlign.end,
              ),
              AppTableColumn(
                label: DashboardStrings.columnShare,
                width: 48,
                align: CellAlign.end,
              ),
            ],
            rows: [
              for (final count in rows)
                AppTableRow(
                  cells: [
                    StatusText(label: count.label, tone: count.tone),
                    CellText('${count.count}', numeric: true, maxLines: 1),
                    CellText(
                      DashboardStrings.share(count.count, total),
                      numeric: true,
                      muted: true,
                      maxLines: 1,
                    ),
                  ],
                  compactTitle: StatusText(
                    label: count.label,
                    tone: count.tone,
                  ),
                  compactMeta: Text(
                    [
                      '${count.count}',
                      DashboardStrings.share(count.count, total),
                    ].join(DashboardStrings.metaSeparator),
                    style: text.bodySmall?.tabular,
                  ),
                ),
            ],
          ),
          const Divider(),
          _EmptyToggle(
            label: breakdown.emptyToggleLabel,
            value: _showEmpty,
            onChanged: (value) => setState(() => _showEmpty = value),
          ),
        ],
      ),
    );
  }
}

/// "Excluded 3", with an info mark whose tooltip says what was left out.
class _ExcludedNote extends StatelessWidget {
  const _ExcludedNote({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    return Tooltip(
      message: DashboardStrings.excludedNote,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DashboardStrings.excludedCount(count),
            style: Theme.of(context).textTheme.bodySmall?.tabular,
          ),
          const SizedBox(width: 4),
          Icon(Icons.info_outline, size: 14, color: colors.muted),
        ],
      ),
    );
  }
}

/// The switch that shows rows with nothing in them.
class _EmptyToggle extends StatelessWidget {
  const _EmptyToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            Transform.scale(
              scale: 0.8,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    ),
  );
}
