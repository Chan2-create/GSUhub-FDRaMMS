import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_type_scale.dart';
import '../../../../core/theme/brand_colors.dart';

enum _PreviewTab { dashboard, reports, workOrders }

/// A sample of the console in a browser frame (2026-12-04), labelled as an
/// illustration. Every number and record in it is made up, and it says so.
///
/// Drawn with the public pages' type scale: nothing in it is smaller than
/// [AppTypeScale.minSize], so it shows less than the real console rather
/// than shrinking it.
class ExploreDashboardPreview extends StatefulWidget {
  const ExploreDashboardPreview({super.key});

  @override
  State<ExploreDashboardPreview> createState() =>
      _ExploreDashboardPreviewState();
}

class _ExploreDashboardPreviewState extends State<ExploreDashboardPreview> {
  _PreviewTab _selectedTab = _PreviewTab.dashboard;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: BrandColors.white,
        borderRadius: AppRadius.extraLarge,
        boxShadow: AppShadows.overlay,
      ),
      // Over the content, so the frame bar's grey cannot cover the edge.
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadius.extraLarge,
        border: Border.all(color: BrandColors.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth >= 480
              ? AppSpacing.xl
              : AppSpacing.lg;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BrowserFrameBar(),
              Padding(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PreviewTabs(
                      selected: _selectedTab,
                      onSelected: (tab) => setState(() => _selectedTab = tab),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AnimatedSwitcher(
                      duration: motion,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      child: switch (_selectedTab) {
                        _PreviewTab.dashboard => const _DashboardMock(
                          key: ValueKey(_PreviewTab.dashboard),
                        ),
                        _PreviewTab.reports => const _ReportsMock(
                          key: ValueKey(_PreviewTab.reports),
                        ),
                        _PreviewTab.workOrders => const _WorkOrdersMock(
                          key: ValueKey(_PreviewTab.workOrders),
                        ),
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The mock's smallest text: 13px, the pages' floor.
const TextStyle _small = TextStyle(
  fontFamily: AppTypeScale.family,
  fontSize: AppTypeScale.minSize,
  height: 18 / 13,
  color: BrandColors.ink600,
);

class _BrowserFrameBar extends StatelessWidget {
  const _BrowserFrameBar();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    decoration: const BoxDecoration(
      color: BrandColors.page,
      border: Border(bottom: BorderSide(color: BrandColors.line)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BrowserDot(),
                  SizedBox(width: 6),
                  _BrowserDot(),
                  SizedBox(width: 6),
                  _BrowserDot(),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Container(
              constraints: const BoxConstraints(maxWidth: 220),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: BrandColors.white,
                borderRadius: AppRadius.large,
                border: Border.all(color: BrandColors.line),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: BrandColors.ink500,
                  ),
                  SizedBox(width: AppSpacing.xs + 2),
                  Flexible(
                    child: Text(
                      'GSUhub admin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _small,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const _IllustrativeTag(),
      ],
    ),
  );
}

class _BrowserDot extends StatelessWidget {
  const _BrowserDot();

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: const BoxDecoration(
      color: BrandColors.navy200,
      shape: BoxShape.circle,
    ),
  );
}

class _IllustrativeTag extends StatelessWidget {
  const _IllustrativeTag();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md - 2,
      vertical: AppSpacing.xs,
    ),
    decoration: const BoxDecoration(
      color: BrandColors.gold100,
      borderRadius: AppRadius.large,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 14,
          color: BrandColors.gold900,
        ),
        const SizedBox(width: AppSpacing.xs + 2),
        Flexible(
          child: Text(
            'Illustrative preview, not live data',
            style: _small.copyWith(
              color: BrandColors.gold900,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PreviewTabs extends StatelessWidget {
  const _PreviewTabs({required this.selected, required this.onSelected});

  final _PreviewTab selected;
  final ValueChanged<_PreviewTab> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      for (final (tab, label, icon) in const [
        (_PreviewTab.dashboard, 'Dashboard', Icons.dashboard_outlined),
        (_PreviewTab.reports, 'Damage reports', Icons.assignment_outlined),
        (_PreviewTab.workOrders, 'Work orders', Icons.handyman_outlined),
      ])
        _PreviewTabChip(
          label: label,
          icon: icon,
          selected: selected == tab,
          onTap: () => onSelected(tab),
        ),
    ],
  );
}

class _PreviewTabChip extends StatefulWidget {
  const _PreviewTabChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_PreviewTabChip> createState() => _PreviewTabChipState();
}

class _PreviewTabChipState extends State<_PreviewTabChip> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final foreground = selected ? BrandColors.white : BrandColors.ink700;
    final background = selected
        ? BrandColors.navy800
        : _hovered
        ? BrandColors.navy50
        : BrandColors.white;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: '${widget.label} preview',
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadius.large,
              border: Border.all(
                color: _focused
                    ? BrandColors.navy800
                    : selected
                    ? BrandColors.navy800
                    : BrandColors.line,
                width: _focused ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 16, color: foreground),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  widget.label,
                  style: AppTypeScale.labelMedium.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardMock extends StatelessWidget {
  const _DashboardMock({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Campus maintenance overview',
        style: AppTypeScale.titleSmall.copyWith(color: BrandColors.ink900),
      ),
      const SizedBox(height: AppSpacing.md),
      const IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _StatTile(
                value: '128',
                label: 'Reports',
                dot: BrandColors.navy800,
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatTile(
                value: '14',
                label: 'To review',
                dot: BrandColors.gold500,
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatTile(
                value: '3',
                label: 'Overdue',
                dot: BrandColors.error,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      LayoutBuilder(
        builder: (context, constraints) {
          const bars = _ChartCard(
            title: 'Reports by month',
            subtitle: 'January to June',
            child: _MonthlyBarChart(),
          );
          const line = _ChartCard(
            title: 'Days to resolve',
            subtitle: 'Average, falling',
            child: _ResolutionLineChart(),
          );
          if (constraints.maxWidth < 440) {
            return const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bars,
                SizedBox(height: AppSpacing.md),
                line,
              ],
            );
          }
          return const Row(
            children: [
              Expanded(child: bars),
              SizedBox(width: AppSpacing.md),
              Expanded(child: line),
            ],
          );
        },
      ),
    ],
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.dot,
  });

  final String value;
  final String label;
  final Color dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: const BoxDecoration(
      color: BrandColors.page,
      borderRadius: AppRadius.large,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTypeScale.headlineSmall.copyWith(
            color: BrandColors.ink900,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: AppSpacing.xs + 2),
            Expanded(child: Text(label, style: _small)),
          ],
        ),
      ],
    ),
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: BrandColors.white,
      borderRadius: AppRadius.large,
      border: Border.all(color: BrandColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: _small.copyWith(
            color: BrandColors.ink900,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(subtitle, style: _small),
        const SizedBox(height: AppSpacing.md),
        SizedBox(height: 96, child: child),
      ],
    ),
  );
}

class _MonthlyBarChart extends StatelessWidget {
  const _MonthlyBarChart();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Bar chart of monthly damage reports from January to June',
    image: true,
    child: BarChart(
      BarChartData(
        maxY: 12,
        alignment: BarChartAlignment.spaceAround,
        barTouchData: const BarTouchData(enabled: false),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: [
          for (final (index, value) in [5.0, 7.0, 6.0, 10.0, 8.0, 11.0].indexed)
            BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: value,
                  width: 14,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  color: index == 5 ? BrandColors.navy800 : BrandColors.navy200,
                ),
              ],
            ),
        ],
      ),
      duration: const Duration(milliseconds: 350),
    ),
  );
}

class _ResolutionLineChart extends StatelessWidget {
  const _ResolutionLineChart();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Line chart of average resolution time falling from January to June',
    image: true,
    child: LineChart(
      LineChartData(
        minX: 0,
        maxX: 5,
        minY: 0,
        maxY: 12,
        lineTouchData: const LineTouchData(enabled: false),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: const [
              FlSpot(0, 10),
              FlSpot(1, 8.5),
              FlSpot(2, 9),
              FlSpot(3, 6),
              FlSpot(4, 5),
              FlSpot(5, 3.5),
            ],
            isCurved: true,
            color: BrandColors.success,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: BrandColors.success.withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 350),
    ),
  );
}

class _ReportsMock extends StatelessWidget {
  const _ReportsMock({super.key});

  static const _reports = [
    ('DR-0128', 'Leaking ceiling', 'Library, 2nd floor', 'Under review'),
    ('DR-0127', 'Broken corridor light', 'Science Building', 'In progress'),
    ('DR-0126', 'Damaged classroom chair', 'Education Building', 'Resolved'),
  ];

  @override
  Widget build(BuildContext context) => _MockScreen(
    title: 'Recent damage reports',
    subtitle: 'A sample of reports sent to the GSU.',
    records: [
      for (final (id, title, location, status) in _reports)
        _MockRecord(
          leading: Icons.report_problem_outlined,
          title: title,
          subtitle: '$id · $location',
          status: status,
        ),
    ],
  );
}

class _WorkOrdersMock extends StatelessWidget {
  const _WorkOrdersMock({super.key});

  static const _orders = [
    ('WO-0084', 'Repair ceiling leak', 'Facilities team', 'In progress'),
    ('WO-0083', 'Replace corridor lights', 'Electrical team', 'Assigned'),
    ('WO-0082', 'Inspect classroom chairs', 'Carpentry team', 'Completed'),
  ];

  @override
  Widget build(BuildContext context) => _MockScreen(
    title: 'Work orders',
    subtitle: 'Sample assignments and their progress.',
    records: [
      for (final (id, title, owner, status) in _orders)
        _MockRecord(
          leading: Icons.handyman_outlined,
          title: title,
          subtitle: '$id · $owner',
          status: status,
        ),
    ],
  );
}

class _MockScreen extends StatelessWidget {
  const _MockScreen({
    required this.title,
    required this.subtitle,
    required this.records,
  });

  final String title;
  final String subtitle;
  final List<Widget> records;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        style: AppTypeScale.titleSmall.copyWith(color: BrandColors.ink900),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(subtitle, style: _small),
      const SizedBox(height: AppSpacing.md),
      Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.large,
          border: Border.all(color: BrandColors.line),
        ),
        child: Column(
          children: [
            for (var index = 0; index < records.length; index++) ...[
              if (index > 0) const Divider(),
              records[index],
            ],
          ],
        ),
      ),
    ],
  );
}

class _MockRecord extends StatelessWidget {
  const _MockRecord({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final IconData leading;
  final String title;
  final String subtitle;
  final String status;

  /// Each status's colours, all at least 4.5:1.
  (Color, Color) get _statusColors => switch (status) {
    'Under review' => (BrandColors.navy100, BrandColors.navy800),
    'In progress' => (BrandColors.gold100, BrandColors.gold900),
    'Assigned' => (BrandColors.indigo100, BrandColors.indigo900),
    'Resolved' || 'Completed' => (
      BrandColors.successContainer,
      BrandColors.onSuccessContainer,
    ),
    _ => (BrandColors.muted, BrandColors.ink700),
  };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _statusColors;
    final chip = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.large,
      ),
      child: Text(
        status,
        maxLines: 1,
        style: _small.copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypeScale.labelMedium.copyWith(color: BrandColors.ink900),
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _small,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Narrow: the status under the details, so neither is cut.
          final narrow = constraints.maxWidth < 380;
          return Row(
            crossAxisAlignment: narrow
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: BrandColors.navy50,
                  borderRadius: AppRadius.large,
                ),
                child: Icon(leading, size: 18, color: BrandColors.navy800),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [text, const SizedBox(height: 6), chip],
                      )
                    : text,
              ),
              if (!narrow) ...[const SizedBox(width: AppSpacing.sm), chip],
            ],
          );
        },
      ),
    );
  }
}
