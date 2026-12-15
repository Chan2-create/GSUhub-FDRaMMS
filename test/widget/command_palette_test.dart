import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/routing/app_router.dart';
import 'package:gsuhub/core/routing/route_guards.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/shells/admin/command_palette.dart';
import 'package:gsuhub/shells/admin/console_shortcuts.dart';
import 'package:gsuhub/shells/admin/widgets/admin_top_bar.dart';

import '../support/fake_admin_backend.dart';

/// Phase 6 of the 2026-12-02 brief: the command palette and keyboard
/// shortcuts.
void main() {
  group('the palette\'s commands', () {
    test('a page for every sidebar item, and the header\'s pages', () {
      final labels = [for (final c in palettePages()) c.label];
      expect(labels, contains('Go to Work Order Reports'));
      expect(labels, contains('Go to Work Order Management'));
      expect(labels, contains('Go to Help'));
    });

    test('only actions the console can do: no Create report', () {
      final labels = [for (final c in paletteActions()) c.label];
      expect(labels, contains('Export analytics as CSV'));
      expect(labels, contains('Use the dark theme'));
      expect(labels.any((l) => l.contains('Create report')), isFalse);
    });

    test('matches every word typed, in any order', () {
      final command = palettePages().firstWhere(
        (c) => c.label == 'Go to Work Order Management',
      );
      expect(command.matches('work order'), isTrue);
      expect(command.matches('management work'), isTrue);
      expect(command.matches('inventory'), isFalse);
    });
  });

  late GoRouter router;

  Future<void> pump(WidgetTester tester, {String? start}) async {
    tester.view
      ..physicalSize = const Size(1600, 1200)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    router = buildAppRouter(
      guard: const AppRouteGuard(user: fakeAdminUser),
      initialLocation: start ?? RoutePaths.adminReports,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success([
          DamageReport(
            id: 'rpt-0042',
            reporterId: 'f',
            reporterName: 'Maria Santos',
            title: 'Sparking outlet',
            description: 'x',
            category: DamageCategory.electrical,
            facilityName: 'Engineering Building',
            requestorPriority: PriorityLevel.high,
            status: ReportStatus.submitted,
            submittedAt: DateTime.utc(2026, 11, 2),
            updatedAt: DateTime.utc(2026, 11, 2),
          ),
        ]),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  String where() => router.routerDelegate.currentConfiguration.uri.path;

  Future<void> key(WidgetTester tester, String character) async {
    final logical = switch (character) {
      'g' => LogicalKeyboardKey.keyG,
      'd' => LogicalKeyboardKey.keyD,
      'r' => LogicalKeyboardKey.keyR,
      'w' => LogicalKeyboardKey.keyW,
      '/' => LogicalKeyboardKey.slash,
      '?' => LogicalKeyboardKey.slash,
      _ => throw ArgumentError(character),
    };
    await simulateKeyDownEvent(logical, character: character);
    await simulateKeyUpEvent(logical);
    await tester.pumpAndSettle();
  }

  Future<void> controlK(WidgetTester tester) async {
    await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await simulateKeyDownEvent(LogicalKeyboardKey.keyK, character: 'k');
    await simulateKeyUpEvent(LogicalKeyboardKey.keyK);
    await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('Ctrl+K opens the palette; a page is one Enter away', (
    tester,
  ) async {
    await pump(tester);
    await controlK(tester);
    expect(find.byType(CommandPalette), findsOneWidget);

    // Both pages are named for work orders since 2026-12-16; the next word
    // tells them apart.
    await tester.enterText(find.byKey(CommandPalette.fieldKey), 'work order');
    await tester.pump();
    expect(find.text('Go to Work Order Reports'), findsOneWidget);
    expect(find.text('Go to Work Order Management'), findsOneWidget);
    await tester.enterText(
      find.byKey(CommandPalette.fieldKey),
      'work order man',
    );
    await tester.pump();
    await simulateKeyDownEvent(LogicalKeyboardKey.enter);
    await simulateKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byType(CommandPalette), findsNothing);
    expect(where(), RoutePaths.adminWorkOrders);
  });

  testWidgets('the reports page is still found by its old name', (
    tester,
  ) async {
    await pump(tester);
    await controlK(tester);
    await tester.enterText(
      find.byKey(CommandPalette.fieldKey),
      'damage reports',
    );
    await tester.pump();
    expect(find.text('Go to Work Order Reports'), findsOneWidget);
  });

  testWidgets('the palette finds a record by its number', (tester) async {
    await pump(tester, start: RoutePaths.adminDashboard);
    await controlK(tester);
    await tester.enterText(find.byKey(CommandPalette.fieldKey), '0042');
    await tester.pump();
    await tester.tap(find.textContaining(DisplayId.report('rpt-0042')).last);
    await tester.pumpAndSettle();
    expect(where(), RoutePaths.adminReportDetailFor('rpt-0042'));
  });

  testWidgets('g d, g r and g w go to their pages', (tester) async {
    await pump(tester);
    await key(tester, 'g');
    await key(tester, 'd');
    expect(where(), RoutePaths.adminDashboard);
    await key(tester, 'g');
    await key(tester, 'w');
    expect(where(), RoutePaths.adminWorkOrders);
    await key(tester, 'g');
    await key(tester, 'r');
    expect(where(), RoutePaths.adminReports);
  });

  testWidgets('? lists the shortcuts', (tester) async {
    await pump(tester);
    await key(tester, '?');
    expect(find.text('Keyboard shortcuts'), findsOneWidget);
    expect(find.text('Go to Work Order Reports'), findsOneWidget);
    // Nothing fires while the list is open.
    await key(tester, 'g');
    await key(tester, 'd');
    expect(where(), RoutePaths.adminReports);
  });

  testWidgets('typing in a field never fires a shortcut', (tester) async {
    await pump(tester);
    // The desktop page's search (the console redesign, 2026-12-06).
    await tester.tap(
      find.widgetWithText(
        TextField,
        'Search reports, issues, locations or reporters',
      ),
    );
    await tester.pump();
    await key(tester, 'g');
    await key(tester, 'd');
    expect(where(), RoutePaths.adminReports);
    await key(tester, '?');
    expect(find.text('Keyboard shortcuts'), findsNothing);
  });

  testWidgets('/ opens the header\'s search', (tester) async {
    await pump(tester);
    await key(tester, '/');
    expect(
      find.text(
        'Type at least two letters: a report or work-order number, a '
        'location, a building or a name.',
      ),
      findsOneWidget,
    );
  });

  // Since 2026-12-04 Help opens a menu: the Help page's guides, the
  // shortcuts, the tour.
  testWidgets('the header\'s Help opens the Help page', (tester) async {
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AdminTopBar),
        matching: find.byTooltip('Help'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help center'));
    await tester.pumpAndSettle();
    expect(where(), RoutePaths.adminHelp);
  });

  test('the shortcut list names every shortcut', () {
    final keys = [for (final (k, _) in ConsoleShortcuts.lines) k];
    expect(keys, hasLength(6));
  });
}
