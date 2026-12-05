import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/table_names.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/audit_action.dart';
import '../../../core/enums/date_range_filter.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../analytics/presentation/widgets/analytics_desk_parts.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/accounts_providers.dart';
import '../data/models/audit_log_entry.dart';
import '../data/models/audit_page.dart';

/// How an action reads in the Audit Log.
String auditActionLabel(AuditAction action) => switch (action) {
  AuditAction.created => 'Created',
  AuditAction.updated => 'Updated',
  AuditAction.statusChanged => 'Status changed',
  AuditAction.assigned => 'Assigned',
  AuditAction.merged => 'Merged',
  AuditAction.deleted => 'Deleted',
};

/// How a record's kind reads in the Audit Log.
String auditRecordLabel(String entityType) => switch (entityType) {
  TableNames.damageReports => 'Report',
  TableNames.workOrders => 'Work order',
  TableNames.users => 'Account',
  TableNames.inventoryItems => 'Material',
  TableNames.materialRequests => 'Material request',
  TableNames.tools => 'Tool',
  TableNames.toolRequests || TableNames.toolLoans => 'Tool request',
  TableNames.facilities => 'Room',
  TableNames.assets => 'Equipment',
  _ =>
    entityType.isEmpty
        ? 'Record'
        : entityType[0].toUpperCase() +
              entityType.substring(1).replaceAll('_', ' '),
};

/// What the Audit Log is showing: the filters and the page. All of them
/// are applied by the database (2026-12-01), which returns one page and
/// how many entries match, so the whole trail is within reach however
/// long it grows.
class AuditLogView {
  const AuditLogView({
    this.range = DateRangeFilter.last30,
    this.action,
    this.actorId,
    this.search = '',
    this.page = 0,
  });

  final DateRangeFilter range;
  final AuditAction? action;
  final String? actorId;
  final String search;
  final int page;

  static const int pageSize = 25;

  /// What to ask the database for. The period starts at midnight, so the
  /// question stays the same all day rather than changing every time the
  /// page is drawn.
  AuditPageQuery query(DateTime now) {
    final start = range.startOf(now);
    return AuditPageQuery(
      action: action,
      actorId: actorId,
      from: start == null ? null : DateTime(start.year, start.month, start.day),
      search: search,
      offset: page * pageSize,
      limit: pageSize,
    );
  }

  /// Whether a filter beyond the period is set.
  bool get narrowed => action != null || actorId != null || search.isNotEmpty;

  AuditLogView copyWith({
    DateRangeFilter? range,
    Object? action = _keep,
    Object? actorId = _keep,
    String? search,
    int page = 0,
  }) => AuditLogView(
    range: range ?? this.range,
    action: identical(action, _keep) ? this.action : action as AuditAction?,
    actorId: identical(actorId, _keep) ? this.actorId : actorId as String?,
    search: search ?? this.search,
    page: page,
  );

  static const Object _keep = Object();
}

String _shownId(AuditLogEntry entry) => switch (entry.entityType) {
  TableNames.damageReports => DisplayId.report(entry.entityId),
  TableNames.workOrders => DisplayId.workOrder(entry.entityId),
  _ => entry.entityId,
};

class AuditLogViewController extends Notifier<AuditLogView> {
  @override
  AuditLogView build() => const AuditLogView();

  void setRange(DateRangeFilter range) => state = state.copyWith(range: range);
  void setAction(AuditAction? action) => state = state.copyWith(action: action);
  void setActor(String? actorId) => state = state.copyWith(actorId: actorId);
  void setSearch(String search) => state = state.copyWith(search: search);
  void setPage(int page) => state = state.copyWith(page: page);
}

final auditLogViewProvider =
    NotifierProvider<AuditLogViewController, AuditLogView>(
      AuditLogViewController.new,
    );

/// One page of the trail, newest first, live: read again as entries are
/// added (2026-12-01).
final auditLogPageProvider = StreamProvider.autoDispose
    .family<Result<AuditPage>, AuditPageQuery>(
      (ref, query) => ref.watch(auditLogRepositoryProvider).watchPage(query),
    );

/// The Audit Log (2026-12-01): who did what, to which record, and when,
/// from the audit trail every database function writes. Read-only: the
/// trail can be added to, never changed or deleted. For administrators
/// only, as the whole console is.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the period in the header, four key numbers as a strip, then one card
/// with the action pills, the person, the search and the trail, a day at
/// a time. The filters, the paging and the queries are unchanged.
class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: TooltipTheme(
      data: TooltipTheme.of(context).copyWith(
        textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The sections come in one after another on a desktop, as on
          // Damage Reports; on a phone, as they are.
          final animate = constraints.maxWidth >= Breakpoints.compact;
          Widget reveal(int index, Widget child) => animate
              ? ReportsDesktopReveal(staggerIndex: index, child: child)
              : child;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              reveal(0, const _Header()),
              const SizedBox(height: DashMetrics.gutter),
              reveal(1, const _Kpis()),
              const SizedBox(height: DashMetrics.gutter + 8 * _px),
              reveal(2, const _ActivityCard()),
            ],
          );
        },
      ),
    ),
  );
}

const double _px = 1 / ShellMetrics.consoleScale;

/// How an action is coloured: additions green, changes — a status move
/// among them — navy, merges neutral, removals red. Amber is for what
/// waits on someone (2026-12-05), and a log entry waits on no one.
DashTone _actionTone(AuditAction action) => switch (action) {
  AuditAction.created => DashTone.done,
  AuditAction.updated ||
  AuditAction.assigned ||
  AuditAction.statusChanged => DashTone.active,
  AuditAction.merged => DashTone.ended,
  AuditAction.deleted => DashTone.danger,
};

// --- header and key numbers -----------------------------------------------

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: ReportsDeskMetrics.sectionGap,
    runSpacing: ReportsDeskMetrics.toolbarGap * 2,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Audit Log', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'Who did what, to which record, and when. Read-only: the '
              'trail is only ever added to.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      AnalyticsSegmented<DateRangeFilter>(
        key: const ValueKey('audit-period'),
        semanticLabel: 'Audit Log period',
        value: ref.watch(auditLogViewProvider).range,
        onChanged: ref.read(auditLogViewProvider.notifier).setRange,
        options: [
          for (final option in DateRangeFilter.values)
            (option, analyticsRangeShort(option)),
        ],
      ),
    ],
  );
}

/// How much was recorded in the period, today, and how many of those were
/// assignments and deletions: each counted by the database (one row
/// asked for, and the total), and live as the trail grows.
class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(auditLogViewProvider);
    final controller = ref.read(auditLogViewProvider.notifier);
    final now = clock.now();
    final from = AuditLogView(range: view.range).query(now).from;
    final period = view.range.label.toLowerCase();

    AsyncValue<Result<AuditPage>> count({
      AuditAction? action,
      DateTime? since,
    }) => ref.watch(
      auditLogPageProvider(
        AuditPageQuery(limit: 1, action: action, from: since ?? from),
      ),
    );
    int? totalOf(AsyncValue<Result<AuditPage>> value) =>
        value.value?.fold((page) => page.total, (_) => null);
    bool loading(AsyncValue<Result<AuditPage>> value) =>
        value.isLoading && value.value == null;
    bool failed(AsyncValue<Result<AuditPage>> value) =>
        value.hasError || (value.value?.isFailure ?? false);

    final all = count();
    final today = count(since: DateTime(now.year, now.month, now.day));
    final assigned = count(action: AuditAction.assigned);
    final deleted = count(action: AuditAction.deleted);

    KpiTile tile(
      String label,
      AsyncValue<Result<AuditPage>> value, {
      required String definition,
      String? note,
      VoidCallback? onTap,
    }) => KpiTile(
      label: label,
      value: totalOf(value),
      definition: definition,
      footer: note == null ? null : KpiNote(note),
      onTap: onTap,
      isLoading: loading(value),
      hasError: failed(value),
    );

    final tiles = [
      tile(
        'Entries',
        all,
        definition: 'Everything recorded in the period, by anyone.',
        note: 'In the $period',
        onTap: () => controller.setAction(null),
      ),
      tile(
        'Today',
        today,
        definition: 'Entries recorded since midnight.',
        note: 'Since midnight',
      ),
      tile(
        'Assignments',
        assigned,
        definition: 'Work given to utility personnel in the period.',
        note: 'Show them',
        onTap: () => controller.setAction(AuditAction.assigned),
      ),
      tile(
        'Deletions',
        deleted,
        definition:
            'Records removed in the period. What was deleted keeps its '
            'entry here.',
        note: 'Show them',
        onTap: () => controller.setAction(AuditAction.deleted),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 1280 || width < 560) return KpiStrip(children: tiles);
        final cell = (width - DashMetrics.kpiPaddingX) / 2;
        return Wrap(
          spacing: DashMetrics.kpiPaddingX,
          runSpacing: DashMetrics.kpiPaddingY * 3,
          children: [
            for (final tile in tiles) SizedBox(width: cell, child: tile),
          ],
        );
      },
    );
  }
}

// --- the trail -------------------------------------------------------------

class _ActivityCard extends ConsumerStatefulWidget {
  const _ActivityCard();

  @override
  ConsumerState<_ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends ConsumerState<_ActivityCard> {
  late final TextEditingController _search = TextEditingController(
    text: ref.read(auditLogViewProvider).search,
  );

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Time', width: 104 * _px),
    InventoryColumn('Who', flex: 18),
    InventoryColumn('Action', width: 152 * _px),
    InventoryColumn('Record', flex: 24),
    InventoryColumn('What happened', flex: 36),
  ];

  static final DateFormat _time = DateFormat('h:mm a');
  static final DateFormat _day = DateFormat('EEEE, MMM d, y');
  static final DateFormat _full = DateFormat('MMM d, y · h:mm:ss a');

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The record's page, when it has one.
  static String? _pathOf(AuditLogEntry entry) => switch (entry.entityType) {
    TableNames.damageReports => RoutePaths.adminReportDetailFor(entry.entityId),
    TableNames.workOrders => RoutePaths.adminWorkOrderDetailFor(entry.entityId),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(auditLogViewProvider);
    final controller = ref.read(auditLogViewProvider.notifier);
    final pageValue = ref.watch(auditLogPageProvider(view.query(clock.now())));
    final loaded = pageValue.value?.fold((page) => page, (_) => null);
    final total = loaded?.total ?? 0;
    // Everyone with an account, and anyone on this page who no longer has
    // one: an entry keeps the name it was written under.
    final accounts =
        ref
            .watch(allAccountsProvider)
            .value
            ?.fold((list) => list, (_) => null) ??
        const <AppUser>[];
    final people = <String, String>{
      for (final person in accounts) person.id: person.fullName,
      for (final entry in loaded?.entries ?? const <AuditLogEntry>[])
        entry.actorId: entry.actorName,
      if (view.actorId case final id? when !accounts.any((p) => p.id == id))
        id: 'Selected person',
    };
    final sortedPeople = people.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    final period = view.range.label.toLowerCase();

    return DashboardCard(
      title: 'Activity',
      subtitle: loaded == null
          ? 'Newest first.'
          : '$total ${total == 1 ? 'entry' : 'entries'} in the $period'
                '${view.narrowed ? ' that match' : ''}, newest first.',
      contentPadding: EdgeInsets.zero,
      trailing: LayoutBuilder(
        builder: (context, constraints) => InventorySearchField(
          controller: _search,
          hint: 'Search what was done, or a record',
          width: math.min(ReportsDeskMetrics.searchWidth, constraints.maxWidth),
          onChanged: controller.setSearch,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            key: const ValueKey('audit-filter-strip'),
            padding: const EdgeInsets.fromLTRB(
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
            ),
            child: Wrap(
              spacing: DashMetrics.controlGap,
              runSpacing: DashMetrics.controlGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                InventoryFilterPill(
                  label: 'All actions',
                  selected: view.action == null,
                  onPressed: () => controller.setAction(null),
                ),
                for (final action in AuditAction.values)
                  InventoryFilterPill(
                    label: auditActionLabel(action),
                    selected: view.action == action,
                    tone: _actionTone(action),
                    onPressed: () => controller.setAction(
                      view.action == action ? null : action,
                    ),
                  ),
                _PersonMenu(
                  selected: view.actorId,
                  label: view.actorId == null
                      ? 'Everyone'
                      : people[view.actorId] ?? 'Selected person',
                  people: sortedPeople,
                  onSelected: controller.setActor,
                ),
              ],
            ),
          ),
          InventoryTable(
            columns: _columns,
            minWidth: 960,
            footer: total == 0
                ? null
                : InventoryPager(
                    page: view.page,
                    pageSize: AuditLogView.pageSize,
                    total: total,
                    noun: 'entry',
                    plural: 'entries',
                    onPage: controller.setPage,
                  ),
            children: _rows(context, pageValue, view, controller),
          ),
        ],
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    AsyncValue<Result<AuditPage>> value,
    AuditLogView view,
    AuditLogViewController controller,
  ) {
    final failure = switch (value) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    if (failure != null) {
      return [
        InventoryTableState(
          message: failure,
          icon: ShellIcons.cancelled,
          danger: true,
          action: OutlinedButton(
            onPressed: () => ref.invalidate(auditLogPageProvider),
            style: reportsDeskToolbarButtonStyle(),
            child: const Text('Try again'),
          ),
        ),
      ];
    }
    final entries = switch (value) {
      AsyncData(value: Success(:final value)) => value.entries,
      _ => null,
    };
    if (entries == null) return const [InventorySkeletonRows(count: 6)];
    if (entries.isEmpty) {
      return [
        InventoryTableState(
          icon: ShellIcons.audit,
          message: view.narrowed
              ? 'No activity matches these filters. Clear the action, '
                    'the person or the search to see more.'
              : 'No activity in this period. Choose a longer period.',
          action: view.narrowed
              ? TextButton(
                  onPressed: () {
                    _search.clear();
                    controller
                      ..setAction(null)
                      ..setActor(null)
                      ..setSearch('');
                  },
                  style: inventoryQuietButtonStyle(),
                  child: const Text('Clear filters'),
                )
              : null,
        ),
      ];
    }

    // A heading over each day's entries: the trail reads as a diary.
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    String dayLabel(DateTime day) {
      final difference = today.difference(day).inDays;
      return switch (difference) {
        0 => 'Today',
        1 => 'Yesterday',
        _ => _day.format(day),
      };
    }

    final rows = <Widget>[];
    DateTime? lastDay;
    for (final entry in entries) {
      final local = entry.timestamp.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (day != lastDay) {
        rows.add(_DayHeading(dayLabel(day)));
        lastDay = day;
      }
      rows.add(_row(context, entry, local));
    }
    return rows;
  }

  Widget _row(BuildContext context, AuditLogEntry entry, DateTime local) {
    final path = _pathOf(entry);
    final record = '${auditRecordLabel(entry.entityType)} ${_shownId(entry)}';
    final muted = DashColors.toneInk(DashTone.ended);
    return InventoryTableRow(
      columns: _columns,
      onTap: path == null ? null : () => context.go(path),
      cells: [
        Tooltip(
          message: _full.format(local),
          waitDuration: const Duration(milliseconds: 500),
          child: Text(
            _time.format(local),
            style: DashText.body.copyWith(
              color: muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Row(
          children: [
            InventoryAvatarDot(name: entry.actorName),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                entry.actorName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashText.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        ToneChip(
          label: auditActionLabel(entry.action),
          tone: _actionTone(entry.action),
        ),
        if (path == null)
          Text(
            record,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.body,
          )
        else
          Tooltip(
            message: 'Open $record',
            waitDuration: const Duration(milliseconds: 500),
            child: TextButton(
              onPressed: () => context.go(path),
              style: inventoryQuietButtonStyle().copyWith(
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      record,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  ShellIcon(
                    ShellIcons.arrowRight,
                    size: 14,
                    color: DashColors.focusRing,
                  ),
                ],
              ),
            ),
          ),
        Tooltip(
          message: entry.description,
          waitDuration: const Duration(milliseconds: 700),
          child: Text(
            entry.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: DashText.body,
          ),
        ),
      ],
    );
  }
}

/// "Today", "Yesterday", "Thursday, Dec 3, 2026": over a day's entries.
class _DayHeading extends StatelessWidget {
  const _DayHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(
        DashMetrics.cardPadding,
        14 * _px,
        DashMetrics.cardPadding,
        6 * _px,
      ),
      decoration: BoxDecoration(
        color: DashColors.surface,
        border: Border(bottom: BorderSide(color: ReportsDeskColors.divider)),
      ),
      child: Text(
        label,
        style: DashText.caption.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Whose entries to show: "Person: Everyone", the people in the console's
/// popover, the chosen one ticked.
class _PersonMenu extends StatelessWidget {
  const _PersonMenu({
    required this.selected,
    required this.label,
    required this.people,
    required this.onSelected,
  });

  final String? selected;
  final String label;
  final List<MapEntry<String, String>> people;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget option(String? id, String name) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      trailingIcon: selected == id
          ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
          : const SizedBox(width: 16),
      onPressed: () => onSelected(id),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 180, maxWidth: 280),
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );

    return MenuAnchor(
      style: barPopoverStyle(),
      alignmentOffset: const Offset(0, 4),
      // The menu scrolls itself when the people outnumber the screen.
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option(null, 'Everyone'),
              for (final MapEntry(key: id, value: name) in people)
                option(id, name),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'Show one person’s entries',
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(selected: selected != null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShellIcon(
                ShellIcons.user,
                size: 16,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  'Person: $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              ShellIcon(
                ShellIcons.chevronDown,
                size: 14,
                color: DashColors.toneInk(DashTone.ended),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
