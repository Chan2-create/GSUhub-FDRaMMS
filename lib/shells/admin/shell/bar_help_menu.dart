import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/theme/shell_tokens.dart';
import '../console_shortcuts.dart';
import '../onboarding_tour.dart';
import 'bar_controls.dart';

/// Help (2026-12-04): the question mark opens the three ways the console
/// explains itself: the Help page's guides, the list of keyboard
/// shortcuts (also behind "?"), and the first-time tour, again.
class BarHelpMenu extends ConsumerWidget {
  const BarHelpMenu({
    this.edge = PopoverEdge.end,
    this.trigger = barIconTrigger,
    super.key,
  });

  /// Where the panel opens: under the top bar's button by default.
  final PopoverEdge edge;

  /// What draws the question mark.
  final PopoverTrigger trigger;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BarPopover(
    width: BarMetrics.helpPanelWidth,
    edge: edge,
    panel: (context, close) => Padding(
      padding: const EdgeInsets.symmetric(vertical: BarMetrics.popoverInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PopoverRow(
            autofocus: keyboardOpened(),
            title: 'Help center',
            caption: 'Guides to each part of the console',
            leading: const IconTile(ShellIcons.guides),
            onTap: () {
              close();
              context.go(RoutePaths.adminHelp);
            },
          ),
          PopoverRow(
            title: 'Keyboard shortcuts',
            caption: 'Keys for search and pages',
            leading: const IconTile(ShellIcons.shortcuts),
            trailing: const Kbd('?'),
            onTap: () {
              close();
              showShortcutList(context);
            },
          ),
          PopoverRow(
            title: 'Take the tour',
            caption: 'Six short steps around the console',
            leading: const IconTile(ShellIcons.tour),
            onTap: () {
              close();
              ref.read(onboardingTourProvider.notifier).start();
            },
          ),
        ],
      ),
    ),
    builder: (context, open, toggle) => trigger(
      context,
      icon: ShellIcons.help,
      tooltip: 'Help',
      open: open,
      onPressed: toggle,
    ),
  );
}
