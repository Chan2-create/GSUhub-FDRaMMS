import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../analytics_summary.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// "Top reported issues this month": this calendar month's reports grouped
/// by kind of damage and building, busiest first.
///
/// Reports carry a free-text title that cannot be grouped reliably, so
/// "issue" is the damage category, the manuscript's own classification.
/// Restyled 2026-12-05 as the console's table.
class TopIssuesTable extends StatelessWidget {
  const TopIssuesTable({required this.issues, super.key});

  final List<TopIssue> issues;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Rank', width: 72 * _px),
    InventoryColumn('Damage type', flex: 26),
    InventoryColumn('Building', flex: 24),
    InventoryColumn('Reports', alignment: AlignmentDirectional.centerEnd),
    InventoryColumn(
      'Avg resolution',
      flex: 14,
      alignment: AlignmentDirectional.centerEnd,
    ),
    InventoryColumn('Vs last month', flex: 16),
  ];

  @override
  Widget build(BuildContext context) => InventoryTable(
    columns: _columns,
    minWidth: 720,
    children: issues.isEmpty
        ? const [
            InventoryTableState(
              icon: ShellIcons.inbox,
              message: 'No reports have been submitted this month yet.',
            ),
          ]
        : [
            for (final (i, issue) in issues.indexed)
              _row(rank: i + 1, issue: issue),
          ],
  );

  Widget _row({required int rank, required TopIssue issue}) {
    final average = issue.averageResolutionDays;
    final figures = DashText.body.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return InventoryTableRow(
      columns: _columns,
      cells: [
        Text(
          '#$rank',
          style: DashText.body.copyWith(
            fontWeight: FontWeight.w600,
            color: DashColors.toneInk(DashTone.ended),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Row(
          children: [
            _IssueIcon(category: issue.category),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                issue.category?.label ?? 'Unclassified',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        Text(
          issue.facilityName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashText.body,
        ),
        Text(
          '${issue.count}',
          style: figures.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          average == null
              ? '—'
              : '${average.toStringAsFixed(1)} day${average == 1 ? '' : 's'}',
          style: figures,
        ),
        _Trend(trend: issue.trend),
      ],
    );
  }
}

class _IssueIcon extends StatelessWidget {
  const _IssueIcon({required this.category});

  final DamageCategory? category;

  @override
  Widget build(BuildContext context) {
    final known = category;
    final ink = known == null
        ? DashColors.toneInk(DashTone.ended)
        : CategoryChip.colorsOf(known).foreground;
    return ExcludeSemantics(
      child: Container(
        width: 32 * _px,
        height: 32 * _px,
        decoration: BoxDecoration(
          color: known == null
              ? DashColors.track
              : CategoryChip.colorsOf(known).background,
          borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
        ),
        child: Icon(
          known == null ? Icons.help_outline : CategoryChip.iconOf(known),
          size: 16,
          color: ink,
        ),
      ),
    );
  }
}

/// More reports than last month is the bad news here.
class _Trend extends StatelessWidget {
  const _Trend({required this.trend});

  final IssueTrend trend;

  @override
  Widget build(BuildContext context) {
    final (icon, tone, label) = switch (trend) {
      IssueTrend.up => (ShellIcons.arrowUp, DashTone.danger, 'More'),
      IssueTrend.flat => (null, DashTone.ended, 'Same'),
      IssueTrend.down => (ShellIcons.arrowDown, DashTone.done, 'Fewer'),
    };
    final ink = DashColors.toneInk(tone);
    return Semantics(
      label: switch (trend) {
        IssueTrend.up => 'More than last month',
        IssueTrend.flat => 'Same as last month',
        IssueTrend.down => 'Fewer than last month',
      },
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ShellIcon(icon, size: 14, color: ink),
            const SizedBox(width: 4),
          ],
          Text(label, style: DashText.meta.copyWith(color: ink)),
        ],
      ),
    );
  }
}
