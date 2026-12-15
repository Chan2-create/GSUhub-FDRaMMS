import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/shell_tokens.dart';
import 'package:gsuhub/shells/admin/admin_shell.dart';
import 'package:gsuhub/shells/admin/shell/bar_controls.dart';
import 'package:gsuhub/shells/admin/shell/sidebar_brand.dart';
import 'package:gsuhub/shells/admin/widgets/admin_nav_items.dart';
import 'package:gsuhub/shells/admin/widgets/admin_sidebar.dart';
import 'package:gsuhub/shells/admin/widgets/admin_top_bar.dart';

import '../support/fake_admin_backend.dart';

/// Admin layout chrome (Objective 2.A): sidebar, navigation and sign-out.
void main() {
  late FakeAuthService auth;
  late GoRouter router;

  setUp(() => auth = FakeAuthService(user: fakeAdminUser));

  Future<void> pumpShell(
    WidgetTester tester, {
    String at = RoutePaths.adminDashboard,
  }) async {
    tester.view
      ..physicalSize = const Size(1440, 1400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: at,
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      fakeAdminScope(
        authService: auth,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  String currentPath() => router.routerDelegate.currentConfiguration.uri.path;

  group('sidebar', () {
    testWidgets('reaches screen readers, not only the page beside it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, at: RoutePaths.adminReports);

      // Each page's route draws a modal barrier, which drops from the
      // semantics tree everything painted before it in the same container.
      // Without a container of the page area's own, that was the whole
      // shell: sidebar and top bar went unread (found during 4.C).
      expect(find.bySemanticsLabel('Settings'), findsOneWidget);
      expect(find.bySemanticsLabel(SidebarBrand.logoLabel), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('lists every navigation destination', (tester) async {
      await pumpShell(tester);

      expect(
        find.image(const AssetImage(SidebarBrand.wordmarkAsset)),
        findsOneWidget,
      );
      for (final group in adminNavGroups) {
        expect(
          // Sentence case since 2026-12-04. In the sidebar: the top bar's
          // breadcrumb names the open page's group too.
          find.descendant(
            of: find.byType(AdminSidebar),
            matching: find.text(group.label),
          ),
          findsOneWidget,
          reason: 'group ${group.label} missing',
        );
        for (final item in group.items) {
          expect(
            find.text(item.label),
            findsWidgets,
            reason: 'nav item ${item.label} missing',
          );
        }
      }
    });

    testWidgets('exposes exactly the destinations built so far', (
      tester,
    ) async {
      await pumpShell(tester);

      // Every destination is built. Map View and Notifications left on
      // 2026-11-26: the map is on Damage Reports, and the header's bell
      // opens the notifications.
      final enabled = [
        for (final group in adminNavGroups)
          for (final item in group.items)
            if (item.isEnabled) item.label,
      ];

      expect(enabled, [
        'Dashboard', // 2.A
        'Work Order Reports', // 2.B
        'Inventory Management', // 6.A
        'Personnel', // 2.C
        'Task Assignment', // 2.B
        'Work Order Management', // 2.B
        'Analytics', // 2.C
        'User Accounts', // 2.C
        'Facilities', // 6.C; "& Equipment" until 2026-12-09
        'Audit Log', // 2026-12-01
        'Settings', // 4.A
      ]);
    });

    testWidgets('carries Work Order Management, added from node 202:5355', (
      tester,
    ) async {
      await pumpShell(tester);

      // The 2.A sidebar (node 196:534) has no such item, so the screen
      // would otherwise have no way in. The one deliberate deviation.
      expect(find.text('Work Order Management'), findsWidgets);
      // Drawn with the frame's one icon set since 2026-12-04.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName ==
                  ShellIcons.workOrders,
        ),
        findsOneWidget,
      );
    });

    testWidgets('has no Map View or Notifications item (2026-11-26)', (
      tester,
    ) async {
      await pumpShell(tester);

      expect(find.text('Map View'), findsNothing);
      // The bell in the header still opens the whole list.
      expect(
        find.descendant(
          of: find.byType(AdminSidebar),
          matching: find.text('Notifications'),
        ),
        findsNothing,
      );
    });

    testWidgets('no longer carries Logout: it is in the account menu', (
      tester,
    ) async {
      await pumpShell(tester);

      expect(find.byTooltip('Sign out'), findsNothing);
      expect(find.byIcon(Icons.logout), findsNothing);
    });
  });

  // The header's gold circle (2026-11-13): who is signed in, My Profile
  // and Logout, which asks first.
  group('account menu', () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
    }

    testWidgets('opens under the gold circle, with who is signed in', (
      tester,
    ) async {
      await pumpShell(tester);
      await openMenu(tester);

      expect(find.text(fakeAdminUser.email), findsOneWidget);
      expect(find.text('GSU Administrator'), findsOneWidget);
      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);
      // Below the circle, not over it.
      expect(
        tester.getTopLeft(find.text('My profile')).dy,
        greaterThan(tester.getBottomLeft(find.byTooltip('Account')).dy),
      );
    });

    testWidgets('Logout asks first, then signs out through the auth service', (
      tester,
    ) async {
      await pumpShell(tester);
      await openMenu(tester);
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(find.text('Log out of GSUhub?'), findsOneWidget);
      expect(auth.signOutCallCount, 0, reason: 'not before it is confirmed');
      await tester.tap(find.widgetWithText(FilledButton, 'Logout'));
      await tester.pumpAndSettle();

      // The service call is the assertion, not the resulting route: in the
      // app the router is rebuilt by `appRouterProvider` when auth state
      // changes, whereas this test pins one guard for the whole run.
      expect(auth.signOutCallCount, 1);
    });

    testWidgets('Cancel keeps the session', (tester) async {
      await pumpShell(tester);
      await openMenu(tester);
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(auth.signOutCallCount, 0);
      expect(currentPath(), RoutePaths.adminDashboard);
    });

    testWidgets('My Profile opens the administrator\'s own account', (
      tester,
    ) async {
      await pumpShell(tester);
      await openMenu(tester);
      await tester.tap(find.text('My profile'));
      await tester.pumpAndSettle();

      expect(currentPath(), RoutePaths.adminProfile);
      // Named in the header, though the sidebar has no entry for it.
      expect(AdminShell.titleFor(RoutePaths.adminProfile), 'My profile');
    });

    // Refined 2026-11-15: initials on the gold circle, a chevron, and a
    // Settings entry, which is the system's Settings page.
    testWidgets('shows the administrator\'s initials and says it opens', (
      tester,
    ) async {
      await pumpShell(tester);

      final button = find.byTooltip('Account');
      expect(
        find.descendant(of: button, matching: find.text('RC')),
        findsOneWidget,
        reason: 'Ramon Dela Cruz',
      );
      // The chevron, a Lucide icon since 2026-12-04.
      expect(
        find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SvgPicture &&
                (widget.bytesLoader as SvgAssetLoader).assetName ==
                    ShellIcons.chevronDown,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Settings opens the Settings page', (tester) async {
      await pumpShell(tester);
      await openMenu(tester);
      expect(find.text('Ramon Dela Cruz'), findsOneWidget);
      // The sidebar has a Settings entry too; the menu's is the one in a
      // menu item.
      await tester.tap(
        find.descendant(
          of: find.byType(PopoverRow),
          matching: find.text('Settings'),
        ),
      );
      await tester.pumpAndSettle();

      expect(currentPath(), RoutePaths.adminSettings);
    });

    testWidgets('is in the phone\'s bar too, where the sidebar is a drawer', (
      tester,
    ) async {
      await pumpShell(tester);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();

      await openMenu(tester);
      expect(find.text('Logout'), findsOneWidget);
    });

    testWidgets('is drawn once at every width', (tester) async {
      await pumpShell(tester);
      // A phone's bar, a tablet's narrow card, a laptop's full card: the
      // tablet once showed two gold circles, one in the card and one
      // beside it.
      for (final width in [360.0, 800.0, 1100.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Account'),
          findsOneWidget,
          reason: 'at $width wide',
        );
      }
    });
  });

  group('top bar', () {
    testWidgets('sits in the inset panel beside the sidebar', (tester) async {
      await pumpShell(tester);

      // Since 2026-12-04 the sidebar sits on the navy canvas, and the top
      // bar heads one rounded panel inset from the window's other edges.
      final sidebar = tester.getRect(find.byType(AdminSidebar));
      final bar = tester.getRect(find.byType(AdminTopBar));
      expect(sidebar.top, 0);
      expect(sidebar.height, 1400);
      expect(bar.top, closeTo(ShellMetrics.panelInset, 1e-6));
      expect(bar.left, sidebar.right);
      expect(bar.right, closeTo(1440 - ShellMetrics.panelInset, 1e-6));
      expect(bar.height, AdminTopBar.height);
      expect(
        find.descendant(
          of: find.byType(AdminSidebar),
          matching: find.image(const AssetImage(SidebarBrand.wordmarkAsset)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('names the current page once', (tester) async {
      await pumpShell(tester);

      // Figma's leading title slot is an empty frame; filling it as well
      // as the section label printed "Dashboard" twice and overflowed the
      // row. One title, in the sidebar's wording.
      expect(find.text('Dashboard'), findsNWidgets(3)); // sidebar, bar, page
    });

    testWidgets(
      'offers no Export data and no Report New Damage: reports come from '
      'the phone app, and export from Work Order Reports and Analytics',
      (tester) async {
        await pumpShell(tester);

        // Off the bar since 2026-12-09.
        expect(find.text('Export data'), findsNothing);
        expect(find.text('Report New Damage'), findsNothing);
      },
    );
  });

  group('titleFor', () {
    test('names each route from the sidebar definition', () {
      // Derived from `adminNavGroups` so the top bar and the sidebar can
      // never disagree about what a page is called.
      expect(AdminShell.titleFor(RoutePaths.adminDashboard), 'Dashboard');
      expect(
        AdminShell.titleFor(RoutePaths.adminReports),
        'Work Order Reports',
      );
    });

    test('falls back rather than showing a bare path', () {
      expect(AdminShell.titleFor('/admin/nothing-here'), 'GSU Administration');
    });
  });
}
