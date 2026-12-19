import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/enums/account_status.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/person_avatar.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_directory_providers.dart';
import '../../user_management/presentation/personnel_providers.dart';
import 'assignment_controller.dart';
import 'widgets/personnel_assignment.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Task Assignment (Objective 2.B).
///
/// Left: reports that passed review and have no work order yet. Right: who
/// can take them. Picking a report on the left enables the Assign buttons
/// on the right, and narrows the people to its trade (Table 3.3), as the
/// report's own page does.
///
/// Since 2026-11-26 a report is assigned on its own page, straight after
/// its approval; this screen stays for assigning from the queue and for
/// looking over who holds what. Both use the same pieces
/// (widgets/personnel_assignment.dart).
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header, four key numbers as a strip, and the queue and the people
/// as two cards side by side. The selection, the trade filter, the rules
/// for who can be assigned, and the confirmation are unchanged.
class TaskAssignmentScreen extends ConsumerStatefulWidget {
  const TaskAssignmentScreen({super.key, this.preselectedReportId});

  /// Set when arriving from the assign action on a row of the reports
  /// table, so the administrator does not have to find the report again.
  final String? preselectedReportId;

  @override
  ConsumerState<TaskAssignmentScreen> createState() =>
      _TaskAssignmentScreenState();
}

class _TaskAssignmentScreenState extends ConsumerState<TaskAssignmentScreen> {
  @override
  void initState() {
    super.initState();
    final preselected = widget.preselectedReportId;
    if (preselected != null) {
      // After the first frame: selecting during build would write to a
      // provider while the widget tree is still being built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedReportProvider.notifier).select(preselected);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // The sections come in one after another on a desktop, as on
        // Damage Reports; on a phone, as they are.
        final animate = width >= Breakpoints.compact;
        Widget reveal(int index, Widget child) => animate
            ? ReportsDesktopReveal(staggerIndex: index, child: child)
            : child;
        // The queue on 5 of 12 columns, the people on 7, from the
        // Dashboard's side-by-side width; narrower, one over the other.
        final panels = width >= DashMetrics.sideBySideFrom
            ? const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: _UnassignedQueue()),
                  SizedBox(width: DashMetrics.gutter),
                  Expanded(flex: 7, child: _PersonnelPanel(stacked: false)),
                ],
              )
            : const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _UnassignedQueue(),
                  SizedBox(height: DashMetrics.gutter),
                  _PersonnelPanel(stacked: true),
                ],
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            reveal(0, const _Header()),
            const SizedBox(height: DashMetrics.gutter),
            reveal(1, const _Kpis()),
            const SizedBox(height: DashMetrics.gutter + 8 * _px),
            reveal(2, panels),
          ],
        );
      },
    ),
  );
}

// --- header and key numbers -----------------------------------------------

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
              child: Text('Task Assignment', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'Assign validated reports to utility personnel.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => context.go(RoutePaths.adminWorkOrders),
        style: reportsDeskToolbarButtonStyle(),
        icon: ShellIcon(
          ShellIcons.workOrders,
          size: 16,
          color: AppColors.textPrimary,
        ),
        label: const Text('Work orders'),
      ),
    ],
  );
}

/// What waits, what needs review first, how urgent, and who is free.
class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsValue = ref.watch(unassignedReportsProvider);
    final peopleValue = ref.watch(personnelStreamProvider);
    final reports = reportsValue.value?.fold((list) => list, (_) => null);
    final people = peopleValue.value?.fold((list) => list, (_) => null);
    final reportsFailed =
        reportsValue.hasError || (reportsValue.value?.isFailure ?? false);
    final peopleFailed =
        peopleValue.hasError || (peopleValue.value?.isFailure ?? false);
    final reportsLoading = reportsValue.isLoading && reports == null;
    final peopleLoading = peopleValue.isLoading && people == null;

    final review = reports?.where((report) => !report.isAssignable).length;
    final urgent = reports
        ?.where(
          (report) =>
              report.effectivePriority == PriorityLevel.high ||
              report.effectivePriority == PriorityLevel.critical,
        )
        .length;
    final critical = reports
        ?.where((report) => report.effectivePriority == PriorityLevel.critical)
        .length;
    final active = people
        ?.where((person) => person.accountStatus == AccountStatus.active)
        .toList();
    final free = active
        ?.where((person) => StaffStatus.of(person) == StaffStatus.available)
        .length;

    final tiles = [
      KpiTile(
        label: 'Waiting for assignment',
        value: reports?.length,
        definition: 'Approved reports with no work order yet.',
        footer: const KpiNote('Approved, no work order yet'),
        isLoading: reportsLoading,
        hasError: reportsFailed,
      ),
      KpiTile(
        label: 'Needs review first',
        value: review,
        definition:
            'Approved reports still without a damage type or a confirmed '
            'priority: both are set on the report page before assigning.',
        alert: (review ?? 0) > 0 ? 'Set type and priority' : null,
        footer: review == 0 ? const KpiNote('Every report is ready') : null,
        isLoading: reportsLoading,
        hasError: reportsFailed,
      ),
      KpiTile(
        label: 'High or critical',
        value: urgent,
        definition: 'Waiting reports at high or critical priority.',
        alert: (critical ?? 0) > 0 ? '$critical critical' : null,
        footer: urgent != null && (critical ?? 0) == 0
            ? const KpiNote('None critical')
            : null,
        isLoading: reportsLoading,
        hasError: reportsFailed,
      ),
      KpiTile(
        label: 'Free to assign',
        value: free,
        definition:
            'Active personnel not on leave and holding no active work '
            'orders.',
        alert: active != null && active.isNotEmpty && free == 0
            ? 'Everyone is busy'
            : null,
        footer: active == null || (active.isNotEmpty && free == 0)
            ? null
            : KpiNote(
                'Of ${active.length} active '
                '${active.length == 1 ? 'person' : 'people'}',
              ),
        isLoading: peopleLoading,
        hasError: peopleFailed,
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

// --- the queue -------------------------------------------------------------

class _UnassignedQueue extends ConsumerStatefulWidget {
  const _UnassignedQueue();

  @override
  ConsumerState<_UnassignedQueue> createState() => _UnassignedQueueState();
}

class _UnassignedQueueState extends ConsumerState<_UnassignedQueue> {
  PriorityLevel? _priorityFilter;

  void _setPriority(
    PriorityLevel? priority,
    AsyncValue<Result<List<DamageReport>>> reports,
  ) {
    final selectedId = ref.read(selectedReportProvider);
    final selectedReport = reports.value?.fold(
      (list) => list.where((report) => report.id == selectedId).firstOrNull,
      (_) => null,
    );
    if (priority != null && selectedReport?.effectivePriority != priority) {
      ref.read(selectedReportProvider.notifier).select(null);
    }
    setState(() => _priorityFilter = priority);
  }

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(unassignedReportsProvider);
    final list = reports.value?.fold((list) => list, (_) => null);
    final pending = list?.length ?? 0;

    final failure = switch (reports) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };

    final Widget body;
    if (failure != null) {
      body = InventoryTableState(
        message: failure,
        icon: ShellIcons.cancelled,
        danger: true,
        action: OutlinedButton(
          onPressed: () => ref.invalidate(reportsStreamProvider),
          style: reportsDeskToolbarButtonStyle(),
          child: const Text('Try again'),
        ),
      );
    } else if (list == null) {
      body = const InventorySkeletonRows(count: 3);
    } else if (list.isEmpty) {
      body = const InventoryTableState(
        icon: ShellIcons.done,
        message:
            'No reports are waiting for assignment. Reports appear here '
            'once they have been approved.',
      );
    } else {
      final visible = _priorityFilter == null
          ? list
          : list
                .where((report) => report.effectivePriority == _priorityFilter)
                .toList(growable: false);
      body = visible.isEmpty
          ? InventoryTableState(
              message: 'No unassigned reports match this priority.',
              action: TextButton(
                onPressed: () => _setPriority(null, reports),
                style: inventoryQuietButtonStyle(),
                child: const Text('Show every priority'),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, report) in visible.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, thickness: 1, color: DashColors.divider),
                  _QueueItem(report: report),
                ],
              ],
            );
    }

    return DashboardCard(
      title: 'Unassigned reports',
      subtitle: list == null
          ? 'Approved reports with no work order yet.'
          : '$pending waiting · choose one to assign it',
      dividerUnderHeader: true,
      contentPadding: EdgeInsets.zero,
      trailing: _PriorityMenu(
        value: _priorityFilter,
        onChanged: (priority) => _setPriority(priority, reports),
      ),
      child: body,
    );
  }
}

/// One waiting report: its number, title, place and priority, and its
/// button. The one picked is lit, with a bar at its start.
class _QueueItem extends ConsumerWidget {
  const _QueueItem({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelected = ref.watch(selectedReportProvider) == report.id;
    // The repository will not raise a work order without a category — it
    // routes the job to a trade — or without a confirmed official priority
    // (Objective 4.C), so the item says so here rather than letting an
    // administrator choose a technician and then fail.
    final needsReview = !report.isAssignable;
    final muted = DashColors.toneInk(DashTone.ended);
    final place = report.facilityName ?? report.locationDescription ?? '—';

    return AnimatedContainer(
      duration: motionDuration(context, DashMetrics.stateDuration),
      curve: DashMetrics.stateCurve,
      padding: const EdgeInsets.fromLTRB(
        DashMetrics.cardPadding,
        16 * _px,
        DashMetrics.cardPadding,
        16 * _px,
      ),
      decoration: BoxDecoration(
        color: isSelected ? ReportsDeskColors.selectedRow : DashColors.surface,
      ),
      foregroundDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: isSelected
                ? ReportsDeskColors.selectedAccent
                : Colors.transparent,
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DisplayId.report(report.id),
                      style: DashText.caption.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.title,
                      style: DashText.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              PriorityIndicator(
                level: report.effectivePriority,
                confirmed: report.isPriorityConfirmed,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.place_outlined, size: 14, color: muted),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  [place, ?report.category?.label].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _SelectButton(
              needsReview: needsReview,
              reportId: report.id,
              isSelected: isSelected,
              onPressed: () => ref
                  .read(selectedReportProvider.notifier)
                  .select(isSelected ? null : report.id),
            ),
          ),
        ],
      ),
    );
  }
}

/// The queue item's own button: picks the report, or explains why it
/// cannot be picked.
class _SelectButton extends StatelessWidget {
  const _SelectButton({
    required this.needsReview,
    required this.reportId,
    required this.isSelected,
    required this.onPressed,
  });

  final bool needsReview;
  final String reportId;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = switch ((needsReview, isSelected)) {
      (true, _) => 'Review type and priority',
      (false, true) => 'Chosen — now pick a person',
      (false, false) => 'Choose',
    };
    // A report not yet reviewed opens its page, where the type and
    // priority are set (4.C), rather than sitting there disabled.
    final button = FilledButton.icon(
      onPressed: needsReview
          ? () => context.go(RoutePaths.adminReportDetailFor(reportId))
          : onPressed,
      style: needsReview
          ? inventoryPrimaryButtonStyle(compact: true).copyWith(
              backgroundColor: WidgetStatePropertyAll(
                DashColors.toneFill(DashTone.waiting),
              ),
              foregroundColor: WidgetStatePropertyAll(
                DashColors.toneInk(DashTone.waiting),
              ),
            )
          : isSelected
          ? inventoryPrimaryButtonStyle(compact: true).copyWith(
              backgroundColor: WidgetStatePropertyAll(
                DashColors.filterSelected,
              ),
              foregroundColor: WidgetStatePropertyAll(AppColors.primary),
            )
          : inventoryPrimaryButtonStyle(compact: true),
      icon: Icon(
        needsReview
            ? Icons.rate_review_outlined
            : isSelected
            ? Icons.check_rounded
            : Icons.touch_app_outlined,
        size: 16,
      ),
      label: Text(label),
    );

    // Only wrapped when there is something to say: a Tooltip with an
    // empty message still opens an empty bubble on hover.
    if (!needsReview) return button;
    return Tooltip(
      message:
          'The damage type and official priority are confirmed on the '
          'report page before the work is assigned.',
      child: button,
    );
  }
}

/// "Priority: All": the toolbar's button, its menu of the levels, each
/// with its colour, the chosen one ticked.
class _PriorityMenu extends StatelessWidget {
  const _PriorityMenu({required this.value, required this.onChanged});

  final PriorityLevel? value;
  final ValueChanged<PriorityLevel?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, PriorityLevel? level) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      leadingIcon: Container(
        width: DashMetrics.statusDot,
        height: DashMetrics.statusDot,
        decoration: BoxDecoration(
          color: level == null ? AppColors.primary : DashColors.priority(level),
          shape: BoxShape.circle,
        ),
      ),
      trailingIcon: value == level
          ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
          : const SizedBox(width: 16),
      onPressed: () => onChanged(level),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 140),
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
              option('All priorities', null),
              for (final level in PriorityLevel.values)
                option(level.title, level),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'Damage priority',
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(selected: value != null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_alt_outlined,
                size: 16,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 8),
              Text('Priority: ${value?.title ?? 'All'}'),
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

// --- the people ------------------------------------------------------------

class _PersonnelPanel extends ConsumerStatefulWidget {
  const _PersonnelPanel({required this.stacked});

  /// Under the queue rather than beside it: picking a report then brings
  /// the people into view, so the Assign buttons are not off the screen.
  final bool stacked;

  @override
  ConsumerState<_PersonnelPanel> createState() => _PersonnelPanelState();
}

class _PersonnelPanelState extends ConsumerState<_PersonnelPanel> {
  DamageCategory? _tradeFilter;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Name', flex: 34),
    InventoryColumn('Tasks', flex: 14),
    InventoryColumn('Status', flex: 16),
    InventoryColumn(
      '',
      width: 112 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedReportProvider, (previous, next) {
      if (!widget.stacked || next == null || next == previous) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: motionDuration(context, const Duration(milliseconds: 300)),
          curve: Curves.easeOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    });
    final selectedId = ref.watch(selectedReportProvider);
    final selected = ref
        .watch(unassignedReportsProvider)
        .value
        ?.fold(
          (reports) =>
              reports.where((report) => report.id == selectedId).firstOrNull,
          (_) => null,
        );
    final peopleValue = ref.watch(personnelStreamProvider);
    final category = selected?.category;
    final trade = category ?? _tradeFilter;

    final failure = switch (peopleValue) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    final people = switch (peopleValue) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };

    final List<Widget> rows;
    if (failure != null) {
      rows = [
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
      ];
    } else if (people == null) {
      rows = const [InventorySkeletonRows(count: 3)];
    } else if (people.isEmpty) {
      rows = const [
        InventoryTableState(
          icon: ShellIcons.personnel,
          message:
              'No utility personnel accounts exist yet. Add them on the '
              'Personnel page.',
        ),
      ];
    } else {
      // A report picked: its trade only (Table 3.3), as on the report's
      // page. None picked: everyone, or the trade the filter names.
      final ranked = category != null
          ? personnelOfTrade(people, category)
          : trade == null
          ? rankedForCategory(people, null)
          : personnelOfTrade(people, trade);
      rows = ranked.isEmpty
          ? [
              InventoryTableState(
                icon: ShellIcons.personnel,
                message: trade == null
                    ? 'No personnel match this trade.'
                    : 'No ${trade.assignedPersonnelLabel} accounts. When '
                          'nobody can take the work, reschedule the report '
                          'on its page.',
              ),
            ]
          : [
              for (final person in ranked)
                _PersonnelRow(
                  key: ValueKey(person.id),
                  columns: _columns,
                  person: person,
                  report: selected,
                ),
            ];
    }

    return DashboardCard(
      title: 'Personnel availability',
      subtitle: selected == null
          ? 'Choose a report first, then assign it to a person here.'
          : 'Showing ${category?.assignedPersonnelLabel ?? 'personnel'} '
                'for the chosen report.',
      contentPadding: EdgeInsets.zero,
      // With a report picked its trade decides who is listed; the menu
      // returns once the report is put back.
      trailing: selected == null
          ? _TradeMenu(
              value: _tradeFilter,
              onChanged: (value) => setState(() => _tradeFilter = value),
            )
          : null,
      footer: Align(
        alignment: AlignmentDirectional.centerStart,
        child: DashboardCardAction(
          label: 'View all personnel',
          onPressed: () => context.go(RoutePaths.adminPersonnel),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DashMetrics.cardPadding,
                DashMetrics.bodyGap,
                DashMetrics.cardPadding,
                0,
              ),
              child: _AssigningBanner(report: selected),
            ),
          const SizedBox(height: DashMetrics.bodyGap),
          InventoryTable(columns: _columns, minWidth: 560, children: rows),
          const SizedBox(height: DashMetrics.bodyGap),
        ],
      ),
    );
  }
}

/// "Assigning #DR-1NZCYE · Flickering Lights": the report the Assign
/// buttons will give, and a way to put it back.
class _AssigningBanner extends ConsumerWidget {
  const _AssigningBanner({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: DashColors.filterSelected,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      ),
      child: Row(
        children: [
          Icon(Icons.assignment_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Assigning ',
                    style: DashText.body.copyWith(color: AppColors.primary),
                  ),
                  TextSpan(
                    text: '${DisplayId.report(report.id)} · ${report.title}',
                    style: DashText.body.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () =>
                ref.read(selectedReportProvider.notifier).select(null),
            style: inventoryQuietButtonStyle(),
            child: const Text('Clear'),
          ),
        ],
      ),
    ),
  );
}

class _PersonnelRow extends ConsumerStatefulWidget {
  const _PersonnelRow({
    required this.columns,
    required this.person,
    required this.report,
    super.key,
  });

  final List<InventoryColumn> columns;
  final AppUser person;

  /// The report selected for assignment, or null when none is.
  final DamageReport? report;

  @override
  ConsumerState<_PersonnelRow> createState() => _PersonnelRowState();
}

class _PersonnelRowState extends ConsumerState<_PersonnelRow> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final report = widget.report;
    final isActive = person.accountStatus == AccountStatus.active;
    final onLeave = StaffStatus.of(person) == StaffStatus.onLeave;
    // Nobody on leave (2026-12-16), as on the report's own page.
    final canAssign = isActive && !onLeave && !_busy;
    final (statusLabel, tone) = isActive
        ? switch (StaffStatus.of(person)) {
            StaffStatus.available => ('Available', DashTone.done),
            StaffStatus.busy => ('Busy', DashTone.active),
            StaffStatus.onLeave => ('On leave', DashTone.ended),
          }
        : ('Inactive', DashTone.ended);
    final muted = DashColors.toneInk(DashTone.ended);

    return InventoryTableRow(
      columns: widget.columns,
      cells: [
        Row(
          children: [
            PersonAvatar(
              fullName: person.fullName,
              isActive: isActive,
              size: 32 * _px,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InventoryTwoLine(
                title: person.fullName,
                // The trade as the Personnel page names it: Table 3.3 gives
                // carpenters and structural workers one label, so they
                // read alike here until 2026-12-19.
                subtitle: person.specialization?.label ?? 'No trade recorded',
                titleStyle: DashText.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isActive ? null : muted,
                ),
              ),
            ),
          ],
        ),
        Text(
          '${person.activeTaskCount} active',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashText.body.copyWith(
            color: isActive ? null : muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        ToneChip(label: statusLabel, tone: tone),
        // Only once a report is chosen (2026-12-16): a column of grey
        // Assign buttons beside the queue's own read as a second Assign.
        if (report == null)
          const SizedBox.shrink()
        else
          Tooltip(
            message: !isActive
                ? 'This account is inactive and cannot take work.'
                : onLeave
                ? '${person.fullName} is on leave.'
                : 'Assign ${report.title} to ${person.fullName}',
            child: OutlinedButton(
              onPressed: canAssign ? _assign : null,
              style: reportsDeskToolbarButtonStyle().copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(0, 32 * _px)),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? muted.withValues(alpha: 0.6)
                      : AppColors.primary,
                ),
                side: WidgetStateProperty.resolveWith(
                  (states) => BorderSide(
                    color: states.contains(WidgetState.disabled)
                        ? ReportsDeskColors.border
                        : AppColors.primary,
                  ),
                ),
              ),
              child: const Text('Assign'),
            ),
          ),
      ],
    );
  }

  /// The same confirmation and call as the report's own page.
  Future<void> _assign() async {
    final report = widget.report;
    if (report == null) return;
    await assignReportTo(
      context,
      ref,
      report,
      widget.person,
      onConfirmed: () {
        if (mounted) setState(() => _busy = true);
      },
    );
    if (mounted) setState(() => _busy = false);
  }
}

/// "Trade: All": the toolbar's button, its menu of the trades.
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
              Text('Trade: ${value?.assignedPersonnelLabel ?? 'All'}'),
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
