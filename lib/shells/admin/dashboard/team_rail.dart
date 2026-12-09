import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/enums/audit_action.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/widgets/person_avatar.dart';
import '../../../features/audit/data/models/audit_log_entry.dart';
import '../../../features/dashboard/presentation/dashboard_layout.dart';
import '../../../features/dashboard/presentation/dashboard_providers.dart';
import '../../../features/work_orders/presentation/widgets/personnel_assignment.dart'
    show AssignmentAvailability;
import 'dashboard_async.dart';
import 'dashboard_card.dart';
import 'status_chip.dart';

/// "Team" (2026-12-04): who can take the next job and what just happened,
/// in one surface. Its two halves are Edit dashboard's "Utility personnel
/// workload" and "Recent activity"; either can be hidden. Beside the queue
/// the halves stack; across the page they share a row. Nothing here opens
/// anything but View all and, under the activity, the link to the Report
/// log, so nothing else reacts to the pointer.
///
/// Recent activity is the latest few entries of the Report log further
/// down; it ends with a link there rather than repeating it (2026-12-10).
class TeamRail extends ConsumerWidget {
  const TeamRail({
    required this.parts,
    required this.sideBySide,
    this.onSeeLog,
    super.key,
  });

  static const Key seeLogKey = ValueKey('recent-activity-see-log');

  /// Scrolls to the Report log; null when it is hidden.
  final Future<void> Function(BuildContext context)? onSeeLog;

  /// The halves shown, in the administrator's order.
  final List<DashboardWidget> parts;

  /// The halves in one row rather than one under the other.
  final bool sideBySide;

  /// The most people listed; the Personnel page has everyone.
  static const int shown = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workload = parts.contains(DashboardWidget.workload);
    final halves = <Widget>[
      for (final part in parts)
        if (part == DashboardWidget.workload)
          const _Workload()
        else if (part == DashboardWidget.activity)
          _Activity(titled: workload, onSeeLog: onSeeLog),
    ];

    final Widget body;
    if (halves.length == 2 && sideBySide) {
      body = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: halves[0]),
            VerticalDivider(width: 1, thickness: 1, color: DashColors.divider),
            Expanded(child: halves[1]),
          ],
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < halves.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: DashColors.divider),
            halves[i],
          ],
        ],
      );
    }

    return DashboardCard(
      title: workload ? 'Team' : 'Recent activity',
      contentPadding: EdgeInsets.zero,
      trailing: workload
          ? DashboardCardAction(
              label: 'View all',
              onPressed: () => context.go(RoutePaths.adminPersonnel),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.only(top: DashMetrics.controlGap),
        child: body,
      ),
    );
  }
}

/// Each utility person, the freest first: availability, what they hold
/// now, and what they finished in the period.
class _Workload extends ConsumerWidget {
  const _Workload();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      DashboardAsync<List<StaffLoad>>(
        value: ref.watch(staffWorkloadProvider),
        onRetry: () => refreshDashboard(ref),
        isEmpty: (list) => list.isEmpty,
        emptyMessage:
            'No active utility personnel. Approve their accounts in User '
            'Accounts.',
        data: (list) => Padding(
          padding: const EdgeInsets.only(bottom: DashMetrics.controlGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final load in list.take(TeamRail.shown))
                _PersonLine(load: load),
            ],
          ),
        ),
      );
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({required this.load});

  final StaffLoad load;

  static DashTone _tone(AssignmentAvailability availability) =>
      switch (availability) {
        AssignmentAvailability.available => DashTone.done,
        AssignmentAvailability.busy => DashTone.active,
        AssignmentAvailability.onLeave ||
        AssignmentAvailability.inactive => DashTone.ended,
      };

  @override
  Widget build(BuildContext context) {
    final held = load.held.length;
    final availability = load.availability;
    final specialization = load.person.specialization?.assignedPersonnelLabel;
    return Semantics(
      container: true,
      label:
          '${load.person.fullName}: ${availability.label}, '
          '$held open work order${held == 1 ? '' : 's'}, '
          '${load.completedInPeriod} done in the period',
      excludeSemantics: true,
      child: SizedBox(
        height: DashMetrics.tableRow,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DashMetrics.cardPadding,
          ),
          child: Row(
            children: [
              PersonAvatar(fullName: load.person.fullName, size: 32),
              const SizedBox(width: DashMetrics.controlPadding),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      load.person.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.body.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      [
                        ?specialization,
                        '${load.completedInPeriod} done in the period',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DashMetrics.controlGap),
              Tooltip(
                message: '$held open work order${held == 1 ? '' : 's'} now',
                child: Text(
                  '$held open',
                  style: DashText.meta.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: DashMetrics.controlGap),
              ToneChip(label: availability.label, tone: _tone(availability)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The latest few changes recorded in the audit log, newest first.
class _Activity extends ConsumerWidget {
  const _Activity({required this.titled, this.onSeeLog});

  final Future<void> Function(BuildContext context)? onSeeLog;

  /// Whether it carries its own heading: under the team, yes; alone, the
  /// surface's title says it.
  final bool titled;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (titled)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DashMetrics.cardPadding,
            DashMetrics.bodyGap,
            DashMetrics.cardPadding,
            DashMetrics.headerGap,
          ),
          child: Semantics(
            header: true,
            child: Text(
              'Recent activity',
              style: DashText.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      DashboardAsync<List<AuditLogEntry>>(
        value: ref.watch(recentActivityProvider),
        onRetry: () => refreshDashboard(ref),
        isEmpty: (entries) => entries.isEmpty,
        emptyMessage:
            'No recorded activity yet. Actions on reports and work orders '
            'show here.',
        data: (entries) => Padding(
          padding: const EdgeInsets.only(bottom: DashMetrics.controlGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in entries) _ActivityLine(entry),
              if (onSeeLog != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DashMetrics.cardPadding - 8,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      key: TeamRail.seeLogKey,
                      onPressed: () => onSeeLog!(context),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        textStyle: DashText.button,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('See all in the Report log'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _ActivityLine extends StatelessWidget {
  const _ActivityLine(this.entry);

  final AuditLogEntry entry;

  /// The page's own words for each kind of change, in sentence case.
  static String _title(AuditAction action) => switch (action) {
    AuditAction.created => 'Record created',
    AuditAction.statusChanged => 'Status updated',
    AuditAction.assigned => 'Work assigned',
    AuditAction.merged => 'Reports merged',
    AuditAction.updated => 'Record updated',
    AuditAction.deleted => 'Record removed',
  };

  /// "just now", "4 min ago", "2 h ago", "3 days ago".
  static String _ago(DateTime at) {
    final elapsed = clock.now().toUtc().difference(at.toUtc());
    if (elapsed.inMinutes < 1) return 'just now';
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
    if (elapsed.inHours < 24) return '${elapsed.inHours} h ago';
    final days = elapsed.inDays;
    return '$days day${days == 1 ? '' : 's'} ago';
  }

  @override
  Widget build(BuildContext context) {
    final title = _title(entry.action);
    final ago = _ago(entry.timestamp);
    return Semantics(
      container: true,
      label: '$title, $ago. ${entry.description}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DashMetrics.cardPadding,
          vertical: DashMetrics.controlGap,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: DashMetrics.statusDot - 2,
                height: DashMetrics.statusDot - 2,
                decoration: BoxDecoration(
                  color: DashColors.toneDot(DashTone.active),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: DashMetrics.controlPadding),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DashText.body.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: DashMetrics.controlGap),
                      Text(ago, style: DashText.caption),
                    ],
                  ),
                  Text(
                    entry.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DashText.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
