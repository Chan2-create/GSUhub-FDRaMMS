import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/theme_choice.dart';
import '../../core/utils/result.dart';
import '../../features/analytics/presentation/analytics_export.dart';
import '../../features/damage_reports/data/models/damage_report.dart';
import '../../features/damage_reports/presentation/report_providers.dart';
import '../../features/dashboard/presentation/dashboard_layout.dart';
import '../../features/facilities/data/models/building.dart';
import '../../features/facilities/presentation/facility_directory.dart';
import '../../features/user_management/data/models/app_user.dart';
import '../../features/user_management/presentation/personnel_directory_providers.dart';
import '../../features/work_orders/data/models/work_order.dart';
import '../../features/work_orders/presentation/work_order_providers.dart';
import 'global_search.dart';
import 'widgets/admin_nav_items.dart';
import 'widgets/change_password_dialog.dart';

/// What the command palette lists a command under.
enum PaletteGroup {
  pages('Go to'),
  actions('Actions'),
  records('Records');

  const PaletteGroup(this.label);

  final String label;
}

/// One thing the palette can do (2026-12-02).
class PaletteCommand {
  const PaletteCommand({
    required this.group,
    required this.label,
    required this.icon,
    required this.run,
    this.subtitle,
    this.keywords = '',
  });

  final PaletteGroup group;
  final String label;
  final String? subtitle;
  final IconData icon;

  /// Other words it answers to.
  final String keywords;

  /// What it does; the palette has closed by then.
  final void Function(BuildContext context, WidgetRef ref) run;

  bool matches(String term) {
    if (term.isEmpty) return true;
    final haystack = '$label $keywords ${subtitle ?? ''}'.toLowerCase();
    return term.split(RegExp(r'\s+')).every(haystack.contains);
  }
}

/// The pages the palette goes to: every enabled sidebar item, and the
/// pages reached from the header.
List<PaletteCommand> palettePages() => [
  for (final group in adminNavGroups)
    for (final item in group.items)
      if (item.isEnabled)
        PaletteCommand(
          group: PaletteGroup.pages,
          label: 'Go to ${item.label}',
          icon: item.fallbackIcon ?? Icons.arrow_forward_rounded,
          // The reports page was Damage Reports until 2026-12-16; the old
          // name still finds it.
          keywords: item.path == RoutePaths.adminReports
              ? '${group.label} damage reports'
              : group.label,
          run: (context, ref) => context.go(item.path),
        ),
  for (final (label, path, icon) in const [
    (
      'Notifications',
      RoutePaths.adminNotifications,
      Icons.notifications_none_rounded,
    ),
    ('My profile', RoutePaths.adminProfile, Icons.person_outline_rounded),
    ('Help', RoutePaths.adminHelp, Icons.help_outline_rounded),
  ])
    PaletteCommand(
      group: PaletteGroup.pages,
      label: 'Go to $label',
      icon: icon,
      run: (context, ref) => context.go(path),
    ),
];

/// The actions the palette runs: only what an administrator can do from
/// the console. Filing a report is not here: reports come from the
/// faculty app. The Analytics export is here for every page; its button
/// is on the Analytics page (2026-12-09).
List<PaletteCommand> paletteActions({
  VoidCallback? showShortcuts,
  List<PaletteCommand> extra = const [],
}) => [
  for (final format in ExportFormat.values)
    PaletteCommand(
      group: PaletteGroup.actions,
      label: 'Export analytics as ${format.label}',
      subtitle: 'The Analytics period\'s figures and reports',
      icon: Icons.download_rounded,
      keywords: 'download report file',
      run: (context, ref) => ref
          .read(analyticsExportControllerProvider)
          .export(context, format: format),
    ),
  PaletteCommand(
    group: PaletteGroup.actions,
    label: 'Edit dashboard',
    subtitle: 'Show, hide and reorder its widgets',
    icon: Icons.dashboard_customize_rounded,
    keywords: 'arrange layout widgets',
    run: (context, ref) {
      ref.read(dashboardEditingProvider.notifier).set(editing: true);
      context.go(RoutePaths.adminDashboard);
    },
  ),
  PaletteCommand(
    group: PaletteGroup.actions,
    label: 'Change password',
    icon: Icons.lock_outline_rounded,
    keywords: 'account security',
    run: (context, ref) => showChangePasswordDialog(context),
  ),
  for (final choice in ThemeChoice.values)
    PaletteCommand(
      group: PaletteGroup.actions,
      label: 'Use the ${choice.label.toLowerCase()} theme',
      icon: choice.icon,
      keywords: 'appearance dark mode light mode',
      run: (context, ref) =>
          ref.read(themeChoiceProvider.notifier).choose(choice),
    ),
  if (showShortcuts != null)
    PaletteCommand(
      group: PaletteGroup.actions,
      label: 'Show keyboard shortcuts',
      icon: Icons.keyboard_rounded,
      keywords: 'keys help',
      run: (context, ref) => showShortcuts(),
    ),
  ...extra,
];

/// Opens the command palette over the console (2026-12-02): one box that
/// goes to a page, runs an action, or finds a record.
///
/// [hostRef] runs the chosen command: the palette's own is gone once it
/// closes, and a command may still be at work then (an export).
Future<void> showCommandPalette(
  BuildContext context, {
  WidgetRef? hostRef,
  VoidCallback? showShortcuts,
  List<PaletteCommand> extraActions = const [],
}) => showDialog<void>(
  context: context,
  barrierColor: const Color(0x66000000),
  builder: (_) => CommandPalette(
    hostRef: hostRef,
    showShortcuts: showShortcuts,
    extraActions: extraActions,
  ),
);

class CommandPalette extends ConsumerStatefulWidget {
  const CommandPalette({
    super.key,
    this.hostRef,
    this.showShortcuts,
    this.extraActions = const [],
  });

  final WidgetRef? hostRef;
  final VoidCallback? showShortcuts;
  final List<PaletteCommand> extraActions;

  static const Key fieldKey = ValueKey('command-palette-field');

  @override
  ConsumerState<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends ConsumerState<CommandPalette> {
  final _query = TextEditingController();
  int _selected = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<T> _value<T>(AsyncValue<Result<List<T>>> value) => switch (value) {
    AsyncData(value: Success(:final value)) => value,
    _ => const [],
  };

  List<PaletteCommand> _commands() {
    final term = _query.text.trim().toLowerCase();
    final fixed = [
      ...palettePages(),
      ...paletteActions(
        showShortcuts: widget.showShortcuts,
        extra: widget.extraActions,
      ),
    ].where((command) => command.matches(term));
    final records = searchConsole(
      term,
      reports: _value<DamageReport>(ref.watch(reportsStreamProvider)),
      workOrders: _value<WorkOrder>(ref.watch(workOrdersStreamProvider)),
      buildings: _value<Building>(ref.watch(buildingsProvider)),
      personnel: _value<AppUser>(ref.watch(activeStaffProvider)),
      perGroup: 4,
    );
    return [
      ...fixed,
      for (final hit in records)
        PaletteCommand(
          group: PaletteGroup.records,
          label: hit.title,
          subtitle:
              hit.group.label +
              (hit.subtitle.isEmpty ? '' : ' · ${hit.subtitle}'),
          icon: switch (hit.group) {
            SearchGroup.reports => Icons.report_rounded,
            SearchGroup.workOrders => Icons.build_rounded,
            SearchGroup.buildings => Icons.apartment_rounded,
            SearchGroup.people => Icons.person_outline_rounded,
          },
          run: (context, ref) {
            if (hit.personnelSearch case final name?) {
              ref.read(personnelDirectoryViewProvider.notifier).setSearch(name);
            }
            context.go(hit.path);
          },
        ),
    ];
  }

  void _run(PaletteCommand command) {
    // The console's navigator, not the palette's dialog, runs it.
    final host = Navigator.of(context, rootNavigator: true).context;
    final runner = widget.hostRef ?? ref;
    Navigator.of(context).pop();
    command.run(host, runner);
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
    List<PaletteCommand> commands,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(
        () => _selected = commands.isEmpty
            ? 0
            : (_selected + 1) % commands.length,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      setState(
        () => _selected = commands.isEmpty
            ? 0
            : (_selected - 1 + commands.length) % commands.length,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (commands.isNotEmpty) {
        _run(commands[_selected.clamp(0, commands.length - 1)]);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final commands = _commands();
    final selected = commands.isEmpty
        ? -1
        : _selected.clamp(0, commands.length - 1);
    final rows = <Widget>[];
    PaletteGroup? group;
    for (final (i, command) in commands.indexed) {
      if (command.group != group) {
        group = command.group;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(group.label, style: AppType.bodySmall),
          ),
        );
      }
      rows.add(
        ListTile(
          dense: true,
          selected: i == selected,
          selectedTileColor: AppColors.primary.withValues(alpha: 0.12),
          leading: Icon(command.icon, size: 20),
          title: Text(
            command.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: command.subtitle == null
              ? null
              : Text(
                  command.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          onTap: () => _run(command),
        ),
      );
    }

    return Dialog(
      alignment: const Alignment(0, -0.6),
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Focus(
                onKeyEvent: (node, event) => _onKey(node, event, commands),
                child: TextField(
                  key: CommandPalette.fieldKey,
                  controller: _query,
                  autofocus: true,
                  onChanged: (_) => setState(() => _selected = 0),
                  decoration: const InputDecoration(
                    hintText:
                        'Go to a page, run an action, or find a report, work '
                        'order, building or person',
                    prefixIcon: Icon(Icons.search_rounded),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: commands.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Nothing matches "${_query.text.trim()}". Try a page '
                        'name, or a report or work-order number.',
                        style: AppType.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: rows,
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '↑ ↓ to choose · Enter to open · Esc to close',
                style: AppType.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
