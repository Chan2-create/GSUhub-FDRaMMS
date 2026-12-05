import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';
import '../console_account.dart';
import 'account_menu.dart';
import 'shell_icon.dart';

/// Who is signed in, at the foot of the sidebar (2026-12-04): a rounded
/// tile, faintly set off from the canvas in either theme ([SidebarColors]), with their initials and, open,
/// their name and role, and up-and-down chevrons that say it opens a
/// menu. The menu opens upward, with the header menu's entries and its
/// one sign-out. Folded, the avatar alone. The tooltip carries the whole
/// name, address and role, which the tile may cut off.
class SidebarUserTile extends ConsumerStatefulWidget {
  const SidebarUserTile({
    required this.labelOpacity,
    this.onSignOut,
    this.showLabel = true,
    super.key,
  });

  /// Ends the session once Logout is confirmed. Null leaves the tile a
  /// plain label, with no menu.
  final Future<void> Function()? onSignOut;

  final Animation<double> labelOpacity;
  final bool showLabel;

  /// What follows the avatar in the open sidebar.
  static const double revealWidth =
      ShellMetrics.sidebarWidth -
      2 * ShellMetrics.userInset -
      2 * ShellMetrics.userPadding -
      ShellMetrics.avatarSize;

  @override
  ConsumerState<SidebarUserTile> createState() => _SidebarUserTileState();
}

class _SidebarUserTileState extends ConsumerState<SidebarUserTile> {
  bool _hovered = false;
  bool _focused = false;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(ShellMetrics.userRadius),
  );

  Widget _tile(VoidCallback? onTap, String? initials, ConsoleAccount account) {
    final content = Row(
      children: [
        ConsoleAvatar(initials: initials),
        if (widget.showLabel)
          Expanded(
            child: SidebarReveal(
              openWidth: SidebarUserTile.revealWidth,
              opacity: widget.labelOpacity,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: ShellMetrics.userGap,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account.name,
                            style: SidebarText.userName,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (account.role.isNotEmpty)
                            Text(
                              account.role,
                              style: SidebarText.userRole,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    if (onTap != null)
                      ShellIcon(
                        ShellIcons.account,
                        color: SidebarColors.subtle,
                        size: ShellMetrics.iconSizeSmall,
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    return Semantics(
      button: onTap != null,
      label: onTap == null ? null : 'Account menu',
      child: InkWell(
        onTap: onTap,
        onHover: onTap == null
            ? null
            : (hovered) {
                if (_hovered != hovered) setState(() => _hovered = hovered);
              },
        onFocusChange: (focused) {
          final ring = focused && keyboardFocus;
          if (_focused != ring) setState(() => _focused = ring);
        },
        mouseCursor: onTap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        borderRadius: _radius,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: SidebarColors.splash,
        child: AnimatedContainer(
          duration: ShellMetrics.stateDuration,
          curve: Curves.easeOut,
          height: ShellMetrics.userTileHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: ShellMetrics.userPadding,
          ),
          decoration: BoxDecoration(
            color: _hovered ? SidebarColors.raised : SidebarColors.hover,
            borderRadius: _radius,
          ),
          foregroundDecoration: focusRing(
            focused: _focused,
            radius: ShellMetrics.userRadius,
            color: SidebarColors.focusRing,
          ),
          child: content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(consoleAccountProvider);
    final signOut = widget.onSignOut;

    final Widget trigger = signOut == null
        ? _tile(null, account.initials, account)
        : AccountMenuAnchor(
            onSignOut: signOut,
            builder: (context, open, toggle) =>
                _tile(toggle, account.initials, account),
          );

    return Padding(
      padding: const EdgeInsets.all(ShellMetrics.userInset),
      child: Tooltip(
        message: account.whole,
        positionDelegate: widget.showLabel ? null : besideRail,
        child: trigger,
      ),
    );
  }
}

/// The signed-in person's initials on the logo's gold, or the generic
/// figure while their profile loads.
class ConsoleAvatar extends StatelessWidget {
  const ConsoleAvatar({
    required this.initials,
    this.size = ShellMetrics.avatarSize,
    super.key,
  });

  final String? initials;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: ShellColors.avatarFill,
      shape: BoxShape.circle,
    ),
    child: switch (initials) {
      final letters? => Text(letters, style: ShellText.avatar),
      null => const ShellIcon(
        ShellIcons.user,
        color: ShellColors.avatarInk,
        size: ShellMetrics.iconSizeSmall,
      ),
    },
  );
}
