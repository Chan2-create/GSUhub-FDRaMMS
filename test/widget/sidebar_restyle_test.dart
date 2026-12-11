import 'dart:async';

import 'dart:ui' show PointerDeviceKind, SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/theme/brand_colors.dart';
import 'package:gsuhub/core/theme/theme_choice.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/shells/admin/shell/rail_peek.dart';
import 'package:gsuhub/shells/admin/shell/sidebar_item.dart';
import 'package:gsuhub/shells/admin/widgets/admin_sidebar.dart';
import 'package:gsuhub/shells/admin/widgets/admin_top_bar.dart';

import '../support/fake_admin_backend.dart';

/// The sidebar's second pass (2026-12-04): a search that opens the
/// console's one search, Settings at its head, notifications and help at
/// its foot, a canvas that follows the theme, and every control pressable
/// by a screen reader.
void main() {
  late GoRouter router;

  Future<void> pumpConsole(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1600, 1000)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: RoutePaths.adminDashboard,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        unreadCount: const Result.success(2),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(WidgetTester tester, {required bool dark}) async {
    tester.view
      ..physicalSize = const Size(1600, 1000)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeAdminScope(
        extraOverrides: [
          browserStorageProvider.overrideWithValue(
            MemoryBrowserStorage({
              if (dark) ThemeChoiceController.storageKey: 'dark',
            }),
          ),
        ],
        child: const GsuhubApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inSidebar(Finder finder) =>
      find.descendant(of: find.byType(AdminSidebar), matching: finder);

  testWidgets('neither search shows a key cap', (tester) async {
    await pumpConsole(tester);
    expect(find.text('/'), findsNothing);
  });

  testWidgets('its head is the brand alone: no Settings button', (
    tester,
  ) async {
    await pumpConsole(tester);
    expect(inSidebar(find.byTooltip('Settings')), findsNothing);
    // Settings stays where it was, in the System group.
    expect(inSidebar(find.text('Settings')), findsOneWidget);
  });

  testWidgets('notifications and help stay in the top bar, not the sidebar', (
    tester,
  ) async {
    await pumpConsole(tester);
    expect(inSidebar(find.byTooltip('2 unread notifications')), findsNothing);
    expect(inSidebar(find.byTooltip('Help')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AdminTopBar),
        matching: find.byTooltip('2 unread notifications'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the handle folds it to the rail and opens it again', (
    tester,
  ) async {
    await pumpConsole(tester);
    final open = tester.getSize(find.byType(AdminSidebar)).width;
    await tester.tap(find.byTooltip('Collapse the sidebar'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AdminSidebar)).width, lessThan(open));
    expect(
      inSidebar(find.byKey(const ValueKey('sidebar-search'))),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Expand the sidebar'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AdminSidebar)).width, open);
  });

  // Regression (2026-12-05): the handle was pinned by a CompositedTransform
  // follower, and its tooltip, an overlay child laid out from its paint
  // transform, threw "The paint transform cannot be reliably computed
  // because of RenderFollowerLayer(s)" on every hover.
  testWidgets('hovering the handle shows its tooltip without an error', (
    tester,
  ) async {
    await pumpConsole(tester);
    final handle = find.byTooltip('Collapse the sidebar');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(handle));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Collapse the sidebar'), findsOneWidget);

    // Folded, it still sits on the edge and still answers.
    await tester.tap(handle);
    await tester.pumpAndSettle();
    final rail = tester.getRect(find.byType(AdminSidebar));
    final folded = tester.getCenter(find.byTooltip('Expand the sidebar'));
    expect(folded.dx, closeTo(rail.right, 24));
    expect(tester.takeException(), isNull);
  });

  // The folded rail's peek (2026-12-11), after Instagram's: the pointer on
  // any icon brings out every destination's name, each beside its icon,
  // with no panel behind them; the names alone, no descriptions
  // (2026-12-12).
  testWidgets('folded, pointing at an icon brings out every destination', (
    tester,
  ) async {
    await pumpConsole(tester);
    final names = find.byType(RailPeekLabel);
    Finder item(String label) =>
        find.byWidgetPredicate((w) => w is SidebarItem && w.label == label);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1500, 900));

    // Open, nothing comes out.
    await mouse.moveTo(tester.getCenter(item('Dashboard')));
    await tester.pumpAndSettle();
    expect(names, findsNothing);

    await mouse.moveTo(const Offset(1500, 900));
    await tester.tap(find.byTooltip('Collapse the sidebar'));
    await tester.pumpAndSettle();

    await mouse.moveTo(tester.getCenter(item('Dashboard')));
    await tester.pump(RailPeek.wait);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(names, findsNWidgets(11));
    expect(find.widgetWithText(RailPeekLabel, 'Dashboard'), findsOne);
    expect(
      find.descendant(
        of: find.widgetWithText(RailPeekLabel, 'Dashboard'),
        matching: find.byType(Text),
      ),
      findsOne,
    );

    // A soft fade behind them all, from the rail's edge.
    expect(find.byType(RailPeekFade), findsOne);
    expect(
      tester.getRect(find.byType(RailPeekFade)).left,
      moreOrLessEquals(tester.getRect(find.byType(AdminSidebar)).right),
    );

    // Beside its own icon, past the rail, with no box behind it.
    final rail = tester.getRect(find.byType(AdminSidebar));
    final audit = find.widgetWithText(RailPeekLabel, 'Audit Log');
    expect(tester.getRect(audit).left, greaterThan(rail.right));
    expect(
      tester.getCenter(audit).dy,
      moreOrLessEquals(tester.getCenter(item('Audit Log')).dy, epsilon: 2),
    );
    for (final box in tester.widgetList<Container>(
      find.descendant(of: names, matching: find.byType(Container)),
    )) {
      final decoration = box.decoration as BoxDecoration?;
      expect(decoration?.color, isNull);
      expect(decoration?.boxShadow, isNull);
    }

    // Moving onto a name keeps them out; a click goes there.
    await mouse.moveTo(tester.getCenter(audit));
    await tester.pump(RailPeek.linger * 2);
    expect(names, findsNWidgets(11));
    await tester.tap(audit, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      RoutePaths.adminAudit,
    );

    // Off the rail, they go away, and the fade with them.
    await mouse.moveTo(const Offset(1500, 900));
    await tester.pump(RailPeek.linger);
    await tester.pumpAndSettle();
    expect(names, findsNothing);
    expect(find.byType(RailPeekFade), findsNothing);
  });

  // 2026-12-12: the handle vanished whenever a menu, dialog or date
  // picker opened, and after one it came back hidden until a reload. It
  // is part of the page now: it stays, under the dialog's barrier, and
  // still answers once the dialog closes.
  testWidgets('the fold handle stays through a dialog', (tester) async {
    await pumpConsole(tester);
    final collapse = find.byTooltip('Collapse the sidebar');
    expect(collapse, findsOne);
    final at = tester.getCenter(collapse);

    for (var round = 0; round < 2; round++) {
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(AdminSidebar)),
          builder: (_) => const AlertDialog(content: Text('A dialog')),
        ),
      );
      await tester.pumpAndSettle();
      expect(collapse, findsOne);
      expect(tester.getCenter(collapse), at);
      Navigator.of(tester.element(find.text('A dialog'))).pop();
      await tester.pumpAndSettle();
      expect(collapse, findsOne);
      expect(tester.getCenter(collapse), at);
    }

    await tester.tap(collapse);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Expand the sidebar'), findsOne);
  });

  testWidgets('a screen reader can press every control in it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpConsole(tester);
    final mute = <String>[];
    var buttons = 0;
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isButton) {
        buttons++;
        final pressable =
            data.hasAction(SemanticsAction.tap) ||
            data.flagsCollection.isEnabled == Tristate.isFalse;
        if (!pressable) mute.add(node.label);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(AdminSidebar)));
    // Eleven items, the search, the bell, help, the account.
    expect(buttons, greaterThanOrEqualTo(15));
    expect(mute, isEmpty);
    semantics.dispose();
  });

  for (final dark in [false, true]) {
    testWidgets('the canvas follows the ${dark ? 'dark' : 'light'} theme', (
      tester,
    ) async {
      await pumpApp(tester, dark: dark);
      final scaffold = tester.widget<Scaffold>(
        find
            .ancestor(
              of: find.byType(AdminSidebar),
              matching: find.byType(Scaffold),
            )
            .first,
      );
      expect(
        scaffold.backgroundColor,
        dark ? BrandColors.navy900 : BrandColors.navy50,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
