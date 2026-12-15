import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/table_names.dart';
import '../../../../core/enums/audit_action.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shells/admin/dashboard/dashboard_async.dart';
import '../../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../../shells/admin/dashboard/dashboard_row.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../audit/data/models/audit_log_entry.dart';
import '../../../audit/presentation/audit_log_screen.dart'
    show auditActionLabel, auditRecordLabel;
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart'
    show InventoryFilterPill;
import '../dashboard_period.dart';
import '../dashboard_providers.dart';
import '../dashboard_screen.dart' show openReports;

/// Which records the Report log shows.
enum ReportLogFilter {
  all('All'),
  reports('Damage reports'),
  workOrders('Work orders');

  const ReportLogFilter(this.label);

  final String label;

  bool shows(AuditLogEntry entry) => switch (this) {
    all => true,
    reports => entry.entityType == TableNames.damageReports,
    workOrders => entry.entityType == TableNames.workOrders,
  };
}

/// The Report log (2026-12-10, the GSU Administrator's request): for the
/// dashboard's period — a day, week, month, quarter, year or custom range,
/// the current one or any before it — how many reports were submitted,
/// how many reviews began and how much work was completed, then every
/// recorded step on a report or a work order, newest first, each opening
/// its record.
///
/// It answers "what was submitted today", "what was reviewed last week",
/// "how many were completed last month" and "what maintenance was done
/// last quarter or this year" from the audit log, which keeps every past
/// period.
class ReportLogCard extends ConsumerStatefulWidget {
  const ReportLogCard({super.key});

  /// Entries shown at first, and added by Show more.
  static const int pageSize = 15;

  static const Key showMoreKey = ValueKey('report-log-show-more');

  @override
  ConsumerState<ReportLogCard> createState() => _ReportLogCardState();
}

class _ReportLogCardState extends ConsumerState<ReportLogCard> {
  ReportLogFilter _filter = ReportLogFilter.all;
  int _shown = ReportLogCard.pageSize;

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(dashboardPeriodProvider);
    // A new period starts at the top of its log.
    ref.listen(dashboardPeriodProvider, (_, _) {
      setState(() => _shown = ReportLogCard.pageSize);
    });
    final now = dashboardNow();
    final summary = ref.watch(reportLogSummaryProvider);
    final value = ref.watch(reportLogEntriesProvider);
    final log = value.value?.fold((log) => log, (_) => null);

    return DashboardCard(
      title: 'Report log',
      subtitle:
          '${period.describe(now)}: what was submitted, reviewed and '
          'completed, newest first.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Summary(
            summary: summary.value?.fold((data) => data, (_) => null),
            loading: summary.isLoading,
            onSubmitted: () => openReports(context, ref, const {}),
          ),
          const SizedBox(height: DashMetrics.bodyGap),
          Wrap(
            spacing: DashMetrics.controlGap,
            runSpacing: DashMetrics.controlGap,
            children: [
              for (final filter in ReportLogFilter.values)
                InventoryFilterPill(
                  key: ValueKey('report-log-filter-${filter.name}'),
                  label: filter.label,
                  count: log?.entries.where(filter.shows).length,
                  selected: _filter == filter,
                  onPressed: () => setState(() {
                    _filter = filter;
                    _shown = ReportLogCard.pageSize;
                  }),
                ),
            ],
          ),
          const SizedBox(height: DashMetrics.bodyGap),
          if (value.isLoading && log == null)
            Skeleton.lines(lines: 5)
          else if (log == null)
            DashboardInlineError(
              message: failureOf(value),
              onRetry: () => refreshDashboard(ref),
            )
          else
            ..._entries(context, log, period, now),
        ],
      ),
    );
  }

  List<Widget> _entries(
    BuildContext context,
    ReportLog log,
    DashboardPeriod period,
    DateTime now,
  ) {
    final entries = log.entries.where(_filter.shows).toList(growable: false);
    if (entries.isEmpty) {
      return [
        DashboardNote(
          _filter == ReportLogFilter.all
              ? 'Nothing was recorded on reports or work orders in this '
                    'period. Step back with ‹ to see an earlier one.'
              : 'No ${_filter.label.toLowerCase()} entries in this period.',
        ),
      ];
    }
    final time = DateFormat('h:mm a');
    final spoken = DateFormat('MMM d, y, h:mm a');
    // A day names its own entries; longer periods get a heading for each
    // day rather than the date on every line (2026-12-10).
    final headed = period.range != DashboardRange.daily;
    final left = entries.length - _shown;
    // A plain loop, never `day != (day = …)` inside the list: the web
    // compiler handed dayHeading something other than the date, every
    // period but Daily went grey on the console, and the VM-run tests
    // never saw it (2026-12-10).
    final rows = <Widget>[];
    DateTime? day;
    for (final entry in entries.take(_shown)) {
      final entryDay = _dayOf(entry);
      if (headed && entryDay != day) {
        rows.add(
          _DayHeading(
            label: dayHeading(entryDay, now),
            first: entry == entries.first,
          ),
        );
      }
      day = entryDay;
      rows.add(
        _LogRow(
          entry: entry,
          time: time.format(entry.timestamp.toLocal()),
          spokenTime: spoken.format(entry.timestamp.toLocal()),
        ),
      );
    }
    return [
      ...rows,
      if (left > 0)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: ReportLogCard.showMoreKey,
            onPressed: () => setState(() => _shown += ReportLogCard.pageSize),
            child: Text(
              'Show more (${left > ReportLogCard.pageSize ? ReportLogCard.pageSize : left} of $left)',
            ),
          ),
        ),
      if (log.truncated)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Only the latest ${ReportLog.reportLogLimit} entries of this '
            'period are listed. Choose a shorter period, or open the Audit '
            'Log, for the rest.',
            style: DashText.caption,
          ),
        ),
    ];
  }
}

DateTime _dayOf(AuditLogEntry entry) {
  final at = entry.timestamp.toLocal();
  return DateTime(at.year, at.month, at.day);
}

/// "Today", "Yesterday", "Tuesday, Dec 8", "Monday, Dec 29, 2025": the
/// heading over [day]'s entries, as seen on [now].
String dayHeading(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) return 'Today';
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return 'Yesterday';
  }
  return DateFormat(day.year == today.year ? 'EEEE, MMM d' : 'EEEE, MMM d, y')
      .format(day);
}

/// The day over its entries.
class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.label, required this.first});

  final String label;

  /// The first heading, which needs no room above it.
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(4, first ? 0 : DashMetrics.bodyGap, 4, 4),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: DashText.meta.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Submitted, Review started, Work completed: the period in three numbers.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.summary,
    required this.loading,
    required this.onSubmitted,
  });

  final ReportLogSummary? summary;
  final bool loading;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final data = summary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _ReportLogLayout.narrow;
        final stats = _stats(data, compact);
        if (!compact) {
          return Wrap(
            spacing: DashMetrics.controlGap * 2,
            runSpacing: DashMetrics.controlGap,
            children: stats,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) const SizedBox(width: DashMetrics.controlGap),
                Expanded(child: stats[i]),
              ],
            ],
          ),
        );
      },
    );
  }

  List<Widget> _stats(ReportLogSummary? data, bool compact) => [
    _Stat(
      key: const ValueKey('report-log-submitted'),
      label: 'Submitted',
      value: data?.submitted,
      loading: loading,
      compact: compact,
      help:
          'Reports filed in the period, whatever has happened to them '
          'since. Opens them on Work Order Reports.',
      onTap: onSubmitted,
    ),
    _Stat(
      key: const ValueKey('report-log-reviewed'),
      label: 'Review started',
      value: data?.reviewed,
      loading: loading,
      compact: compact,
      help:
          'Reports an administrator began reviewing in the period, '
          'whenever they were filed.',
    ),
    _Stat(
      key: const ValueKey('report-log-completed'),
      label: 'Work completed',
      shortLabel: 'Work done',
      value: data?.workCompleted,
      note: data == null || data.workCompleted == 0
          ? null
          : 'for ${data.reportsCompleted} '
                'report${data.reportsCompleted == 1 ? '' : 's'}',
      loading: loading,
      compact: compact,
      help:
          'Work orders whose maintenance was completed in the period, '
          'and how many reports they covered.',
    ),
  ];
}

/// Below this width the log stacks its rows and squeezes its summary into
/// one line, so a phone does not cut them off.
abstract final class _ReportLogLayout {
  static const double narrow = 520;
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.loading,
    required this.help,
    this.note,
    this.onTap,
    this.compact = false,
    this.shortLabel,
    super.key,
  });

  final String label;
  final int? value;
  final bool loading;
  final String help;
  final String? note;
  final VoidCallback? onTap;
  final bool compact;

  /// Shown instead of [label] when [compact], for a label too long to fit.
  final String? shortLabel;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: BoxConstraints(minWidth: compact ? 0 : 150),
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: DashColors.track,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            compact ? shortLabel ?? label : label,
            maxLines: compact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.meta,
          ),
          const SizedBox(height: 2),
          Text(
            loading && value == null ? '…' : '${value ?? '—'}',
            style: DashText.sectionTitle.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (note != null)
            Text(
              note!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.caption,
            ),
        ],
      ),
    );
    return Tooltip(
      message: help,
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        button: onTap != null,
        onTap: onTap,
        label:
            '$label: ${value ?? 'not known'}${note == null ? '' : ', $note'}',
        excludeSemantics: true,
        child: onTap == null
            ? body
            : Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(
                    DashMetrics.controlRadius + 2,
                  ),
                  child: body,
                ),
              ),
      ),
    );
  }
}

/// One entry: when, what was done and by whom, on which record. Opens the
/// record.
class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.entry,
    required this.time,
    required this.spokenTime,
  });

  final AuditLogEntry entry;

  /// The time shown, under its day's heading.
  final String time;

  /// The date and time a screen reader says, which the heading does not.
  final String spokenTime;

  String get _record {
    final id = switch (entry.entityType) {
      TableNames.damageReports => DisplayId.report(entry.entityId),
      TableNames.workOrders => DisplayId.workOrder(entry.entityId),
      _ => entry.entityId,
    };
    return '${auditRecordLabel(entry.entityType)} $id';
  }

  String get _path => entry.entityType == TableNames.workOrders
      ? RoutePaths.adminWorkOrderDetailFor(entry.entityId)
      : RoutePaths.adminReportDetailFor(entry.entityId);

  static DashTone _tone(AuditAction action) => switch (action) {
    AuditAction.created => DashTone.done,
    AuditAction.merged => DashTone.ended,
    AuditAction.deleted => DashTone.danger,
    _ => DashTone.active,
  };

  @override
  Widget build(BuildContext context) {
    final timeText = Text(
      time,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashText.caption.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final chip = ToneChip(
      label: auditActionLabel(entry.action),
      tone: _tone(entry.action),
    );
    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          entry.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: DashText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          '$_record · ${entry.actorName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashText.caption,
        ),
      ],
    );
    return Semantics(
      button: true,
      label:
          '$spokenTime. ${entry.description}. ${entry.actorName}. Opens $_record.',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.go(_path),
          borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < _ReportLogLayout.narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: timeText),
                          const SizedBox(width: 8),
                          chip,
                        ],
                      ),
                      const SizedBox(height: 4),
                      what,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 84, child: timeText),
                    Expanded(child: what),
                    const SizedBox(width: 8),
                    chip,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
