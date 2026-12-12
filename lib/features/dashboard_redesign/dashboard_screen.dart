import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dashboard_strings.dart';
import 'insights_section.dart';
import 'mock_data.dart';
import 'needs_attention_section.dart';
import 'recent_activity_section.dart';
import 'recently_filed_section.dart';
import 'team_section.dart';

/// The dashboard redesign (2026-12-12), frontend only, on [MockData].
///
/// 1100px and wider: two columns. Needs attention, Recently filed and
/// Insights on the left (three fifths), the Team and Recent activity on
/// the right. 700 to 1100px: every section full width, one above the
/// next. Narrower: the same, with tables as two-line lists. The content is
/// never wider than 1280px, centred.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final padding = width < DashboardBreakpoints.compact ? 16.0 : 24.0;
          return SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: DashboardBreakpoints.maxContent,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _PageHeader(),
                    const SizedBox(height: 20),
                    if (width >= DashboardBreakpoints.wide)
                      const _TwoColumns()
                    else
                      const _Stacked(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _PageHeader extends StatelessWidget {
  const _PageHeader();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 4,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DashboardStrings.pageTitle, style: text.headlineSmall),
            const SizedBox(height: 2),
            Text(DashboardStrings.pageSubtitle, style: text.bodySmall),
          ],
        ),
        Text(
          DashboardStrings.asOf(MockData.now),
          style: text.bodySmall?.tabular,
        ),
      ],
    );
  }
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 3,
        child: _SectionColumn(
          children: [
            NeedsAttentionSection(
              reports: MockData.needsAttention,
              now: MockData.now,
              onOpen: (_) {},
            ),
            RecentlyFiledSection(
              reports: MockData.recentlyFiled,
              onOpen: (_) {},
            ),
            const InsightsSection(
              breakdowns: MockData.insights,
              excluded: MockData.excludedFromInsights,
            ),
          ],
        ),
      ),
      const SizedBox(width: DashboardMetrics.columnGap),
      Expanded(
        flex: 2,
        child: _SectionColumn(
          children: [
            TeamSection(members: MockData.team, onOpen: (_) {}),
            RecentActivitySection(events: MockData.activity, now: MockData.now),
          ],
        ),
      ),
    ],
  );
}

class _Stacked extends StatelessWidget {
  const _Stacked();

  @override
  Widget build(BuildContext context) => _SectionColumn(
    children: [
      NeedsAttentionSection(
        reports: MockData.needsAttention,
        now: MockData.now,
        onOpen: (_) {},
      ),
      const InsightsSection(
        breakdowns: MockData.insights,
        excluded: MockData.excludedFromInsights,
      ),
      TeamSection(members: MockData.team, onOpen: (_) {}),
      RecentlyFiledSection(reports: MockData.recentlyFiled, onOpen: (_) {}),
      RecentActivitySection(events: MockData.activity, now: MockData.now),
    ],
  );
}

/// Sections one above the next, evenly apart.
class _SectionColumn extends StatelessWidget {
  const _SectionColumn({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: DashboardMetrics.sectionGap),
        children[i],
      ],
    ],
  );
}
