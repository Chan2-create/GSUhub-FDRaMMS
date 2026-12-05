import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dashboard_tokens.dart';
import '../analytics_summary.dart';
import 'analytics_desk_parts.dart';

/// "Reports by building": the busiest locations as horizontal bars, each
/// scaled against the busiest, in the Dashboard's look (2026-12-05).
class BuildingBars extends StatelessWidget {
  const BuildingBars({required this.buildings, super.key});

  final List<BuildingCount> buildings;

  @override
  Widget build(BuildContext context) {
    final peak = buildings.isEmpty ? 0 : buildings.first.count;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, building) in buildings.indexed) ...[
          if (i > 0) const SizedBox(height: DashMetrics.bodyGap),
          AnalyticsBarRow(
            label: building.facilityName,
            value: '${building.count}',
            semanticLabel:
                '${building.facilityName}: ${building.count} '
                'report${building.count == 1 ? '' : 's'}',
            fraction: peak == 0 ? 0 : building.count / peak,
          ),
        ],
      ],
    );
  }
}
