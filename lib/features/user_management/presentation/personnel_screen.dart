import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/person_avatar.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../data/models/app_user.dart';
import 'personnel_directory_providers.dart';
import 'personnel_providers.dart';
import 'widgets/account_dialogs.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// A person's availability, as a tone: free green, on a job navy, on
/// leave neutral. The Dashboard's team rail draws the same.
DashTone staffTone(StaffStatus status) => switch (status) {
  StaffStatus.available => DashTone.done,
  StaffStatus.busy => DashTone.active,
  StaffStatus.onLeave => DashTone.ended,
};

/// Utility Personnel (Objective 2.C; manuscript Figure 17).
///
/// Every row and number is read from the `users` collection.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header with Add personnel, the four key numbers as a strip (each
/// narrows the roster to what it counts), and the roster in one card with
/// its search, trade menu and status filters over the console's table.
/// The same providers, filters and dialogs as before; nothing about what
/// is read or written changed.
class PersonnelScreen extends ConsumerWidget {
  const PersonnelScreen({super.key});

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
              reveal(2, const _Roster()),
            ],
          );
        },
      ),
    ),
  );
}

// --- header ----------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Wrap(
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
              child: Text('Utility Personnel', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'Manage and monitor GSU maintenance staff availability and '
              'workloads.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      FilledButton.icon(
        onPressed: () => showCreateAccountDialog(context),
        style: inventoryPrimaryButtonStyle().copyWith(
          minimumSize: const WidgetStatePropertyAll(
            Size(0, ReportsDeskMetrics.mainActionHeight),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20),
          ),
        ),
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
        label: const Text('Add personnel'),
      ),
    ],
  );
}

// --- key numbers -----------------------------------------------------------

/// Total, available, on a job and on leave: the Dashboard's strip. Each
/// narrows the roster below to the people it counts.
class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(staffStatsProvider);
    final data = stats.value?.fold((s) => s, (_) => null);
    final loading = stats.isLoading && data == null;
    final failed = stats.hasError || (stats.value?.isFailure ?? false);
    final controller = ref.read(personnelDirectoryViewProvider.notifier);

    String share(int count) {
      final total = data?.total ?? 0;
      if (total == 0) return '0% of the team';
      return '${(count * 100 / total).round()}% of the team';
    }

    final tiles = [
      KpiTile(
        label: 'Total staff',
        value: data?.total,
        definition: 'Utility personnel with active accounts.',
        footer: const KpiNote('Active accounts'),
        isLoading: loading,
        hasError: failed,
        onTap: () => controller.setStatus(null),
      ),
      KpiTile(
        label: 'Available now',
        value: data?.available,
        definition: 'Not on leave and holding no active work orders.',
        alert: data != null && data.total > 0 && data.available == 0
            ? 'Nobody free'
            : null,
        footer: data == null || (data.total > 0 && data.available == 0)
            ? null
            : KpiNote(share(data.available)),
        isLoading: loading,
        hasError: failed,
        onTap: () => controller.setStatus(StaffStatus.available),
      ),
      KpiTile(
        label: 'On task',
        value: data?.onTask,
        definition: 'Holding at least one active work order.',
        footer: data == null ? null : KpiNote(share(data.onTask)),
        isLoading: loading,
        hasError: failed,
        onTap: () => controller.setStatus(StaffStatus.busy),
      ),
      KpiTile(
        label: 'On leave',
        value: data?.onLeave,
        definition: 'Marked on leave by an administrator.',
        footer: data == null ? null : KpiNote(share(data.onLeave)),
        isLoading: loading,
        hasError: failed,
        onTap: () => controller.setStatus(StaffStatus.onLeave),
      ),
    ];

    // Four numbers need 1,280 to sit in one row at the strip's own cell
    // width; narrower, two by two; on a phone, the strip's column.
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

// --- the roster ------------------------------------------------------------

class _Roster extends ConsumerStatefulWidget {
  const _Roster();

  @override
  ConsumerState<_Roster> createState() => _RosterState();
}

class _RosterState extends ConsumerState<_Roster> {
  late final TextEditingController _search = TextEditingController(
    text: ref.read(personnelDirectoryViewProvider).search,
  );

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Personnel', flex: 26),
    InventoryColumn('Trade', flex: 14),
    InventoryColumn('Status', flex: 13),
    InventoryColumn('Workload', flex: 14),
    InventoryColumn('Contact', flex: 21),
    InventoryColumn(
      '',
      width: 196 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(personnelDirectoryViewProvider);
    final controller = ref.read(personnelDirectoryViewProvider.notifier);
    final active = switch (ref.watch(activeStaffProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final busy = active
        ?.where((person) => StaffStatus.of(person) == StaffStatus.busy)
        .length;

    // The pills count what the search and trade leave, whatever the
    // status: picking one shows how many of each there are.
    final unstatused = PersonnelDirectoryView(
      search: view.search,
      trade: view.trade,
    );
    final narrowed = active?.where(unstatused.matches).toList();
    int? countOf(StaffStatus? status) => narrowed
        ?.where((person) => status == null || StaffStatus.of(person) == status)
        .length;

    return DashboardCard(
      title: 'Team roster',
      subtitle: active == null
          ? 'Every maintenance account, its trade and its workload.'
          : [
              '${active.length} ${active.length == 1 ? 'person' : 'people'}',
              if ((busy ?? 0) > 0) '$busy on a job now',
            ].join(' · '),
      contentPadding: EdgeInsets.zero,
      trailing: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InventorySearchField(
              key: const ValueKey('personnel-search'),
              controller: _search,
              hint: 'Search name, trade or email',
              width: math.min(
                ReportsDeskMetrics.searchWidth,
                constraints.maxWidth,
              ),
              onChanged: controller.setSearch,
            ),
            _TradeMenu(value: view.trade, onChanged: controller.setTrade),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            key: const ValueKey('personnel-filter-strip'),
            padding: const EdgeInsets.fromLTRB(
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
              DashMetrics.cardPadding,
              DashMetrics.bodyGap,
            ),
            child: Wrap(
              spacing: DashMetrics.controlGap,
              runSpacing: DashMetrics.controlGap,
              children: [
                InventoryFilterPill(
                  label: 'All',
                  count: countOf(null),
                  selected: view.status == null,
                  onPressed: () => controller.setStatus(null),
                ),
                for (final status in StaffStatus.values)
                  InventoryFilterPill(
                    label: status.label,
                    count: countOf(status),
                    tone: staffTone(status),
                    selected: view.status == status,
                    onPressed: () => controller.setStatus(status),
                  ),
              ],
            ),
          ),
          _table(context, view),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, PersonnelDirectoryView view) {
    final controller = ref.read(personnelDirectoryViewProvider.notifier);
    final page = ref.watch(staffPageProvider);
    final total =
        ref
            .watch(filteredStaffProvider)
            .value
            ?.fold((people) => people.length, (_) => 0) ??
        0;
    final signedIn = ref.watch(authStateProvider).value?.uid;
    final filtering =
        view.search.trim().isNotEmpty ||
        view.status != null ||
        view.trade != null;

    final failure = switch (page) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    if (failure != null) {
      return InventoryTable(
        columns: _columns,
        minWidth: 900,
        children: [
          InventoryTableState(
            message: failure,
            icon: ShellIcons.cancelled,
            danger: true,
            action: OutlinedButton(
              onPressed: () => ref.invalidate(personnelStreamProvider),
              style: reportsDeskToolbarButtonStyle(),
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }
    final people = switch (page) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    if (people == null) {
      return const InventoryTable(
        columns: _columns,
        minWidth: 900,
        children: [InventorySkeletonRows()],
      );
    }
    if (people.isEmpty) {
      return InventoryTable(
        columns: _columns,
        minWidth: 900,
        children: [
          InventoryTableState(
            icon: filtering ? ShellIcons.noResults : ShellIcons.personnel,
            message: filtering
                ? 'No personnel match these filters. Clear a filter to see '
                      'more.'
                : 'No utility personnel yet. Use Add personnel to create '
                      'the first account.',
            action: filtering
                ? TextButton(
                    onPressed: () {
                      _search.clear();
                      controller
                        ..setSearch('')
                        ..setStatus(null)
                        ..setTrade(null);
                    },
                    style: inventoryQuietButtonStyle(),
                    child: const Text('Clear filters'),
                  )
                : null,
          ),
        ],
      );
    }

    return InventoryTable(
      columns: _columns,
      minWidth: 900,
      footer: InventoryPager(
        page: view.page,
        pageSize: PersonnelDirectoryView.pageSize,
        total: total,
        noun: 'staff member',
        onPage: controller.setPage,
      ),
      children: [
        for (final person in people)
          _row(context, person, isSelf: person.id == signedIn),
      ],
    );
  }

  Widget _row(BuildContext context, AppUser person, {required bool isSelf}) {
    final status = StaffStatus.of(person);
    final trade = person.specialization;
    final tasks = person.activeTaskCount;
    final muted = DashColors.toneInk(DashTone.ended);
    final onLeave = status == StaffStatus.onLeave;

    return InventoryTableRow(
      key: ValueKey(person.id),
      columns: _columns,
      onTap: () =>
          showEditAccountDialog(context, person: person, isSelf: isSelf),
      cells: [
        Row(
          children: [
            PersonAvatar(fullName: person.fullName, size: 32 * _px),
            const SizedBox(width: 12),
            Expanded(
              child: InventoryTwoLine(
                title: person.fullName,
                subtitle: 'ID: ${DisplayId.user(person.id)}',
              ),
            ),
          ],
        ),
        Text(
          trade?.label ?? '—',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashText.body.copyWith(color: trade == null ? muted : null),
        ),
        ToneChip(label: status.label, tone: staffTone(status)),
        _Workload(count: tasks),
        InventoryTwoLine(
          title: person.email,
          subtitle: person.contactNumber,
          titleStyle: DashText.body,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Tooltip(
                message: onLeave
                    ? '${person.fullName} is on leave.'
                    : 'Open Task Assignment',
                child: FilledButton.icon(
                  onPressed: onLeave
                      ? null
                      : () => context.go(RoutePaths.adminTaskAssignment),
                  style: inventoryPrimaryButtonStyle(compact: true),
                  icon: const Icon(Icons.add_task_rounded, size: 16),
                  label: const Text('Assign task'),
                ),
              ),
            ),
            const SizedBox(width: 4),
            InventoryRowIconButton(
              tooltip: 'Edit ${person.fullName}',
              icon: Icons.edit_outlined,
              onPressed: () => showEditAccountDialog(
                context,
                person: person,
                isSelf: isSelf,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "2 open", with a short bar of five steps: how loaded someone is at a
/// glance, the words saying the number.
class _Workload extends StatelessWidget {
  const _Workload({required this.count});

  final int count;

  static const int _steps = 5;

  @override
  Widget build(BuildContext context) {
    final filled = count.clamp(0, _steps);
    final tone = count >= _steps
        ? DashTone.waiting
        : count > 0
        ? DashTone.active
        : DashTone.ended;
    return Semantics(
      label: '$count active work order${count == 1 ? '' : 's'}',
      excludeSemantics: true,
      child: Tooltip(
        message: '$count active work order${count == 1 ? '' : 's'}',
        waitDuration: const Duration(milliseconds: 500),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20 * _px,
                child: Text(
                  '$count',
                  style: DashText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: count == 0
                        ? DashColors.toneInk(DashTone.ended)
                        : AppColors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              for (var i = 0; i < _steps; i++)
                Container(
                  width: 6 * _px,
                  height: 8 * _px,
                  margin: const EdgeInsetsDirectional.only(end: 2),
                  decoration: BoxDecoration(
                    color: i < filled
                        ? DashColors.toneDot(tone)
                        : DashColors.trackEmpty,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Trade: All": the toolbar's button, its menu of the trades, the chosen
/// one ticked.
class _TradeMenu extends StatelessWidget {
  const _TradeMenu({required this.value, required this.onChanged});

  final DamageCategory? value;
  final ValueChanged<DamageCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, DamageCategory? trade) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      leadingIcon: value == trade
          ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
          : const SizedBox(width: 16),
      onPressed: () => onChanged(trade),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 160),
        child: Text(label),
      ),
    );
    return MenuAnchor(
      style: barPopoverStyle(),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option('All trades', null),
              for (final trade in DamageCategory.values)
                option(trade.label, trade),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'Filter by trade',
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(selected: value != null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 16, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Text('Trade: ${value?.label ?? 'All'}'),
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
