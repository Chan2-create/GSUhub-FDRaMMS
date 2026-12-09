import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../features/dashboard/presentation/dashboard_layout.dart';
import 'dashboard_motion.dart';
import 'insights_panel.dart';
import 'team_rail.dart';

/// The parts of the command-center dashboard (2026-12-04), top to bottom.
/// Each of Edit dashboard's entries ([DashboardWidget]) lives in one;
/// moving an entry up or down orders it among the others in its area.
enum DashboardArea {
  /// The key numbers, on the page itself.
  metrics,

  /// What needs someone now: the queue (overdue, stuck, awaiting review).
  attention,

  /// Who is free, and what just happened.
  team,

  /// The latest reports filed in the period, and the period's log.
  recent,

  /// The period in charts: status, priority, category, building.
  insights,
}

/// Where each of Edit dashboard's entries sits on the page. The entries
/// and their saved order are unchanged; only their place is the page's.
extension DashboardWidgetArea on DashboardWidget {
  DashboardArea get area => switch (this) {
    DashboardWidget.summary => DashboardArea.metrics,
    DashboardWidget.overdue => DashboardArea.attention,
    DashboardWidget.workload || DashboardWidget.activity => DashboardArea.team,
    DashboardWidget.recentReports ||
    DashboardWidget.reportLog => DashboardArea.recent,
    DashboardWidget.statusBreakdown ||
    DashboardWidget.priority ||
    DashboardWidget.categories ||
    DashboardWidget.buildings => DashboardArea.insights,
  };
}

/// [visible] by area, each area's entries in the order given.
Map<DashboardArea, List<DashboardWidget>> groupByArea(
  List<DashboardWidget> visible,
) => {
  for (final area in DashboardArea.values)
    area: [
      for (final widget in visible)
        if (widget.area == area) widget,
    ],
};

/// Builds one entry at the [width] it is given (layout px).
typedef DashboardPartBuilder = Widget Function(
  DashboardWidget widget,
  double width,
);

/// How the page sits at its width: the grid's three shapes.
enum DashboardShape {
  /// One column: a narrow desktop window.
  single,

  /// 12 columns, every area across them; the rail's two parts share a
  /// row: 1024 and 1280 windows.
  columns,

  /// 12 columns, the queue in 8 and the rail in 4: 1920 windows.
  sideBySide;

  static DashboardShape of(double width) => width >= DashMetrics.sideBySideFrom
      ? sideBySide
      : width >= DashMetrics.columnsFrom
      ? columns
      : single;

  double get gutter =>
      this == single ? DashMetrics.gutterNarrow : DashMetrics.gutter;
}

/// The page under the header (2026-12-04): the key numbers, then the
/// queue with the team rail, then the latest reports, then insights, on
/// a 12-column grid with 24px gutters: four surfaces at most. Every row is aligned to its top:
/// a short part ends where its content does, it is never stretched to
/// match its neighbour.
class DashboardPageLayout extends StatelessWidget {
  const DashboardPageLayout({
    required this.visible,
    required this.builder,
    super.key,
  });

  /// The entries shown, in the administrator's order.
  final List<DashboardWidget> visible;

  final DashboardPartBuilder builder;

  /// Where the Report log is on the page, for Recent activity's link to
  /// it.
  static final GlobalKey reportLogAnchor = GlobalKey(debugLabel: 'report-log');

  /// Scrolls the page to the Report log.
  static Future<void> showReportLog(BuildContext context) async {
    final target = reportLogAnchor.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      duration: motionDuration(context, const Duration(milliseconds: 400)),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.min(constraints.maxWidth, DashMetrics.pageMaxWidth);
      final shape = DashboardShape.of(width);
      final gutter = shape.gutter;
      final areas = groupByArea(visible);

      /// The width of [span] of 12 columns.
      double columns(int span) =>
          (width - gutter * 11) / 12 * span + gutter * (span - 1);

      Widget stack(List<DashboardWidget> parts, double partWidth) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) SizedBox(height: gutter),
            if (parts[i] == DashboardWidget.reportLog)
              KeyedSubtree(
                key: reportLogAnchor,
                child: builder(parts[i], partWidth),
              )
            else
              builder(parts[i], partWidth),
          ],
        ],
      );

      final attention = areas[DashboardArea.attention]!;
      final team = areas[DashboardArea.team]!;
      final insights = areas[DashboardArea.insights]!;
      final sideBySide =
          shape == DashboardShape.sideBySide &&
          attention.isNotEmpty &&
          team.isNotEmpty;
      // The rail's halves share a row where it runs across the page.
      final hasLog = areas[DashboardArea.recent]!.contains(
        DashboardWidget.reportLog,
      );
      Widget rail() => TeamRail(
        parts: team,
        sideBySide: !sideBySide && shape != DashboardShape.single,
        onSeeLog: hasLog ? showReportLog : null,
      );

      final rows = <Widget>[
        if (areas[DashboardArea.metrics]!.isNotEmpty)
          stack(areas[DashboardArea.metrics]!, width),
        if (sideBySide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: stack(attention, columns(8))),
              SizedBox(width: gutter),
              Expanded(flex: 4, child: rail()),
            ],
          )
        else ...[
          if (attention.isNotEmpty) stack(attention, width),
          if (team.isNotEmpty) rail(),
        ],
        if (areas[DashboardArea.recent]!.isNotEmpty)
          stack(areas[DashboardArea.recent]!, width),
        if (insights.isNotEmpty) InsightsPanel(parts: insights),
      ];

      return Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) SizedBox(height: gutter),
                DashboardEnter(index: i, child: rows[i]),
              ],
            ],
          ),
        ),
      );
    },
  );
}
