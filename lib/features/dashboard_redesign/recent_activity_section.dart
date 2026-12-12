import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'dashboard_strings.dart';
import 'dashboard_widgets.dart';
import 'models.dart';

/// What happened to reports lately, newest first: who did what, to which
/// report, and when.
class RecentActivitySection extends StatelessWidget {
  const RecentActivitySection({
    required this.events,
    required this.now,
    super.key,
  });

  final List<ActivityEvent> events;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DashboardSection(
      title: DashboardStrings.activityTitle,
      child: events.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
              child: Text(
                DashboardStrings.activityEmpty,
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < events.length; i++) ...[
                  if (i > 0) const Divider(),
                  _EventRow(event: events[i], now: now),
                ],
              ],
            ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.now});

  final ActivityEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: DashboardMetrics.rowMinHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DashboardMetrics.rowPadding,
          vertical: 10,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialsAvatar(initials: initialsOf(event.actor)),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text.rich(
                  TextSpan(
                    style: text.bodyMedium,
                    children: [
                      TextSpan(text: event.actor, style: text.labelLarge),
                      TextSpan(
                        text: ' ${event.action} ',
                        style: text.bodyMedium?.copyWith(
                          color: DashboardColors.of(context).muted,
                        ),
                      ),
                      TextSpan(
                        text: event.reportId,
                        style: text.labelLarge?.tabular,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                DashboardStrings.when(event.at, now),
                style: text.bodySmall?.tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
