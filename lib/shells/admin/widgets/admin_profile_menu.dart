import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../console_account.dart';
import '../shell/account_menu.dart';
import '../shell/bar_controls.dart';
import '../shell/shell_icon.dart';
import '../shell/sidebar_user_tile.dart' show ConsoleAvatar;

/// The top bar's account button (restyled 2026-12-04): the signed-in
/// person's initials on the gold circle and, where the bar has room,
/// their name and role beside it, then a chevron that says it opens. It
/// opens the account menu ([AccountMenuAnchor]), the same one the
/// sidebar's user block opens: who is signed in, My profile, Change
/// password, Settings, Help, the theme, and Logout, which asks first.
///
/// No Account Settings entry: the system has no account settings to open.
/// An account's name, department and contact number are kept by an
/// administrator in User Accounts. Settings here is the system's
/// Settings page, the same one the sidebar opens.
class AdminProfileMenu extends ConsumerWidget {
  const AdminProfileMenu({
    required this.user,
    required this.onSignOut,
    super.key,
    this.size = BarMetrics.avatar,
    this.compact = false,
    this.showName = false,
  });

  final AuthUser? user;

  /// Ends the session. Called once the person has confirmed.
  final Future<void> Function() onSignOut;

  /// The circle's diameter.
  final double size;

  /// The circle alone, without the chevron: the narrowest bar.
  final bool compact;

  /// The name and role beside the circle, where the bar has room.
  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The one account the sidebar shows too: the same name, role and
    // initials in both places.
    final account = ref.watch(consoleAccountProvider);
    return AccountMenuAnchor(
      onSignOut: onSignOut,
      edge: PopoverEdge.end,
      builder: (context, open, toggle) => Tooltip(
        message: 'Account',
        child: Semantics(
          button: true,
          expanded: open,
          child: BarPressable(
            onPressed: toggle,
            builder: (context, hovered, focused) => AnimatedContainer(
              duration: motionDuration(context, ShellMetrics.stateDuration),
              // At least the bar's control height, taller when the
              // browser's text is set larger: the name and role are two
              // lines, and at 110% they no longer fitted 40px (2026-12-05).
              constraints: const BoxConstraints(minHeight: BarMetrics.control),
              padding: EdgeInsetsDirectional.only(
                start: BarMetrics.accountPadding,
                end: compact ? BarMetrics.accountPadding : BarMetrics.iconGap,
              ),
              decoration: BoxDecoration(
                color: open
                    ? BarColors.pressed
                    : hovered
                    ? BarColors.hover
                    : Colors.transparent,
                borderRadius: const BorderRadius.all(
                  Radius.circular(BarMetrics.controlRadius),
                ),
              ),
              foregroundDecoration: focusRing(
                focused: focused,
                radius: BarMetrics.controlRadius,
                color: BarColors.focusRing,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConsoleAvatar(initials: account.initials, size: size),
                  if (showName) ...[
                    const SizedBox(width: BarMetrics.iconGap),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: BarMetrics.accountNameWidth,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account.name,
                            style: BarText.rowTitleStrong,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (account.role.isNotEmpty)
                            Text(
                              account.role,
                              style: BarText.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (!compact) ...[
                    const SizedBox(width: BarMetrics.iconGapTight),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: motionDuration(
                        context,
                        ShellMetrics.stateDuration,
                      ),
                      child: ShellIcon(
                        ShellIcons.chevronDown,
                        size: BarMetrics.iconSmall,
                        color: hovered || open
                            ? BarColors.iconActive
                            : BarColors.icon,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
