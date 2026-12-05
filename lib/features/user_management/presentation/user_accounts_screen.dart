import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/enums/account_status.dart';
import '../../../core/enums/user_role.dart';
import '../../../core/errors/failures.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../data/models/app_user.dart';
import 'accounts_providers.dart';
import 'widgets/account_dialogs.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// User Accounts (Objective 2.C).
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header with Create utility account, four key numbers as a strip,
/// then one card holding the search, the role pills and the accounts
/// table, and a short card on what each role and status means. The
/// filters, the order (sign-up requests first), the dialogs and every
/// action are unchanged. Accounts are deactivated, never deleted
/// (2026-11-26).
class UserAccountsScreen extends ConsumerWidget {
  const UserAccountsScreen({super.key});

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
              reveal(2, const _AccountsCard()),
              const SizedBox(height: DashMetrics.gutter),
              reveal(3, const _RoleGuide()),
            ],
          );
        },
      ),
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
              child: Text('User Accounts', style: DashText.pageTitle),
            ),
            const SizedBox(height: DashMetrics.headerGap),
            Text(
              'Manage university personnel access levels and system '
              'permissions.',
              style: DashText.body,
            ),
          ],
        ),
      ),
      FilledButton.icon(
        onPressed: () => showCreateAccountDialog(context),
        style: inventoryPrimaryButtonStyle(),
        icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
        label: const Text('Create utility account'),
      ),
    ],
  );
}

/// How many accounts, how many sign-ups wait, how many can sign in, and
/// how many cannot.
class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(allAccountsProvider);
    final people = value.value?.fold((list) => list, (_) => null);
    final isLoading = value.isLoading && people == null;
    final hasError = value.hasError || (value.value?.isFailure ?? false);

    int? count(bool Function(AppUser person) test) =>
        people?.where(test).length;
    final pending = count((p) => p.accountStatus == AccountStatus.pending);
    final active = count((p) => p.accountStatus == AccountStatus.active);
    final inactive = count((p) => p.accountStatus == AccountStatus.inactive);
    int? ofRole(UserRole role) => count((p) => p.role == role);
    final controller = ref.read(accountsViewProvider.notifier);

    final tiles = [
      KpiTile(
        label: 'Total accounts',
        value: people?.length,
        definition: 'Every account, whatever its role or status.',
        footer: people == null
            ? null
            : KpiNote(
                '${ofRole(UserRole.requestor)} faculty · '
                '${ofRole(UserRole.maintenancePersonnel)} utility · '
                '${ofRole(UserRole.admin)} admin',
              ),
        onTap: () => controller.setRole(null),
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'Sign-up requests',
        value: pending,
        definition:
            'People who signed themselves up and wait for an administrator '
            'to approve them. They are listed first.',
        alert: (pending ?? 0) > 0 ? 'Waiting for approval' : null,
        footer: pending == 0 ? const KpiNote('None waiting') : null,
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'Active',
        value: active,
        definition: 'Accounts that can sign in.',
        footer: people == null || people.isEmpty
            ? null
            : KpiNote(
                '${((active ?? 0) * 100 / people.length).round()}% of all '
                'accounts',
              ),
        isLoading: isLoading,
        hasError: hasError,
      ),
      KpiTile(
        label: 'Inactive',
        value: inactive,
        definition:
            'Deactivated or declined accounts. They cannot sign in, and '
            'the work they did keeps their name.',
        footer: const KpiNote('Deactivated, never deleted'),
        isLoading: isLoading,
        hasError: hasError,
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

// --- the accounts card -----------------------------------------------------

/// A role's colours, as the role chips have always drawn them.
(Color fill, Color ink) _roleColours(UserRole role) => switch (role) {
  UserRole.requestor => (
    AppColors.roleRequestorBackground,
    AppColors.roleRequestorForeground,
  ),
  UserRole.maintenancePersonnel => (
    AppColors.roleMaintenanceBackground,
    AppColors.roleMaintenanceForeground,
  ),
  UserRole.admin => (
    AppColors.roleAdminBackground,
    AppColors.roleAdminForeground,
  ),
};

DashTone _statusTone(AccountStatus status) => switch (status) {
  AccountStatus.active => DashTone.done,
  AccountStatus.pending => DashTone.waiting,
  AccountStatus.inactive => DashTone.ended,
};

class _AccountsCard extends ConsumerStatefulWidget {
  const _AccountsCard();

  @override
  ConsumerState<_AccountsCard> createState() => _AccountsCardState();
}

class _AccountsCardState extends ConsumerState<_AccountsCard> {
  late final TextEditingController _search = TextEditingController(
    text: ref.read(accountsViewProvider).search,
  );

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Account', flex: 34),
    InventoryColumn('Role', flex: 16),
    InventoryColumn('Department', flex: 20),
    InventoryColumn('Registered', flex: 12),
    InventoryColumn('Status', flex: 12),
    InventoryColumn(
      '',
      width: 64 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  static const double _minWidth = 980;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(accountsViewProvider);
    final controller = ref.read(accountsViewProvider.notifier);
    final everyone = ref
        .watch(allAccountsProvider)
        .value
        ?.fold((list) => list, (_) => null);

    // The pills count what the search leaves, whatever the role.
    final searched = AccountsView(search: view.search);
    final pool = everyone?.where(searched.matches).toList(growable: false);
    int? countOf(UserRole? role) =>
        pool?.where((p) => role == null || p.role == role).length;
    final pending = everyone
        ?.where((p) => p.accountStatus == AccountStatus.pending)
        .length;

    return DashboardCard(
      title: 'Accounts',
      subtitle: everyone == null
          ? 'Every account, sign-up requests first.'
          : [
              '${everyone.length} account${everyone.length == 1 ? '' : 's'}',
              if ((pending ?? 0) > 0)
                '$pending waiting for approval, listed first',
            ].join(' · '),
      contentPadding: EdgeInsets.zero,
      trailing: LayoutBuilder(
        builder: (context, constraints) => InventorySearchField(
          controller: _search,
          hint: 'Search by name or email',
          width: math.min(ReportsDeskMetrics.searchWidth, constraints.maxWidth),
          onChanged: controller.setSearch,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            key: const ValueKey('accounts-role-strip'),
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
                  label: 'All users',
                  count: countOf(null),
                  selected: view.role == null,
                  onPressed: () => controller.setRole(null),
                ),
                for (final role in UserRole.values)
                  InventoryFilterPill(
                    label: role.tabLabel,
                    count: countOf(role),
                    selected: view.role == role,
                    onPressed: () =>
                        controller.setRole(view.role == role ? null : role),
                  ),
              ],
            ),
          ),
          _table(view, controller),
        ],
      ),
    );
  }

  Widget _table(AccountsView view, AccountsViewController controller) {
    final page = ref.watch(accountsPageProvider);
    final total =
        ref
            .watch(filteredAccountsProvider)
            .value
            ?.fold((people) => people.length, (_) => 0) ??
        0;
    final signedIn = ref.watch(authStateProvider).value?.uid;
    final filtering = view.search.trim().isNotEmpty || view.role != null;

    final failure = switch (page) {
      AsyncError(:final error) =>
        error is Failure ? error.message : UnknownFailure.defaultMessage,
      AsyncData(value: Error(:final failure)) => failure.message,
      _ => null,
    };
    final people = switch (page) {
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
            onPressed: () => ref.invalidate(allAccountsProvider),
            style: reportsDeskToolbarButtonStyle(),
            child: const Text('Try again'),
          ),
        ),
      ];
    } else if (people == null) {
      rows = const [InventorySkeletonRows()];
    } else if (people.isEmpty) {
      rows = [
        InventoryTableState(
          icon: filtering ? ShellIcons.noResults : ShellIcons.users,
          message: filtering
              ? 'No accounts match these filters. Clear a filter to see '
                    'more.'
              : 'No accounts yet.',
          action: filtering
              ? TextButton(
                  onPressed: () {
                    _search.clear();
                    controller
                      ..setSearch('')
                      ..setRole(null);
                  },
                  style: inventoryQuietButtonStyle(),
                  child: const Text('Clear filters'),
                )
              : null,
        ),
      ];
    } else {
      rows = [
        for (final person in people)
          _AccountRow(
            key: ValueKey(person.id),
            columns: _columns,
            person: person,
            isSelf: person.id == signedIn,
          ),
      ];
    }

    return InventoryTable(
      columns: _columns,
      minWidth: _minWidth,
      footer: people == null || people.isEmpty
          ? null
          : Row(
              children: [
                Expanded(
                  child: InventoryPager(
                    page: view.page,
                    pageSize: view.pageSize,
                    total: total,
                    noun: 'user',
                    onPage: controller.setPage,
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 24),
                  child: _PageSizeMenu(
                    value: view.pageSize,
                    onChanged: controller.setPageSize,
                  ),
                ),
              ],
            ),
      children: rows,
    );
  }
}

class _AccountRow extends ConsumerWidget {
  const _AccountRow({
    required this.columns,
    required this.person,
    required this.isSelf,
    super.key,
  });

  final List<InventoryColumn> columns;
  final AppUser person;
  final bool isSelf;

  static final DateFormat _date = DateFormat('MMM d, y');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = person.accountStatus;
    final inactive = status == AccountStatus.inactive;
    final pending = status == AccountStatus.pending;
    final muted = DashColors.toneInk(DashTone.ended);
    final department = person.department;

    return Opacity(
      opacity: inactive ? 0.72 : 1,
      child: InventoryTableRow(
        columns: columns,
        onTap: () =>
            showEditAccountDialog(context, person: person, isSelf: isSelf),
        // A sign-up waiting on someone, marked at its start.
        highlight: pending ? DashColors.toneInk(DashTone.waiting) : null,
        cells: [
          Row(
            children: [
              InventoryAvatarDot(name: person.fullName),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSelf ? '${person.fullName} (you)' : person.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashText.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Tooltip(
                      message: person.email,
                      child: Text(
                        person.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashText.caption.copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RoleChip(role: person.role),
              // What a sign-up chose on Create Account, read before
              // approving it (2026-11-26).
              if (pending) ...[
                const SizedBox(height: 4),
                Text(
                  'Signed up as ${person.role.signUpLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption,
                ),
              ],
            ],
          ),
          Tooltip(
            message: department ?? 'No department recorded',
            child: Text(
              department ?? '—',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DashText.body.copyWith(
                color: department == null ? muted : null,
              ),
            ),
          ),
          Text(
            _date.format(person.createdAt.toLocal()),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashText.body.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          ToneChip(
            label: sentenceCase(status.label),
            tone: _statusTone(status),
          ),
          _RowMenu(person: person, isSelf: isSelf),
        ],
      ),
    );
  }
}

/// A role in its own colours, in the Dashboard's chip.
class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = _roleColours(role);
    return Container(
      height: DashMetrics.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: DashMetrics.chipPadding),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(DashMetrics.chipHeight / 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: DashMetrics.statusDot - 2,
            height: DashMetrics.statusDot - 2,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              role.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashText.meta.copyWith(
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _RowAction { edit, toggleStatus, approve, decline, resetPassword }

/// Edit details, Deactivate or Reactivate, Send password reset. A pending
/// sign-up (3.A) offers Approve and Decline in place of the status
/// toggle. No Delete (2026-11-26): an account is deactivated, so the
/// reports and work it did keep its name.
class _RowMenu extends ConsumerWidget {
  const _RowMenu({required this.person, required this.isSelf});

  final AppUser person;
  final bool isSelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = person.accountStatus == AccountStatus.active;
    final pending = person.accountStatus == AccountStatus.pending;
    final muted = DashColors.toneInk(DashTone.ended);

    void run(_RowAction action) => switch (action) {
      _RowAction.edit => showEditAccountDialog(
        context,
        person: person,
        isSelf: isSelf,
      ),
      _RowAction.toggleStatus => confirmStatusChange(
        context,
        ref,
        person: person,
        to: active ? AccountStatus.inactive : AccountStatus.active,
      ),
      _RowAction.approve => confirmApproval(context, ref, person: person),
      _RowAction.decline => confirmStatusChange(
        context,
        ref,
        person: person,
        to: AccountStatus.inactive,
      ),
      _RowAction.resetPassword => sendPasswordReset(
        context,
        ref,
        person: person,
      ),
    };

    Widget item(
      String label,
      IconData icon,
      _RowAction action, {
      DashTone tone = DashTone.ended,
      String? reason,
    }) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      leadingIcon: Icon(
        icon,
        size: 16,
        color: reason == null ? DashColors.toneInk(tone) : muted,
      ),
      onPressed: reason == null ? () => run(action) : null,
      child: SizedBox(
        width: 220,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            if (reason != null) ...[
              const SizedBox(height: 2),
              Text(reason, style: DashText.caption, maxLines: 2),
            ],
          ],
        ),
      ),
    );

    return MenuAnchor(
      style: barPopoverStyle(),
      menuChildren: [
        item('Edit details', Icons.edit_outlined, _RowAction.edit),
        if (pending) ...[
          item(
            'Approve',
            Icons.check_circle_outline,
            _RowAction.approve,
            tone: DashTone.done,
          ),
          item(
            'Decline',
            Icons.block_outlined,
            _RowAction.decline,
            tone: DashTone.danger,
          ),
        ] else
          item(
            active ? 'Deactivate' : 'Reactivate',
            active ? Icons.person_off_outlined : Icons.person_outline,
            _RowAction.toggleStatus,
            tone: active ? DashTone.danger : DashTone.done,
            // Your own account cannot be deactivated from here — nor, by
            // the security rules, from anywhere.
            reason: isSelf && active
                ? 'You cannot deactivate your own account.'
                : null,
          ),
        item(
          'Send password reset',
          Icons.lock_reset_outlined,
          _RowAction.resetPassword,
        ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Account actions',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        style: reportsDeskToolbarButtonStyle(selected: controller.isOpen)
            .copyWith(
              minimumSize: const WidgetStatePropertyAll(
                Size(
                  ReportsDeskMetrics.toolbarHeight,
                  ReportsDeskMetrics.toolbarHeight,
                ),
              ),
              padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            ),
        icon: ShellIcon(ShellIcons.more, size: 16, color: muted),
      ),
    );
  }
}

/// "Rows: 10": how many accounts a page shows.
class _PageSizeMenu extends StatelessWidget {
  const _PageSizeMenu({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  static const List<int> _sizes = [10, 25, 50];

  @override
  Widget build(BuildContext context) => MenuAnchor(
    style: barPopoverStyle(),
    alignmentOffset: const Offset(0, 4),
    menuChildren: [
      for (final size in _sizes)
        MenuItemButton(
          style: reportsDeskMenuItemStyle(),
          trailingIcon: size == value
              ? ShellIcon(
                  ShellIcons.done,
                  size: 16,
                  color: DashColors.focusRing,
                )
              : const SizedBox(width: 16),
          onPressed: () => onChanged(size),
          child: SizedBox(width: 96, child: Text('$size per page')),
        ),
    ],
    builder: (context, controller, _) => SizedBox(
      key: const ValueKey('page-size-picker'),
      height: 32 * _px,
      child: OutlinedButton(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        style: reportsDeskToolbarButtonStyle().copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(0, 32 * _px)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Rows: $value', style: DashText.meta),
            const SizedBox(width: 4),
            ShellIcon(
              ShellIcons.chevronDown,
              size: 12,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ],
        ),
      ),
    ),
  );
}

// --- what the roles mean ---------------------------------------------------

/// What each role does and what each status means: the old legend, in
/// words rather than dots.
class _RoleGuide extends StatelessWidget {
  const _RoleGuide();

  static const Map<UserRole, String> _roles = {
    UserRole.requestor:
        'Files damage reports and follows them from their phone.',
    UserRole.maintenancePersonnel:
        'Takes work orders, records materials and submits accomplishment '
        'reports from their phone.',
    UserRole.admin:
        'Runs this console: reviews reports, assigns work and manages '
        'accounts.',
  };

  static const Map<AccountStatus, String> _statuses = {
    AccountStatus.pending: 'Signed up and waiting for approval.',
    AccountStatus.active: 'Can sign in.',
    AccountStatus.inactive: 'Deactivated or declined; cannot sign in.',
  };

  @override
  Widget build(BuildContext context) {
    Widget entry(Widget chip, String text) => Padding(
      padding: const EdgeInsets.only(bottom: DashMetrics.controlGap + 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132 * _px,
            child: Align(alignment: Alignment.centerLeft, child: chip),
          ),
          const SizedBox(width: DashMetrics.controlGap),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(text, style: DashText.body),
            ),
          ),
        ],
      ),
    );

    final roles = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: role, value: text) in _roles.entries)
          entry(_RoleChip(role: role), text),
      ],
    );
    final statuses = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: status, value: text) in _statuses.entries)
          entry(
            ToneChip(
              label: sentenceCase(status.label),
              tone: _statusTone(status),
            ),
            text,
          ),
      ],
    );

    return DashboardCard(
      title: 'Roles and statuses',
      subtitle: 'What each account can do, and whether it can sign in.',
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= 760
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: roles),
                  const SizedBox(width: DashMetrics.gutter * 2),
                  Expanded(flex: 5, child: statuses),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  roles,
                  const SizedBox(height: DashMetrics.bodyGap),
                  statuses,
                ],
              ),
      ),
    );
  }
}
