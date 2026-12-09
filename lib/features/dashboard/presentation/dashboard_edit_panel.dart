import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/dashboard_page_layout.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../preferences/data/models/admin_preferences.dart';
import 'dashboard_layout.dart';

/// Edit dashboard (2026-12-02; grouped by the page's areas 2026-12-04):
/// each part shown or hidden, the parts of Team and the Insights tabs put
/// in order with Up and Down (the keyboard's way to reorder), and Reset
/// to default. Every change is saved with the administrator's account at
/// once, so the arrangement follows them to another computer.
///
/// Each part keeps its place on the page; only inside Team and Insights
/// does order show, so only there are there Up and Down.
class DashboardEditPanel extends ConsumerWidget {
  const DashboardEditPanel({super.key});

  /// What each entry is called here: the page's own name for it.
  static String nameOf(DashboardWidget widget) => switch (widget) {
    DashboardWidget.summary => 'Key numbers',
    DashboardWidget.overdue => 'Needs attention',
    DashboardWidget.workload => 'Utility personnel',
    DashboardWidget.activity => 'Recent activity',
    DashboardWidget.recentReports => 'Recently filed',
    DashboardWidget.statusBreakdown => 'Status',
    DashboardWidget.categories => 'Category',
    DashboardWidget.buildings => 'Building',
    DashboardWidget.priority => 'Priority',
    DashboardWidget.reportLog => 'Report log',
  };

  static String _whatOf(DashboardWidget widget) => switch (widget) {
    DashboardWidget.summary => 'Total reports, Needs review and Stuck reports',
    DashboardWidget.overdue =>
      'Overdue work, stuck reports and reports waiting for review',
    DashboardWidget.workload => 'Who is available, and what each one holds',
    DashboardWidget.activity => 'The latest changes from the audit log',
    DashboardWidget.recentReports => 'The five latest reports in the period',
    DashboardWidget.statusBreakdown =>
      'Reports by status, and those not counted',
    DashboardWidget.categories => 'Reports by category',
    DashboardWidget.buildings => 'Open reports by building',
    DashboardWidget.priority => 'Reports by priority, confirmed or not',
    DashboardWidget.reportLog =>
      'What was submitted, reviewed and completed in the period, entry by '
          'entry',
  };

  static String? _groupOf(DashboardArea area) => switch (area) {
    DashboardArea.team => 'Team',
    DashboardArea.insights => 'Insights tabs, in this order',
    _ => null,
  };

  /// From this width (layout px) Insights' tabs sit in a second column.
  static const double _twoColumnsFrom = 880;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(dashboardLayoutProvider);

    Future<void> save(DashboardLayout next) async {
      final result = await ref
          .read(adminPreferencesRepositoryProvider)
          .setPreference(
            AdminPreferences.dashboardLayoutKey,
            next.toPreference(),
          );
      if (result case Error(:final failure) when context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }

    final order = layout.order;

    /// [widget] moved past the next entry of its area, before (−1) or
    /// after (+1); null at the area's end.
    VoidCallback? mover(DashboardWidget widget, int by) {
      final same = [
        for (final w in order)
          if (w.area == widget.area) w,
      ];
      final j = same.indexOf(widget) + by;
      if (j < 0 || j >= same.length) return null;
      final places = order.indexOf(same[j]) - order.indexOf(widget);
      return () => save(layout.move(widget, places));
    }

    Widget area(DashboardArea area) {
      final entries = [
        for (final w in order)
          if (w.area == area) w,
      ];
      final group = _groupOf(area);
      final movable = entries.length > 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (group != null)
            Padding(
              padding: const EdgeInsets.only(
                top: DashMetrics.controlGap,
                bottom: DashMetrics.headerGap,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  group,
                  style: DashText.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          for (final widget in entries)
            _Entry(
              key: ValueKey('dashboard-edit-${widget.name}'),
              name: nameOf(widget),
              what: _whatOf(widget),
              shown: !layout.hidden.contains(widget),
              onToggle: () => save(layout.toggle(widget)),
              movable: movable,
              onUp: mover(widget, -1),
              onDown: mover(widget, 1),
            ),
        ],
      );
    }

    Widget column(List<DashboardArea> areas) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < areas.length; i++) ...[
          if (i > 0)
            Divider(height: 1, thickness: 1, color: DashColors.divider),
          area(areas[i]),
        ],
      ],
    );

    const page = [
      DashboardArea.metrics,
      DashboardArea.attention,
      DashboardArea.team,
      DashboardArea.recent,
    ];

    return DashboardCard(
      title: 'Edit dashboard',
      subtitle:
          'Choose what the page shows, and the order inside Team and '
          'Insights. Saved with your account, on any computer.',
      trailing: OutlinedButton(
        onPressed: layout.isStandard
            ? null
            : () => save(DashboardLayout.standard),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, DashMetrics.control),
          padding: const EdgeInsets.symmetric(
            horizontal: DashMetrics.controlPadding,
          ),
          textStyle: DashText.button,
          side: BorderSide(color: DashColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
          ),
        ),
        child: const Text('Reset to default'),
      ),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= _twoColumnsFrom
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: column(page)),
                  const SizedBox(width: DashMetrics.gutter),
                  Expanded(child: column(const [DashboardArea.insights])),
                ],
              )
            : column(const [...page, DashboardArea.insights]),
      ),
    );
  }
}

/// One entry: shown or not, its name and what it holds, and, inside Team
/// and Insights, Up and Down.
class _Entry extends StatelessWidget {
  const _Entry({
    required this.name,
    required this.what,
    required this.shown,
    required this.onToggle,
    required this.movable,
    required this.onUp,
    required this.onDown,
    super.key,
  });

  final String name;
  final String what;
  final bool shown;
  final VoidCallback onToggle;
  final bool movable;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    Widget move(String direction, String icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: 'Move $name $direction',
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          icon: ShellIcon(
            icon,
            size: DashMetrics.controlIcon,
            color: onPressed == null
                ? AppColors.textFaint
                : AppColors.textSecondary,
          ),
        );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: DashMetrics.tableRow),
      child: Row(
        children: [
          Checkbox(
            value: shown,
            onChanged: (_) => onToggle(),
            semanticLabel: 'Show $name',
          ),
          const SizedBox(width: DashMetrics.headerGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: DashText.body.copyWith(
                    fontWeight: FontWeight.w500,
                    color: shown ? null : AppColors.textMuted,
                  ),
                ),
                Text(what, style: DashText.caption),
              ],
            ),
          ),
          if (movable) ...[
            move('up', ShellIcons.arrowUp, onUp),
            move('down', ShellIcons.arrowDown, onDown),
          ],
        ],
      ),
    );
  }
}
