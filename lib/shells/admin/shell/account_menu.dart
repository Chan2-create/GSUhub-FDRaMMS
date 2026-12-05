import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/theme/theme_choice.dart';
import '../../../core/widgets/motion.dart';
import '../console_account.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/console_sign_out_dialog.dart';
import 'bar_controls.dart';
import 'shell_icon.dart';
import 'sidebar_user_tile.dart' show ConsoleAvatar;

/// What the account menu offers (2026-12-04): the top bar's account
/// button and the sidebar's user block both open it, and both run these
/// through [runAccountAction], so there is one piece of logic behind
/// each, sign-out above all.
enum AccountAction {
  profile('My profile', ShellIcons.user),
  password('Change password', ShellIcons.password),
  settings('Settings', ShellIcons.settings),
  help('Help', ShellIcons.help),
  themeLight('Light', ShellIcons.themeLight),
  themeDark('Dark', ShellIcons.themeDark),
  themeSystem('System', ShellIcons.themeSystem),
  signOut('Logout', ShellIcons.signOut);

  const AccountAction(this.label, this.icon);

  final String label;

  /// Its Lucide icon ([ShellIcons]).
  final String icon;

  /// The pages and dialogs, in the menu's order.
  static const List<AccountAction> places = [profile, password, settings, help];

  /// The three theme choices, in the menu's order.
  static const List<(ThemeChoice, AccountAction)> themes = [
    (ThemeChoice.light, themeLight),
    (ThemeChoice.dark, themeDark),
    (ThemeChoice.system, themeSystem),
  ];
}

/// Does [action]. Logout asks first, then calls [onSignOut].
Future<void> runAccountAction(
  BuildContext context,
  WidgetRef ref,
  AccountAction action,
  Future<void> Function() onSignOut,
) async {
  switch (action) {
    case AccountAction.profile:
      context.go(RoutePaths.adminProfile);
    case AccountAction.password:
      await showChangePasswordDialog(context);
    case AccountAction.settings:
      context.go(RoutePaths.adminSettings);
    case AccountAction.help:
      context.go(RoutePaths.adminHelp);
    case AccountAction.signOut:
      if (await confirmConsoleSignOut(context)) await onSignOut();
    case AccountAction.themeLight:
      ref.read(themeChoiceProvider.notifier).choose(ThemeChoice.light);
    case AccountAction.themeDark:
      ref.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
    case AccountAction.themeSystem:
      ref.read(themeChoiceProvider.notifier).choose(ThemeChoice.system);
  }
}

/// The account menu: who is signed in, with their role; their profile,
/// password, Settings and Help; the theme as a three-way switch; and
/// Logout, which asks first. [edge] lines it up under the top bar's
/// button; the sidebar's user block leaves it to the menu's own
/// placement, which opens upward at the window's foot. [builder] draws
/// what opens it.
class AccountMenuAnchor extends StatelessWidget {
  const AccountMenuAnchor({
    required this.onSignOut,
    required this.builder,
    this.edge = PopoverEdge.anchor,
    super.key,
  });

  final Future<void> Function() onSignOut;
  final PopoverEdge edge;
  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  builder;

  @override
  Widget build(BuildContext context) => BarPopover(
    width: BarMetrics.accountPanelWidth,
    edge: edge,
    panel: (context, close) =>
        _AccountPanel(onSignOut: onSignOut, close: close),
    builder: builder,
  );
}

class _AccountPanel extends ConsumerWidget {
  const _AccountPanel({required this.onSignOut, required this.close});

  final Future<void> Function() onSignOut;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(consoleAccountProvider);
    final theme = ref.watch(themeChoiceProvider);
    void run(AccountAction action) {
      close();
      runAccountAction(context, ref, action, onSignOut);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Who this is: not a choice.
        Padding(
          padding: const EdgeInsets.all(BarMetrics.popoverPadding),
          child: Row(
            children: [
              ConsoleAvatar(
                initials: account.initials,
                size: BarMetrics.avatarLarge,
              ),
              const SizedBox(width: BarMetrics.controlPadding),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      account.name,
                      style: BarText.rowTitleStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (account.email.isNotEmpty)
                      Text(
                        account.email,
                        style: BarText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (account.role.isNotEmpty) ...[
                      const SizedBox(height: BarMetrics.iconGapTight),
                      _RolePill(account.role),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const PopoverDivider(),
        for (final (i, action) in AccountAction.places.indexed)
          PopoverRow(
            autofocus: i == 0 && keyboardOpened(),
            title: action.label,
            leading: ShellIcon(
              action.icon,
              size: BarMetrics.icon,
              color: BarColors.icon,
            ),
            onTap: () => run(action),
          ),
        const PopoverDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            BarMetrics.popoverPadding,
            BarMetrics.iconGapTight,
            BarMetrics.popoverPadding,
            BarMetrics.popoverInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Theme', style: BarText.group),
              ),
              const SizedBox(height: BarMetrics.gap),
              _ThemeSwitch(chosen: theme, onChoose: run),
            ],
          ),
        ),
        const PopoverDivider(),
        PopoverRow(
          title: AccountAction.signOut.label,
          danger: true,
          leading: ShellIcon(
            AccountAction.signOut.icon,
            size: BarMetrics.icon,
            color: BarColors.danger,
          ),
          onTap: () => run(AccountAction.signOut),
        ),
        const SizedBox(height: BarMetrics.popoverInset),
      ],
    );
  }
}

/// The role, as a small pill under the email.
class _RolePill extends StatelessWidget {
  const _RolePill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: BarMetrics.kbdPadding,
      vertical: BarMetrics.rule,
    ),
    decoration: BoxDecoration(
      color: BarColors.tile,
      borderRadius: const BorderRadius.all(
        Radius.circular(BarMetrics.badgeHeight),
      ),
    ),
    child: Text(
      label,
      style: BarText.caption.copyWith(
        color: BarColors.tileIcon,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Light, dark or as the computer is set: three segments across one
/// track, the chosen one raised.
class _ThemeSwitch extends StatelessWidget {
  const _ThemeSwitch({required this.chosen, required this.onChoose});

  final ThemeChoice chosen;
  final ValueChanged<AccountAction> onChoose;

  @override
  Widget build(BuildContext context) => Container(
    height: BarMetrics.segmented,
    padding: const EdgeInsets.all(BarMetrics.segmentInset),
    decoration: BoxDecoration(
      color: BarColors.tile,
      borderRadius: const BorderRadius.all(
        Radius.circular(BarMetrics.controlRadius),
      ),
    ),
    child: Row(
      children: [
        for (final (choice, action) in AccountAction.themes)
          Expanded(
            child: _Segment(
              action: action,
              selected: choice == chosen,
              onTap: () => onChoose(action),
            ),
          ),
      ],
    ),
  );
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.action,
    required this.selected,
    required this.onTap,
  });

  final AccountAction action;
  final bool selected;
  final VoidCallback onTap;

  static const double _radius =
      BarMetrics.controlRadius - BarMetrics.segmentInset;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${action.label} theme',
    excludeSemantics: true,
    child: BarPressable(
      onPressed: onTap,
      radius: _radius,
      builder: (context, hovered, focused) => AnimatedContainer(
        duration: motionDuration(context, ShellMetrics.stateDuration),
        padding: const EdgeInsets.symmetric(
          horizontal: BarMetrics.iconGapTight,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? BarColors.surface : Colors.transparent,
          borderRadius: const BorderRadius.all(Radius.circular(_radius)),
          boxShadow: selected ? AppShadows.rest : null,
        ),
        foregroundDecoration: focusRing(
          focused: focused,
          radius: _radius,
          color: BarColors.focusRing,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShellIcon(
              action.icon,
              size: BarMetrics.iconSmall,
              color: selected || hovered
                  ? BarColors.iconActive
                  : BarColors.icon,
            ),
            const SizedBox(width: BarMetrics.iconGapTight),
            Flexible(
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BarText.caption.copyWith(
                  color: selected || hovered ? BarColors.iconActive : null,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
