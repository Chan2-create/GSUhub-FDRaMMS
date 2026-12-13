import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/tools/data/models/tool_loan.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart' show currentPath;

/// The Utility app's Materials & Tools, uncluttered (redesign Phase 4,
/// 2026-12-05): sections with counts, the urgent first, one ⋮ per row in
/// place of a scan button on every row, and one Return tools for several.
/// Every action there was before is still there: confirm a checkout,
/// return a tool, record a material, change or remove it, ask for more.
void main() {
  // Scanned by the technician and confirmed by GSU (2026-12-13).
  Future<ToolLoan> borrow(PersonnelHarness app, String toolId, String code) =>
      app.data.lendTool(toolId, workOrderId: 'wo-1');

  Future<PersonnelHarness> withTwoTools() async {
    final app = PersonnelHarness();
    await app.seedJob(status: WorkOrderStatus.inProgress);
    await app.data.addTool('tool-2', toolCode: 'TL-0002', name: 'Pipe Wrench');
    await borrow(app, 'tool-1', 'TOOL-TL-0001');
    await borrow(app, 'tool-2', 'TOOL-TL-0002');
    return app;
  }

  /// Scrolls [finder] to the middle of the page, clear of the bottom bar.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> openActions(WidgetTester tester, String row) async {
    final button = find.byTooltip('Actions for $row').first;
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String action) async {
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  group('the page', () {
    testWidgets('sections with counts, and no scan button on every row', (
      tester,
    ) async {
      final app = await withTwoTools();
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      expect(find.text('Tools with you'), findsOneWidget);
      expect(find.text('Materials used on open jobs'), findsOneWidget);
      // Two tools out, one open job.
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Tools with you'),
                matching: find.byType(Row),
              )
              .first,
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      // One scan action of the page's own; each row has a ⋮.
      expect(find.text('Scan to return'), findsNothing);
      expect(find.text('Return tools'), findsOneWidget);
      expect(find.byTooltip('Actions for Fluke Multimeter'), findsOneWidget);
      expect(find.byTooltip('Actions for Pipe Wrench'), findsOneWidget);
    });

    testWidgets('a tool GSU wants back comes first', (tester) async {
      final app = await withTwoTools();
      final loans = await app.data.tools
          .watchOpenLoansFor(fakeTechnician.uid)
          .first
          .then((r) => r.fold((l) => l, (f) => fail(f.message)));
      final wrench = loans.firstWhere((loan) => loan.toolId == 'tool-2');
      await app.data.tools.requestReturn(
        loanId: wrench.id,
        dueAt: DateTime.now().add(const Duration(hours: 2)),
        actor: FirestoreHarness.admin,
      );
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      final rows = [
        find.byTooltip('Actions for Pipe Wrench').last,
        find.byTooltip('Actions for Fluke Multimeter').last,
      ];
      await reveal(tester, rows.first);
      expect(
        tester.getTopLeft(rows[0]).dy,
        lessThan(tester.getTopLeft(rows[1]).dy),
      );
      expect(find.text('Waiting for you'), findsOneWidget);
    });
  });

  group('tools', () {
    testWidgets('Return tools returns several, one scan after another', (
      tester,
    ) async {
      final app = await withTwoTools()
        ..nextScan = 'TOOL-TL-0002';
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await reveal(tester, find.text('Return tools'));
      await tester.tap(find.text('Return tools'));
      await tester.pumpAndSettle();
      expect(find.text('Return Pipe Wrench'), findsOneWidget);
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      expect(find.text('Return another tool?'), findsOneWidget);
      expect(
        find.text('Fluke Multimeter is still out with you.'),
        findsOneWidget,
      );
      app.nextScan = 'TOOL-TL-0001';
      await tester.tap(find.text('Scan next'));
      await tester.pumpAndSettle();
      expect(find.text('Return Fluke Multimeter'), findsOneWidget);
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      // Nothing left out: no further question.
      expect(find.text('Return another tool?'), findsNothing);
      expect(app.scans, 2);
      // Scanned back, but still out until GSU confirms (2026-12-13).
      for (final id in ['tool-1', 'tool-2']) {
        expect((await app.read(TableNames.tools, id))['status'], 'borrowed');
      }
      await reveal(tester, find.text('Waiting for GSU'));
      expect(find.text('Waiting for GSU'), findsOneWidget);

      expect(await app.data.confirmScanned(), 2);
      for (final id in ['tool-1', 'tool-2']) {
        expect((await app.read(TableNames.tools, id))['status'], 'available');
      }
    });

    testWidgets('a tool is returned from its ⋮', (tester) async {
      final app = await withTwoTools()
        ..nextScan = 'TOOL-TL-0001';
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, 'Fluke Multimeter');
      await choose(tester, 'Return by scanning');
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'borrowed',
      );
      expect(await app.data.confirmScanned(), 1);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'available',
      );
    });

    testWidgets(
      'Report a problem returns it for repair, saying what is wrong',
      (tester) async {
        final app = await withTwoTools()
          ..nextScan = 'TOOL-TL-0001';
        await app.pump(tester, start: RoutePaths.personnelMaterials);

        await openActions(tester, 'Fluke Multimeter');
        await choose(tester, 'Report a problem');
        expect(
          find.text('Report a problem with Fluke Multimeter'),
          findsOneWidget,
        );

        // Nothing said: nothing sent.
        await tester.ensureVisible(find.text('Confirm return'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm return'));
        await tester.pumpAndSettle();
        expect(
          find.text('Say what is wrong with it, so GSU knows what to repair.'),
          findsOneWidget,
        );
        expect(
          (await app.read(TableNames.tools, 'tool-1'))['status'],
          'borrowed',
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'What is wrong with it'),
          'The display flickers.',
        );
        await tester.ensureVisible(find.text('Confirm return'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm return'));
        await tester.pumpAndSettle();

        // GSU confirms the return; the poor condition sends it to repair.
        expect(await app.data.confirmScanned(), 1);
        expect(
          (await app.read(TableNames.tools, 'tool-1'))['status'],
          'inRepair',
        );
      },
    );

    testWidgets('a tool\'s details are one tap away', (tester) async {
      final app = await withTwoTools();
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, 'Pipe Wrench');
      await choose(tester, 'View details');

      expect(find.text('CONDITION WHEN BORROWED'), findsOneWidget);
      expect(find.text('Work order #WO-1'), findsOneWidget);
    });

    testWidgets('the work order\'s tools are rows with a ⋮, and Scan to '
        'Borrow a Tool stays the card\'s one action', (tester) async {
      final app = await withTwoTools()
        ..nextScan = 'TOOL-TL-0002';
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      await reveal(tester, find.text('Scan to Borrow a Tool'));
      expect(find.text('Scan to return'), findsNothing);
      await openActions(tester, 'Pipe Wrench');
      await choose(tester, 'Return by scanning');
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      expect(await app.data.confirmScanned(), 1);
      expect(
        (await app.read(TableNames.tools, 'tool-2'))['status'],
        'available',
      );
    });
  });

  group('materials', () {
    Future<PersonnelHarness> withMaterial() async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.data.materials.record(
        workOrderId: 'wo-1',
        inventoryItemId: 'inv-led',
        quantity: 3,
        actor: FirestoreHarness.technician,
      );
      return app;
    }

    Future<double?> used(PersonnelHarness app) async {
      final doc = await app.data.firestore
          .collection(TableNames.workOrders)
          .doc('wo-1')
          .collection(TableNames.materialsUsed)
          .doc('inv-led')
          .get();
      return (doc.data()?['quantityUsed'] as num?)?.toDouble();
    }

    testWidgets('a material is recorded from the job\'s ⋮', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, '#WO-1');
      await choose(tester, 'Record a material used');
      await tester.tap(find.text('LED Bulbs').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Quantity used'),
        '2',
      );
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();

      expect(await used(app), 2);
    });

    testWidgets('its amount is changed from its ⋮', (tester) async {
      final app = await withMaterial();
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, 'LED Bulbs');
      await choose(tester, 'Change amount');
      await tester.enterText(
        find.widgetWithText(TextField, 'Quantity used'),
        '5',
      );
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();

      expect(await used(app), 5);
    });

    testWidgets('and it is removed from its ⋮', (tester) async {
      final app = await withMaterial();
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, 'LED Bulbs');
      await choose(tester, 'Remove');

      expect(await used(app), isNull);
      expect(find.text('LED Bulbs removed.'), findsOneWidget);
    });

    testWidgets('more is asked for from the job\'s ⋮', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await openActions(tester, '#WO-1');
      await choose(tester, 'Request materials');

      expect(
        currentPath(tester),
        RoutePaths.personnelWorkOrderMaterialsFor('wo-1'),
      );
    });
  });
}
