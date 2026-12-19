import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/widgets/category_donut.dart' show CategorySlice;
import '../../../core/widgets/motion.dart';
import '../../../features/dashboard/presentation/dashboard_layout.dart';
import '../../../features/dashboard/presentation/dashboard_providers.dart';
import '../../../features/dashboard/presentation/dashboard_screen.dart'
    show openReports;
import '../shell/shell_icon.dart';
import 'dashboard_async.dart';
import 'dashboard_card.dart';
import 'dashboard_motion.dart';
import 'status_chip.dart';

/// "Insights" (2026-12-04): the period in charts, one surface, one chart
/// at a time behind tabs: Status, Priority, Category, Building. Each tab
/// is one of Edit dashboard's entries; hidden ones are not offered, and
/// they come in the administrator's order.
///
/// Every chart is labelled directly, says itself to a screen reader in a
/// sentence, and shows each mark's numbers on hover.
class InsightsPanel extends ConsumerStatefulWidget {
  const InsightsPanel({required this.parts, super.key});

  /// The entries shown, in order: any of the status breakdown, priority,
  /// categories and buildings.
  final List<DashboardWidget> parts;

  static String tabLabel(DashboardWidget part) => switch (part) {
    DashboardWidget.statusBreakdown => 'Status',
    DashboardWidget.priority => 'Priority',
    DashboardWidget.categories => 'Category',
    DashboardWidget.buildings => 'Building',
    _ => part.label,
  };

  @override
  ConsumerState<InsightsPanel> createState() => _InsightsPanelState();
}

class _InsightsPanelState extends ConsumerState<InsightsPanel> {
  DashboardWidget? _chosen;

  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final shown = parts.contains(_chosen) ? _chosen! : parts.first;
    final total = ref
        .watch(dashboardCountsProvider)
        .value
        ?.fold((counts) => counts.total, (_) => null);

    return DashboardCard(
      title: 'Insights',
      subtitle: total == null
          ? 'The reports in the total.'
          : 'The $total report${total == 1 ? '' : 's'} in the total.',
      trailing: parts.length < 2
          ? null
          : _Tabs(
              parts: parts,
              chosen: shown,
              onChoose: (part) => setState(() => _chosen = part),
            ),
      child: KeyedSubtree(
        key: ValueKey('insights-${shown.name}'),
        child: switch (shown) {
          DashboardWidget.statusBreakdown => const _StatusInsight(),
          DashboardWidget.priority => const _PriorityInsight(),
          DashboardWidget.categories => const _CategoryInsight(),
          DashboardWidget.buildings => const _BuildingInsight(),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

// --- the tabs ---

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.parts,
    required this.chosen,
    required this.onChoose,
  });

  final List<DashboardWidget> parts;
  final DashboardWidget chosen;
  final ValueChanged<DashboardWidget> onChoose;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Chart',
    child: Wrap(
      spacing: DashMetrics.headerGap,
      children: [
        for (final part in parts)
          _Tab(
            key: ValueKey('insights-tab-${part.name}'),
            label: InsightsPanel.tabLabel(part),
            selected: part == chosen,
            onPressed: () => onChoose(part),
          ),
      ],
    ),
  );
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final duration = motionDuration(context, DashMetrics.stateDuration);
    final ring = _focused && keyboardFocus;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: widget.label,
      // Excluding the tab's text excludes its InkWell's action too.
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: BorderRadius.circular(DashMetrics.segmentRadius),
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: AnimatedContainer(
            duration: duration,
            curve: DashMetrics.stateCurve,
            height: DashMetrics.filterHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.controlGap + 2,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? AppColors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            foregroundDecoration: ring
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      DashMetrics.segmentRadius,
                    ),
                    border: Border.all(
                      color: DashColors.focusRing,
                      width: DashMetrics.focusRing,
                    ),
                  )
                : null,
            // Centred up and down only: a Container's own alignment would
            // stretch the tab to the whole width it is allowed.
            child: Center(
              widthFactor: 1,
              child: Text(
                widget.label,
                style: (selected ? DashText.segmentSelected : DashText.segment)
                    .copyWith(
                      fontSize: DashText.body.fontSize,
                      color: selected || _hovered
                          ? AppColors.textPrimary
                          : null,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- shared pieces ---

/// One key of a legend: a swatch and its words.
class _Key extends StatelessWidget {
  const _Key({required this.swatch, required this.label});

  final Widget swatch;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      swatch,
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: DashText.caption)),
    ],
  );
}

Widget _swatch(Color fill, {Color? outline, double outlineWidth = 1.5}) =>
    Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(3),
        border: outline == null
            ? null
            : Border.all(color: outline, width: outlineWidth),
      ),
    );

String _percent(int part, int whole) =>
    whole == 0 ? '0%' : '${(part / whole * 100).round()}%';

String _reports(int n) => '$n report${n == 1 ? '' : 's'}';

/// A clickable line of a chart's list: a quiet fill under the pointer, a
/// ring from the keyboard; nothing when it opens nothing.
class _ListLine extends StatefulWidget {
  const _ListLine({
    required this.child,
    required this.semanticLabel,
    super.key,
    this.onTap,
  });

  final Widget child;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  State<_ListLine> createState() => _ListLineState();
}

class _ListLineState extends State<_ListLine> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(DashMetrics.controlRadius);
    final line = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DashMetrics.controlGap,
        vertical: DashMetrics.controlGap,
      ),
      child: widget.child,
    );
    if (widget.onTap == null) {
      return Semantics(
        container: true,
        label: widget.semanticLabel,
        excludeSemantics: true,
        child: line,
      );
    }
    final ring = _focused && keyboardFocus;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      // Excluding the line's text excludes its InkWell's action too.
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: radius,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: AnimatedContainer(
            duration: motionDuration(context, DashMetrics.stateDuration),
            curve: DashMetrics.stateCurve,
            decoration: BoxDecoration(
              color: _hovered ? DashColors.hoverFill : Colors.transparent,
              borderRadius: radius,
              border: Border.all(
                color: ring ? DashColors.focusRing : Colors.transparent,
                width: DashMetrics.focusRing,
              ),
            ),
            child: line,
          ),
        ),
      ),
    );
  }
}

// --- Status ---

/// The counted reports by status: one stacked bar in workflow order, the
/// statuses named under it with their counts, and the reports left out
/// of the count beneath.
class _StatusInsight extends ConsumerStatefulWidget {
  const _StatusInsight();

  @override
  ConsumerState<_StatusInsight> createState() => _StatusInsightState();
}

class _StatusInsightState extends ConsumerState<_StatusInsight> {
  bool _showEmpty = false;

  @override
  Widget build(BuildContext context) => DashboardAsync<DashboardCounts>(
    value: ref.watch(dashboardCountsProvider),
    onRetry: () => refreshDashboard(ref),
    data: (counts) {
      const statuses = DashboardScope.counted;
      final active = [
        for (final s in statuses)
          if (counts.byStatus[s]! > 0) s,
      ];
      final empty = statuses.length - active.length;
      final listed = _showEmpty ? statuses : active;
      final total = counts.total;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$total counted',
            key: const ValueKey('status-counted-badge'),
            style: DashText.body.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: DashMetrics.controlGap),
          if (active.isEmpty)
            Text('No reports in this period.', style: DashText.caption)
          else
            _StackedBar(
              segments: [
                for (final s in active)
                  (
                    label: statusName(s),
                    count: counts.byStatus[s]!,
                    color: DashColors.toneDot(statusTone(s)),
                  ),
              ],
              total: total,
            ),
          const SizedBox(height: DashMetrics.bodyGap - 4),
          LayoutBuilder(
            builder: (context, box) {
              final perRow = box.maxWidth >= 880
                  ? 4
                  : box.maxWidth >= 440
                  ? 2
                  : 1;
              final itemWidth =
                  (box.maxWidth - DashMetrics.controlGap * (perRow - 1)) /
                  perRow;
              return Wrap(
                spacing: DashMetrics.controlGap,
                children: [
                  for (final s in listed)
                    SizedBox(
                      width: itemWidth,
                      child: _StatusLine(
                        status: s,
                        count: counts.byStatus[s]!,
                        total: total,
                        note: s == ReportStatus.approved && counts.scheduled > 0
                            ? '${counts.scheduled} scheduled'
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
          if (empty > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('toggle-empty-statuses'),
                onPressed: () => setState(() => _showEmpty = !_showEmpty),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: DashText.button,
                  padding: const EdgeInsets.symmetric(
                    horizontal: DashMetrics.controlGap,
                  ),
                ),
                child: Text(
                  _showEmpty
                      ? 'Hide empty statuses'
                      : 'Show $empty empty status${empty == 1 ? '' : 'es'}',
                ),
              ),
            ),
          const SizedBox(height: DashMetrics.controlGap),
          Divider(height: 1, thickness: 1, color: DashColors.divider),
          const SizedBox(height: DashMetrics.bodyGap - 4),
          _Excluded(counts: counts),
        ],
      );
    },
  );
}

class _StatusLine extends ConsumerWidget {
  const _StatusLine({
    required this.status,
    required this.count,
    required this.total,
    this.note,
  });

  final ReportStatus status;
  final int count;
  final int total;
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = statusName(status);
    return _ListLine(
      key: ValueKey('status-tile-${status.id}'),
      semanticLabel:
          '$name: $count${note == null ? '' : ', $note'}. Opens these reports.',
      onTap: () => openReports(context, ref, {status}),
      child: Row(
        children: [
          Container(
            width: DashMetrics.statusDot,
            height: DashMetrics.statusDot,
            decoration: BoxDecoration(
              color: count == 0
                  ? DashColors.trackEmpty
                  : DashColors.toneDot(statusTone(status)),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: DashMetrics.controlGap),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: name,
                children: [
                  if (note != null)
                    TextSpan(text: '  $note', style: DashText.caption),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(
                color: count == 0 ? AppColors.textMuted : null,
              ),
            ),
          ),
          const SizedBox(width: DashMetrics.controlGap),
          Text(
            '$count',
            style: DashText.body.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: count == 0 ? AppColors.textMuted : null,
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              _percent(count, total),
              textAlign: TextAlign.end,
              style: DashText.meta.copyWith(color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rejected, merged and archived: links, and why none is in the total.
class _Excluded extends ConsumerWidget {
  const _Excluded({required this.counts});

  final DashboardCounts counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: DashMetrics.headerGap,
        runSpacing: DashMetrics.headerGap,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              end: DashMetrics.headerGap,
            ),
            child: Text(
              'Not counted:',
              style: DashText.body.copyWith(color: AppColors.textSecondary),
            ),
          ),
          for (final way in ClosedOut.values)
            _ExcludedLink(way: way, count: counts.closedOut[way] ?? 0),
        ],
      ),
      const SizedBox(height: DashMetrics.headerGap),
      Text(
        'Rejected, merged and archived reports ended without the work, or '
        'were archived, so they are left out of the total and the charts.',
        style: DashText.caption,
      ),
    ],
  );
}

class _ExcludedLink extends ConsumerWidget {
  const _ExcludedLink({required this.way, required this.count});

  final ClosedOut way;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = statusName(way.status).toLowerCase();
    void open() => way == ClosedOut.archived
        ? openReports(context, ref, const {}, archived: true)
        : openReports(context, ref, {way.status});
    return Semantics(
      button: true,
      label: '$count $name. Opens them.',
      // Excluding the button's text excludes its action too.
      onTap: open,
      excludeSemantics: true,
      child: TextButton(
        onPressed: open,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(
            horizontal: DashMetrics.controlGap - 2,
          ),
          minimumSize: const Size(0, DashMetrics.filterHeight),
        ),
        child: Row(
          key: ValueKey('closed-out-${way.name}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$count',
              style: DashText.body.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              ' $name',
              style: DashText.body.copyWith(color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// One horizontal bar split into parts, a 2px gap between them, the ends
/// rounded; each part's numbers on hover; read out as one sentence.
class _StackedBar extends StatelessWidget {
  const _StackedBar({required this.segments, required this.total});

  final List<({String label, int count, Color color})> segments;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '$total reports: '
        '${[for (final s in segments) '${s.count} ${s.label.toLowerCase()}'].join(', ')}.',
    excludeSemantics: true,
    child: ChartReveal(
      builder: (context, progress, child) =>
          BarWipe(progress: progress, child: child!),
      child: _segments(),
    ),
  );

  Widget _segments() => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: SizedBox(
      height: 12,
      child: Row(
        // A bare ColoredBox takes the least height it may: stretched,
        // each segment fills the bar's 12.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: DashMetrics.markGap),
            Expanded(
              flex: segments[i].count,
              child: Tooltip(
                message:
                    '${segments[i].label}: ${segments[i].count} '
                    '(${_percent(segments[i].count, total)})',
                waitDuration: Duration.zero,
                child: ColoredBox(color: segments[i].color),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

// --- Priority ---

/// The counted reports by priority, Critical first: one bar per level in
/// its hue, scaled to the busiest. Solid, confirmed; the same hue lighter,
/// awaiting confirmation; outlined, finished. The bars add up to the
/// total, as before; only how the three parts are drawn changed.
class _PriorityInsight extends ConsumerWidget {
  const _PriorityInsight();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      DashboardAsync<List<PriorityCount>>(
        value: ref.watch(reportsByPriorityProvider),
        onRetry: () => refreshDashboard(ref),
        isEmpty: (counts) => counts.every((count) => count.total == 0),
        emptyMessage:
            'No reports to count in this period. Choose a longer period above.',
        data: (counts) {
          final busiest = counts
              .map((count) => count.total)
              .fold<int>(1, math.max);
          final ink = AppColors.textSecondary;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: DashMetrics.bodyGap,
                runSpacing: DashMetrics.headerGap,
                children: [
                  _Key(swatch: _swatch(ink), label: 'Confirmed'),
                  _Key(
                    swatch: _swatch(
                      Color.alphaBlend(
                        ink.withValues(alpha: 0.38),
                        DashColors.surface,
                      ),
                      outline: ink,
                      outlineWidth: 1,
                    ),
                    label: 'Awaiting confirmation',
                  ),
                  _Key(
                    swatch: _swatch(DashColors.surface, outline: ink),
                    label: 'Finished',
                  ),
                ],
              ),
              const SizedBox(height: DashMetrics.bodyGap),
              for (final (i, count) in counts.indexed) ...[
                if (i > 0) const SizedBox(height: DashMetrics.controlGap + 4),
                _PriorityBar(count: count, busiest: busiest),
              ],
            ],
          );
        },
      );
}

class _PriorityBar extends StatelessWidget {
  const _PriorityBar({required this.count, required this.busiest});

  final PriorityCount count;
  final int busiest;

  @override
  Widget build(BuildContext context) {
    final level = count.level;
    final hue = DashColors.priority(level);
    final total = count.total;
    // Awaiting: the tint with a hairline of the hue, so its edge shows on
    // the dark surface too; finished: the outline alone.
    final parts =
        <({int n, String name, Color fill, Color? outline, double width})>[
          (
            n: count.confirmed,
            name: 'confirmed',
            fill: hue,
            outline: null,
            width: 0,
          ),
          (
            n: count.unconfirmed,
            name: 'awaiting confirmation',
            fill: DashColors.priorityTint(level),
            outline: hue,
            width: 1,
          ),
          (
            n: count.finished,
            name: 'finished',
            fill: DashColors.surface,
            outline: hue,
            width: 1.5,
          ),
        ].where((p) => p.n > 0).toList();

    return Semantics(
      container: true,
      label:
          '${level.title}: $total report${total == 1 ? '' : 's'}, '
          '${count.open} open'
          '${count.unconfirmed == 0 ? '' : ', ${count.unconfirmed} awaiting confirmation'}'
          '${count.finished == 0 ? '' : ', ${count.finished} finished'}',
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Row(
              children: [
                Container(
                  width: DashMetrics.statusDot,
                  height: DashMetrics.statusDot,
                  decoration: BoxDecoration(color: hue, shape: BoxShape.circle),
                ),
                const SizedBox(width: DashMetrics.controlGap),
                Flexible(
                  child: Text(
                    level.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashText.body.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 16,
              child: ChartReveal(
                builder: (context, progress, child) =>
                    BarWipe(progress: progress, child: child!),
                child: Row(
                  children: [
                    for (var i = 0; i < parts.length; i++) ...[
                      if (i > 0) const SizedBox(width: DashMetrics.markGap),
                      Expanded(
                        flex: parts[i].n,
                        child: Tooltip(
                          message:
                              '${level.title}: ${parts[i].n} ${parts[i].name}',
                          waitDuration: Duration.zero,
                          child: Container(
                            decoration: BoxDecoration(
                              color: parts[i].fill,
                              borderRadius: BorderRadius.circular(4),
                              border: parts[i].outline == null
                                  ? null
                                  : Border.all(
                                      color: parts[i].outline!,
                                      width: parts[i].width,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (busiest > total) Spacer(flex: busiest - total),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$total',
              textAlign: TextAlign.end,
              style: DashText.body.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Category ---

/// The counted reports by category: a thin ring and, beside it, each
/// category named with its count and share. Five hues in fixed order;
/// past five, the rest share "Other". Hovering the ring names a slice in
/// its middle.
class _CategoryInsight extends ConsumerWidget {
  const _CategoryInsight();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      DashboardAsync<List<CategorySlice>>(
        value: ref.watch(reportsByCategoryProvider),
        onRetry: () => refreshDashboard(ref),
        isEmpty: (slices) => slices.isEmpty,
        emptyMessage:
            'No reports to chart in this period. Choose a longer period above.',
        data: (slices) => CategoryBreakdown(
          slices: slices,
          onOpenNotActedOn: (category) => openReports(
            context,
            ref,
            DashboardScope.needsReview.toSet(),
            category: category,
          ),
        ),
      );
}

/// The ring and its labels (2026-12-04), the dashboard's own; the
/// Analytics page keeps the shared donut.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({
    required this.slices,
    this.onOpenNotActedOn,
    super.key,
  });

  final List<CategorySlice> slices;

  /// Opens a category's reports no administrator has acted on yet.
  final ValueChanged<DamageCategory>? onOpenNotActedOn;

  /// Slices with their own hue; the rest are "Other".
  static const int coloured = 5;

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  int? _hovered;

  static const double _ring = 168;
  static const double _stroke = 18;
  static const double _legendMaxWidth = 560;

  @override
  Widget build(BuildContext context) {
    final slices = widget.slices;
    final total = slices.fold<int>(0, (sum, s) => sum + s.count);
    final series = DashColors.series;
    final shown = slices.take(CategoryBreakdown.coloured).toList();
    final rest = slices.skip(CategoryBreakdown.coloured).toList();
    final ring = <({String label, int count, Color color})>[
      for (final (i, s) in shown.indexed)
        (label: s.label, count: s.count, color: series[i]),
      if (rest.isNotEmpty)
        (
          label: 'Other',
          count: rest.fold<int>(0, (sum, s) => sum + s.count),
          color: DashColors.seriesOther,
        ),
    ];
    final hovered = _hovered == null ? null : ring[_hovered!];

    final donut = Semantics(
      label:
          'Reports by category: '
          '${[for (final s in slices) '${s.label} ${s.count}, ${_percent(s.count, total)}'].join('; ')}.',
      excludeSemantics: true,
      child: MouseRegion(
        onHover: (event) => setState(
          () => _hovered = _sliceAt(event.localPosition, ring, total),
        ),
        onExit: (_) => setState(() => _hovered = null),
        child: SizedBox.square(
          dimension: _ring,
          child: ChartReveal(
            builder: (context, progress, child) => CustomPaint(
              painter: _RingPainter(
                slices: ring,
                total: total,
                stroke: _stroke,
                highlighted: _hovered,
                track: DashColors.trackEmpty,
                progress: progress,
              ),
              child: child,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(_stroke + 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      hovered == null
                          ? '${slices.length}'
                          : _percent(hovered.count, total),
                      style: DashText.sectionTitle.copyWith(
                        fontSize: DashText.kpiValue.fontSize! * 0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      hovered == null
                          ? 'categor${slices.length == 1 ? 'y' : 'ies'}'
                          : hovered.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.caption,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, s) in slices.indexed)
          _CategoryLine(
            label: s.label,
            count: s.count,
            notActedOn: s.notActedOn,
            // Unclassified reports cannot be narrowed to; Pending ones
            // are all among Needs review.
            onOpenNotActedOn: s.category == null
                ? null
                : () => widget.onOpenNotActedOn?.call(s.category!),
            share: _percent(s.count, total),
            color: i < CategoryBreakdown.coloured
                ? series[i]
                : DashColors.seriesOther,
            emphasised:
                _hovered != null &&
                (_hovered == i ||
                    (_hovered == CategoryBreakdown.coloured &&
                        i >= CategoryBreakdown.coloured)),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 520
          ? Row(
              children: [
                donut,
                const SizedBox(width: DashMetrics.cardPadding + 8),
                // Kept near its names: on a wide page the counts would
                // otherwise drift a screen away from what they count.
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _legendMaxWidth,
                    ),
                    child: legend,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(child: donut),
                const SizedBox(height: DashMetrics.bodyGap),
                legend,
              ],
            ),
    );
  }

  /// The ring's slice under [point], or null off the ring.
  int? _sliceAt(
    Offset point,
    List<({String label, int count, Color color})> ring,
    int total,
  ) {
    const centre = Offset(_ring / 2, _ring / 2);
    final offset = point - centre;
    final r = offset.distance;
    if (r < _ring / 2 - _stroke - 4 || r > _ring / 2 + 2 || total == 0) {
      return null;
    }
    // From twelve o'clock, clockwise, 0 to 1.
    var turn = (math.atan2(offset.dy, offset.dx) + math.pi / 2) / (2 * math.pi);
    if (turn < 0) turn += 1;
    var start = 0.0;
    for (final (i, s) in ring.indexed) {
      final end = start + s.count / total;
      if (turn >= start && turn < end) return i;
      start = end;
    }
    return null;
  }
}

class _CategoryLine extends StatelessWidget {
  const _CategoryLine({
    required this.label,
    required this.count,
    required this.share,
    required this.color,
    required this.emphasised,
    this.notActedOn = 0,
    this.onOpenNotActedOn,
  });

  final String label;
  final int count;

  /// Reports of the category no administrator has acted on yet: said in
  /// amber after the count, and a link to them (2026-12-13).
  final int notActedOn;
  final VoidCallback? onOpenNotActedOn;
  final String share;
  final Color color;
  final bool emphasised;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label:
        '$label: ${_reports(count)}, $share'
        '${notActedOn == 0 ? '' : ', $notActedOn not acted on yet'}',
    onTap: notActedOn == 0 ? null : onOpenNotActedOn,
    excludeSemantics: true,
    child: AnimatedContainer(
      duration: motionDuration(context, DashMetrics.stateDuration),
      padding: const EdgeInsets.symmetric(
        horizontal: DashMetrics.controlGap,
        vertical: DashMetrics.controlGap - 2,
      ),
      decoration: BoxDecoration(
        color: emphasised ? DashColors.hoverFill : Colors.transparent,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      ),
      child: Row(
        children: [
          Container(
            width: DashMetrics.statusDot + 2,
            height: DashMetrics.statusDot + 2,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: DashMetrics.controlGap + 2),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.body,
            ),
          ),
          const SizedBox(width: DashMetrics.controlGap),
          if (notActedOn > 0) ...[
            Tooltip(
              message:
                  'Pending or Under Review: no administrator has acted '
                  'on them yet. Opens them on Work Order Reports.',
              child: InkWell(
                onTap: onOpenNotActedOn,
                borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    '$notActedOn not acted on',
                    style: DashText.caption.copyWith(
                      color: DashColors.toneInk(DashTone.waiting),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            Text(' · ', style: DashText.caption),
          ],
          Text(_reports(count), style: DashText.caption),
          SizedBox(
            width: 52,
            child: Text(
              share,
              textAlign: TextAlign.end,
              style: DashText.body.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.slices,
    required this.total,
    required this.stroke,
    required this.highlighted,
    required this.track,
    this.progress = 1,
  });

  final List<({String label, int count, Color color})> slices;
  final int total;
  final double stroke;
  final int? highlighted;
  final Color track;

  /// How much of the ring is drawn, 0 to 1: it sweeps in, clockwise from
  /// the top, the first time it is shown.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total == 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
      return;
    }
    // A 2px gap between slices, measured on the ring's middle.
    final gap = slices.length < 2 ? 0.0 : 2 / (rect.width / 2);
    final end = -math.pi / 2 + 2 * math.pi * progress;
    var start = -math.pi / 2;
    for (final (i, s) in slices.indexed) {
      if (start >= end) break;
      final sweep = s.count / total * 2 * math.pi;
      final drawn = math.min(
        math.max(sweep - gap, 0.001),
        end - start - gap / 2,
      );
      if (drawn <= 0) break;
      final dim = highlighted != null && highlighted != i;
      canvas.drawArc(
        rect,
        start + gap / 2,
        drawn,
        false,
        paint..color = dim ? s.color.withValues(alpha: 0.35) : s.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.slices != slices ||
      old.total != total ||
      old.highlighted != highlighted ||
      old.track != track ||
      old.progress != progress;
}

// --- Building ---

/// Open reports filed in the period, by building, the busiest first; a
/// building opens its reports on Damage Reports.
class _BuildingInsight extends ConsumerWidget {
  const _BuildingInsight();

  static const int shown = 8;

  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) => DashboardAsync<List<BuildingLoad>>(
    value: ref.watch(buildingLoadsProvider),
    onRetry: () => refreshDashboard(ref),
    isEmpty: (loads) => loads.isEmpty,
    emptyMessage:
        'No open reports in this period. Choose a longer period above.',
    data: (loads) {
      final most = loads.first.open;
      final open = {
        for (final status in ReportStatus.values)
          if (status.isOpen) status,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final load in loads.take(shown))
            _ListLine(
              semanticLabel:
                  '${load.name}: ${load.open} open'
                  '${load.buildingId == null ? '' : '. Opens its reports.'}',
              onTap: load.buildingId == null
                  ? null
                  : () => openReports(
                      context,
                      ref,
                      open,
                      buildingId: load.buildingId,
                    ),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      load.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.body.copyWith(
                        fontWeight: FontWeight.w500,
                        color: load.buildingId == null
                            ? AppColors.textMuted
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: DashMetrics.columnGap),
                  Expanded(
                    flex: 6,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: most == 0
                            ? 0
                            : (load.open / most).clamp(0.02, 1.0),
                        child: Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: DashColors.series.first,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${load.open} open',
                      textAlign: TextAlign.end,
                      style: DashText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (loads.length > shown)
            Padding(
              padding: const EdgeInsets.only(top: DashMetrics.controlGap),
              child: Text(
                'And ${loads.length - shown} more buildings. Work '
                'Order Reports lists them all.',
                style: DashText.caption,
              ),
            ),
        ],
      );
    },
  );
}
