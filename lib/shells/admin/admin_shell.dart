import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/breakpoints.dart';
import '../../core/di/service_providers.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/shell_tokens.dart';
import '../../core/utils/display_id.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/offline_banner.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/dashboard/presentation/dashboard_providers.dart';
import '../../features/notifications/presentation/nav_badges.dart';
import '../page_refresh.dart';
import 'command_palette.dart';
import 'console_shortcuts.dart';
import 'onboarding_tour.dart';
import 'shell/bar_breadcrumb.dart';
import 'shell/scroll_shadow_frame.dart';
import 'shell/sidebar_controls.dart';
import 'sidebar_collapse.dart';
import 'widgets/admin_footer.dart';
import 'widgets/admin_nav_items.dart';
import 'widgets/admin_sidebar.dart';
import 'widgets/admin_top_bar.dart';
import 'widgets/first_load_bar.dart';

/// Chrome around every admin screen (inset layout, 2026-12-04): the
/// sidebar straight on a navy canvas, and beside it one rounded panel,
/// inset from the window's other edges, holding the top bar over the
/// routed page. A phone-width window keeps the plain layout, the sidebar
/// in a drawer behind the top bar's menu button.
///
/// 1.A left this as a bare router outlet; 2.A gives it the real layout.
class AdminShell extends ConsumerWidget {
  const AdminShell({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The router's real path (2026-11-26): a page pushed over a module
    // must not leave the sidebar on the module beneath it.
    final location = currentRoutePath(
      context,
      fallback: GoRouterState.of(context).matchedLocation,
    );
    final user = ref.watch(authStateProvider).value;

    final unread = user == null
        ? 0
        : ref
                  .watch(unreadNotificationCountProvider(user.uid))
                  .value
                  ?.fold((count) => count, (_) => 0) ??
              0;

    // As drawn above Breakpoints.expanded; an icon rail on a tablet or a
    // small laptop; a drawer behind the top bar's menu button on a phone.
    final width = Breakpoints.widthOf(context);
    final drawer = width < Breakpoints.compact;
    // Where the full sidebar fits, the administrator may fold it to its
    // icons (2026-12-01), remembered per browser.
    final roomy = width >= Breakpoints.expanded;
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final rail = !drawer && (!roomy || collapsed);
    // Logout is in the account menu (2026-12-04), which asks first.
    Future<void> signOut() async {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) context.go(RoutePaths.adminLogin);
    }

    // Folds the sidebar to its icons, or opens it again (2026-12-01);
    // none where the window leaves no choice (the rail on a tablet, the
    // drawer on a phone).
    final toggle = roomy && !drawer
        ? ref.read(sidebarCollapsedProvider.notifier).toggle
        : null;

    AdminSidebar sidebar({bool rail = false}) => AdminSidebar(
      currentLocation: location,
      user: user,
      rail: rail,
      onSignOut: signOut,
      // Each item's unread notices, as a number; opening it reads them
      // (2026-11-26).
      badges: badgeCountsOf(unreadNoticesOf(ref), adminSectionOf),
    );

    // The top bar over the page, in the inset panel beside the sidebar
    // (2026-12-04). No gold rule: the panel's edge is the edge.
    final crumbs = breadcrumbFor(location);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminTopBar(
          pageTitle: crumbs.title,
          trail: crumbs.trail,
          unreadNotifications: unread,
          user: user,
          onSignOut: signOut,
          showMenuButton: drawer,
          // Analytics' period and months sit in its page header since
          // 2026-12-05, as the Dashboard's period does.
        ),
        // Offline, or the live channel down a while (2026-12-02): the
        // phone apps' banner, across the whole console.
        const OfflineBanner(watchLiveSync: true),
        // A container of its own, so the page route's modal barrier hides
        // nothing outside it: without one, screen readers lost the sidebar
        // and the top bar.
        Expanded(
          // The top bar's shadow, once the page is scrolled (2026-12-04).
          child: ScrollShadowFrame(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    container: true,
                    child: NavBadgeClearer(
                      location: location,
                      sectionOf: adminSectionOf,
                      sectionFor: sectionFor,
                      child: PageRefreshFrame(
                        child: QuickFadePages(child: child),
                      ),
                    ),
                  ),
                ),
                // Over the page's top edge, so nothing moves when it
                // comes and goes.
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: FirstLoadBar(),
                ),
              ],
            ),
          ),
        ),
        const AdminFooter(),
      ],
    );

    // The browser tab names the page (2026-12-02). Reading the theme makes
    // this rebuild after the app's own title is set again on a theme
    // change, so the app's never wins.
    return Title(
      title: tabTitleFor(location),
      color: Theme.of(context).colorScheme.primary,
      // Ctrl+K, /, g d, g r, g w and ? (2026-12-02).
      child: ConsoleShortcuts(
        extraActions: () => [
          PaletteCommand(
            group: PaletteGroup.actions,
            label: 'Take the tour',
            subtitle: 'Six short steps around the console',
            icon: Icons.tour_outlined,
            keywords: 'onboarding introduction help',
            run: (context, ref) =>
                ref.read(onboardingTourProvider.notifier).start(),
          ),
        ],
        // The first-time tour over everything (2026-12-02).
        child: TourHost(
          child: Scaffold(
            // The canvas the sidebar sits on and the main panel is inset
            // into (2026-12-04): pale navy in the light theme, navy in the
            // dark. A phone-width window, with the sidebar in a drawer,
            // keeps the plain page.
            backgroundColor: drawer
                ? AppColors.pageBackground
                : SidebarColors.canvas,
            drawer: drawer
                ? Drawer(
                    // Never wider than the window less a strip to close it on;
                    // a window narrower than that strip (seen for a frame while
                    // a browser resizes) gets a zero-width drawer, not an error.
                    width: (width - 56).clamp(0.0, AdminSidebar.width),
                    shape: const RoundedRectangleBorder(),
                    child: sidebar(),
                  )
                : null,
            body: drawer
                ? main
                // The sidebar, the inset panel beside it, and the fold
                // handle on the edge between them, over both (2026-12-12).
                : SidebarEdgeLayout(
                    sidebar: KeyedSubtree(
                      key: TourTargets.sidebar,
                      child: sidebar(rail: rail),
                    ),
                    panel: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: ShellMetrics.panelInset,
                        end: ShellMetrics.panelInset,
                        bottom: ShellMetrics.panelInset,
                      ),
                      child: _InsetPanel(child: main),
                    ),
                    handle: toggle == null
                        ? null
                        : SidebarEdgeHandle(folded: rail, onPressed: toggle),
                  ),
          ),
        ),
      ),
    );
  }

  /// The browser tab's title for [location] (2026-12-02): the page, or
  /// the record's number on a report or work order page, then the app.
  static String tabTitleFor(String location) {
    final path = Uri.parse(location).path;
    String? idAfter(String prefix) {
      if (!path.startsWith('$prefix/')) return null;
      final id = path.substring(prefix.length + 1).split('/').first;
      return id.isEmpty ? null : id;
    }

    final page = switch ((
      idAfter(RoutePaths.adminReports),
      idAfter(RoutePaths.adminWorkOrders),
    )) {
      (final report?, _) => DisplayId.report(report).replaceFirst('#', ''),
      (_, final workOrder?) => DisplayId.workOrder(
        workOrder,
      ).replaceFirst('#', ''),
      _ => titleFor(path),
    };
    return page == 'GSU Administration'
        ? 'GSUhub Admin'
        : '$page · GSUhub Admin';
  }

  /// The top bar's breadcrumb for [location] (2026-12-04): the sidebar's
  /// group, then the page's name; on a report's or a work order's own
  /// page, the module as a link back, then the record's number.
  static ({List<BarCrumb> trail, String title}) breadcrumbFor(String location) {
    final path = Uri.parse(location).path;
    for (final group in adminNavGroups) {
      for (final item in group.items) {
        if (!path.startsWith(item.path)) continue;
        final rest = path.substring(item.path.length).split('/')
          ..removeWhere((part) => part.isEmpty);
        final id = rest.isEmpty ? null : rest.first;
        final record = switch (item.path) {
          _ when id == null => null,
          RoutePaths.adminReports => DisplayId.report(id),
          RoutePaths.adminWorkOrders => DisplayId.workOrder(id),
          _ => null,
        };
        return record == null
            ? (trail: [BarCrumb(group.label)], title: item.label)
            : (
                trail: [BarCrumb(group.label), BarCrumb(item.label, item.path)],
                title: record,
              );
      }
    }
    return (trail: const [], title: titleFor(path));
  }

  /// The sidebar item [location] is under, by its path, or null.
  static String? sectionFor(String location) {
    for (final group in adminNavGroups) {
      for (final item in group.items) {
        if (location == item.path || location.startsWith('${item.path}/')) {
          return item.path;
        }
      }
    }
    return null;
  }

  /// Human-readable name for a route, taken from the sidebar definition so
  /// the two can never drift apart.
  static String titleFor(String location) {
    for (final group in adminNavGroups) {
      for (final item in group.items) {
        if (location.startsWith(item.path)) return item.label;
      }
    }
    // Reached from the account menu and the header's bell, not the
    // sidebar.
    if (location.startsWith(RoutePaths.adminProfile)) return 'My profile';
    if (location.startsWith(RoutePaths.adminNotifications)) {
      return 'Notifications';
    }
    if (location.startsWith(RoutePaths.adminHelp)) return 'Help';
    return 'GSU Administration';
  }
}

/// The main area (2026-12-04): one rounded surface, inset into the navy
/// canvas, holding the top bar and the page. Its corners clip what
/// scrolls inside; its 1px edge keeps it apart from the canvas in the
/// dark theme, where the page is nearly as dark.
class _InsetPanel extends StatelessWidget {
  const _InsetPanel({required this.child});

  final Widget child;

  // A Material, not a coloured box: the page's tiles paint their ink on
  // the nearest Material, which a coloured box above it would hide.
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.pageBackground,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(
        Radius.circular(ShellMetrics.panelRadius),
      ),
      side: BorderSide(color: AppColors.border),
    ),
    child: child,
  );
}
