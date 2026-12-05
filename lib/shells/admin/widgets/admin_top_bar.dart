import 'package:material_ui/material_ui.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/theme/shell_tokens.dart';
import '../onboarding_tour.dart';
import '../shell/bar_breadcrumb.dart';
import '../shell/bar_controls.dart';
import '../shell/bar_date_chip.dart';
import '../shell/bar_export_menu.dart';
import '../shell/bar_help_menu.dart';
import 'admin_bell_menu.dart';
import 'admin_global_search.dart';
import 'admin_profile_menu.dart';

/// The console's top bar (redesigned 2026-12-04), at the head of the
/// inset panel: 64 tall on the panel's surface, a 1px rule under it and,
/// once the page scrolls, a shadow (the shell's).
///
/// At the left, where the page is: the sidebar's group, then the page's
/// name ([PageBreadcrumb]), and the page's own controls ([pageControls]:
/// Analytics' period and year). At the right: the search field with its
/// "/" key cap, today's date with a calendar, Export data, the bell and
/// Help, a thin rule, and the account button.
///
/// Short of room, the controls give way in turn rather than shrink: the
/// account keeps its avatar, then the date its icon and the search
/// narrows, then the search and Export keep only their icons. The
/// narrowest console, with the sidebar in a drawer, opens it from a menu
/// button at the bar's start. The phone apps have their own bars and
/// never show this one.
///
/// Export Data downloads the Analytics reports from any page (2.C). The
/// design's Report New Damage button was removed (Chris, 2026-11-25):
/// filing a report is a faculty and staff function (manuscript §1.5),
/// done from the mobile app.
class AdminTopBar extends StatelessWidget {
  const AdminTopBar({
    required this.pageTitle,
    required this.unreadNotifications,
    required this.user,
    required this.onSignOut,
    super.key,
    this.trail = const [],
    this.pageControls,
    this.showMenuButton = false,
  });

  /// The page's own name, the breadcrumb's last step.
  final String pageTitle;

  /// The breadcrumb's steps before it.
  final List<BarCrumb> trail;

  /// Drives the count on the bell. Zero hides it.
  final int unreadNotifications;

  /// Who is signed in, for the account menu at the right.
  final AuthUser? user;

  /// Ends the session, once Logout in the account menu is confirmed.
  final Future<void> Function() onSignOut;

  /// A page's own control, after the page's name.
  final Widget? pageControls;

  /// On the narrowest console the sidebar is a drawer, opened from here.
  final bool showMenuButton;

  static const double height = BarMetrics.height;

  @override
  Widget build(BuildContext context) => Material(
    color: BarColors.surface,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: BarColors.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => _row(
          _BarTier.of(
            constraints.maxWidth -
                (pageControls == null ? 0 : BarMetrics.pageControlsRoom),
            drawer: showMenuButton,
          ),
        ),
      ),
    ),
  );

  Widget _row(_BarTier tier) {
    final padding = tier.index >= _BarTier.compact.index
        ? BarMetrics.paddingCompact
        : BarMetrics.padding;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: showMenuButton ? BarMetrics.gap : padding,
        end: padding,
      ),
      child: Row(
        children: [
          if (showMenuButton) ...[
            const _MenuButton(),
            const SizedBox(width: BarMetrics.iconGapTight),
          ],
          Expanded(
            child: PageBreadcrumb(
              title: pageTitle,
              trail: tier == _BarTier.drawer ? const [] : trail,
            ),
          ),
          if (pageControls case final controls?) ...[
            const SizedBox(width: BarMetrics.groupGap),
            // Never more than the room left: scaled down, not cut, on a
            // window too narrow for them.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: controls,
              ),
            ),
          ],
          const SizedBox(width: BarMetrics.groupGap),
          // No Report New Damage (removed 2026-11-25): reports are filed
          // by faculty and staff from the phone app.
          switch (tier) {
            _BarTier.wide => const AdminGlobalSearch(),
            _BarTier.medium || _BarTier.narrow => const AdminGlobalSearch(
              width: BarMetrics.searchWidthCompact,
            ),
            _ => const AdminGlobalSearch(iconOnly: true),
          },
          if (tier != _BarTier.drawer) ...[
            const SizedBox(width: BarMetrics.gap),
            BarDateChip(iconOnly: tier.index >= _BarTier.narrow.index),
          ],
          const SizedBox(width: BarMetrics.gap),
          BarExportMenu(iconOnly: tier.index >= _BarTier.compact.index),
          const SizedBox(width: BarMetrics.gap),
          AdminBellMenu(unreadCount: unreadNotifications),
          if (tier != _BarTier.drawer) ...[
            const SizedBox(width: BarMetrics.iconGapTight),
            // What the first-time tour points at (2026-12-02).
            KeyedSubtree(key: TourTargets.help, child: const BarHelpMenu()),
          ],
          const SizedBox(width: BarMetrics.gap),
          if (tier != _BarTier.drawer) ...[
            const _Rule(),
            const SizedBox(width: BarMetrics.gap),
          ],
          AdminProfileMenu(
            user: user,
            onSignOut: onSignOut,
            showName: tier == _BarTier.wide,
            compact: tier == _BarTier.drawer,
          ),
        ],
      ),
    );
  }
}

/// How much room the bar has, roomiest first.
enum _BarTier {
  wide,
  medium,
  narrow,
  compact,
  drawer;

  static _BarTier of(double width, {required bool drawer}) {
    if (drawer) return _BarTier.drawer;
    if (width >= BarMetrics.wide) return _BarTier.wide;
    if (width >= BarMetrics.medium) return _BarTier.medium;
    if (width >= BarMetrics.narrow) return _BarTier.narrow;
    return _BarTier.compact;
  }
}

/// The thin rule between the actions and the account.
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => Container(
    width: BarMetrics.rule,
    height: BarMetrics.ruleHeight,
    color: BarColors.border,
  );
}

/// Opens the drawer that holds the sidebar on the narrowest console.
class _MenuButton extends StatelessWidget {
  const _MenuButton();

  @override
  Widget build(BuildContext context) => BarIconButton(
    icon: ShellIcons.menu,
    tooltip: 'Open navigation',
    onPressed: () => Scaffold.of(context).openDrawer(),
  );
}
