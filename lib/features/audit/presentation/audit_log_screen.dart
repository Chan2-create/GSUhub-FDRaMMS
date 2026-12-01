import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/table_names.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/audit_action.dart';
import '../../../core/enums/date_range_filter.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/filter_select.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/table_pagination.dart';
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
class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(
            title: 'Audit Log',
            subtitle:
                'Who did what, to which record, and when. Read-only: the '
                'trail is only ever added to.',
          ),
          const SizedBox(height: PageHeader.gapBelow),
          SectionCard(
            title: 'Activity',
            contentPadding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterSelect<DateRangeFilter>(
                        placeholder: 'Period',
                        value: view.range,
                        onChanged: (range) => controller.setRange(
                          range ?? DateRangeFilter.last30,
                        ),
                        options: [
                          for (final range in DateRangeFilter.values)
                            FilterOption(value: range, label: range.label),
                        ],
                      ),
                      FilterSelect<AuditAction>(
                        placeholder: 'Action',
                        value: view.action,
                        onChanged: controller.setAction,
                        options: [
                          const FilterOption(value: null, label: 'All actions'),
                          for (final action in AuditAction.values)
                            FilterOption(
                              value: action,
                              label: auditActionLabel(action),
                            ),
                        ],
                      ),
                      FilterSelect<String>(
                        placeholder: 'Person',
                        value: view.actorId,
                        onChanged: controller.setActor,
                        options: [
                          const FilterOption(value: null, label: 'Everyone'),
                          for (final MapEntry(key: id, value: name)
                              in people.entries)
                            FilterOption(value: id, label: name),
                        ],
                      ),
                      SizedBox(
                        width: 280,
                        child: TextField(
                          onChanged: controller.setSearch,
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Search what was done, or a record',
                            prefixIcon: Icon(Icons.search_rounded, size: 18),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                AsyncValueView<List<AuditLogEntry>>(
                  value: pageValue.whenData(
                    (result) => result.map((page) => page.entries),
                  ),
                  loading: Skeleton.lines(lines: 6),
                  isEmpty: (list) => list.isEmpty,
                  emptyIcon: Icons.history_rounded,
                  emptyMessage: view.narrowed
                      ? 'No activity matches these filters. Clear the action, '
                            'the person or the search to see more.'
                      : 'No activity in this period. Choose a longer period.',
                  onRetry: () => ref.invalidate(auditLogPageProvider),
                  data: (rows) => _AuditTable(entries: rows),
                ),
                if (total > 0)
                  TablePagination(
                    page: view.page,
                    pageSize: AuditLogView.pageSize,
                    totalItems: total,
                    itemNoun: total == 1 ? 'entry' : 'entries',
                    onPageChanged: controller.setPage,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditTable extends StatelessWidget {
  const _AuditTable({required this.entries});

  final List<AuditLogEntry> entries;

  static final DateFormat _when = DateFormat('MMM d, y · h:mm a');

  /// The record's page, when it has one.
  static String? _pathOf(AuditLogEntry entry) => switch (entry.entityType) {
    TableNames.damageReports => RoutePaths.adminReportDetailFor(entry.entityId),
    TableNames.workOrders => RoutePaths.adminWorkOrderDetailFor(entry.entityId),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => AppDataTable<AuditLogEntry>(
    rows: entries,
    columns: [
      AppTableColumn(
        label: 'When',
        width: 190,
        cell: (entry) => Text(
          _when.format(entry.timestamp.toLocal()),
          style: AppTextStyles.tableCell,
        ),
      ),
      AppTableColumn(
        label: 'Who',
        cell: (entry) =>
            Text(entry.actorName, style: AppTextStyles.tableCellStrong),
      ),
      AppTableColumn(
        label: 'Action',
        width: 140,
        cell: (entry) => Text(
          auditActionLabel(entry.action),
          style: AppTextStyles.tableCell,
        ),
      ),
      AppTableColumn(
        label: 'Record',
        width: 170,
        cell: (entry) {
          final path = _pathOf(entry);
          final text =
              '${auditRecordLabel(entry.entityType)} ${_shownId(entry)}';
          return path == null
              ? Text(text, style: AppTextStyles.tableCell)
              : TextButton(
                  onPressed: () => context.go(path),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  child: Text(
                    text,
                    style: AppTextStyles.tableCell.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                );
        },
      ),
      AppTableColumn(
        label: 'What happened',
        flex: 3,
        cell: (entry) =>
            Text(entry.description, style: AppTextStyles.tableCell),
      ),
    ],
  );
}
