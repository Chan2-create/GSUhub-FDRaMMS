import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/item_condition.dart';
import 'package:gsuhub/core/enums/notification_type.dart';
import 'package:gsuhub/core/enums/tool_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/features/audit/data/models/audit_actor.dart';
import 'package:gsuhub/features/inventory/data/models/material_line.dart';
import 'package:gsuhub/features/inventory/presentation/desktop/inventory_desk_header.dart';
import 'package:gsuhub/features/notifications/data/models/app_notification.dart';
import 'package:gsuhub/features/reports/presentation/report_export_menu.dart';
import 'package:gsuhub/features/reports/presentation/report_format.dart';
import 'package:gsuhub/features/reports/presentation/report_window.dart';
import 'package:gsuhub/features/tools/presentation/tools_section.dart';
import 'package:gsuhub/features/tools/presentation/widgets/decline_tool_dialog.dart';
import 'package:gsuhub/features/tools/presentation/widgets/tool_work_order_field.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:gsuhub/shells/admin/dashboard/status_chip.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';
import '../support/firestore_backend/core/data/firestore_records.dart';

/// The console's Inventory Management page (Objectives 6.A–6.B, Figure
/// 15), over an in-memory Firestore: what it shows, and what each button
/// writes.
void main() {
  Future<PersonnelHarness> console(WidgetTester tester) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.addPersonnel(fakeTechnician.uid);
    await app.data.addInventoryItem(
      'inv-led',
      quantity: 40,
      minimum: 10,
      unitCost: 100,
    );
    await app.data.addInventoryItem(
      'inv-tape',
      name: 'Insulation Tape',
      quantity: 2,
      unit: 'rolls',
      minimum: 5,
      unitCost: 50,
    );
    await app.data.addTool('tool-1');
    return app;
  }

  Future<void> pump(
    PersonnelHarness app,
    WidgetTester tester, {
    String start = RoutePaths.adminInventory,
    Size size = const Size(1440, 1400),
  }) => app.pump(tester, start: start, size: size);

  /// Opens the page's Materials, Requests or Tools tab.
  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  double? stock(Map<String, dynamic> item) =>
      (item['quantityAvailable'] as num?)?.toDouble();

  // In tabs since 2026-11-15 (§33): the cards, then one of Materials,
  // Requests and Tools at a time.
  group('tabs', () {
    testWidgets('open on Materials, with Requests and Tools a tap away', (
      tester,
    ) async {
      final app = await console(tester);
      await pump(app, tester);

      expect(find.text('Consumable materials'), findsOneWidget);
      expect(find.text('Material requests'), findsNothing);
      expect(find.text('Tool assets & tracking'), findsNothing);
      // The cards sum the whole store, whichever tab is open.
      expect(find.text('Total stock value'), findsOneWidget);

      await openTab(tester, 'Tools');
      expect(find.text('Tool assets & tracking'), findsOneWidget);
      expect(find.text('TL-0001'), findsOneWidget);
      expect(find.text('Consumable materials'), findsNothing);
      expect(find.text('Total stock value'), findsOneWidget);

      await openTab(tester, 'Requests');
      expect(find.text('Material requests'), findsOneWidget);
      expect(
        find.textContaining('No material has been requested yet.'),
        findsOneWidget,
      );
    });

    testWidgets('keep what was typed on one while another is open', (
      tester,
    ) async {
      final app = await console(tester);
      await pump(app, tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Search name, category or code'),
        'tape',
      );
      await tester.pumpAndSettle();
      expect(find.text('Insulation Tape'), findsOneWidget);
      expect(find.text('LED Bulbs'), findsNothing);

      await openTab(tester, 'Tools');
      await openTab(tester, 'Materials');
      expect(find.text('tape'), findsOneWidget);
      expect(find.text('Insulation Tape'), findsOneWidget);
      expect(find.text('LED Bulbs'), findsNothing);
    });

    testWidgets('the address can name the tab to open', (tester) async {
      final app = await console(tester);
      await pump(app, tester, start: RoutePaths.adminInventoryTab('tools'));

      expect(find.text('Tool assets & tracking'), findsOneWidget);
      expect(find.text('Consumable materials'), findsNothing);
    });

    testWidgets('an unknown tab name opens Materials', (tester) async {
      final app = await console(tester);
      await pump(app, tester, start: RoutePaths.adminInventoryTab('loans'));

      expect(find.text('Consumable materials'), findsOneWidget);
    });

    testWidgets('a "Materials requested" notice lands on Requests', (
      tester,
    ) async {
      final app = await console(tester);
      await app.data.firestore
          .collection(TableNames.notifications)
          .doc('n-request')
          .set(
            AppNotification(
              id: 'n-request',
              recipientId: fakeAdministrator.uid,
              type: NotificationType.materialsRequested,
              title: 'Materials requested',
              body: 'Marcus Wright asked for 4 units of LED Bulbs.',
              isRead: false,
              createdAt: DateTime.now(),
              relatedEntityType: TableNames.materialRequests,
              relatedEntityId: 'rq-1',
            ).toFields().forFirestore,
          );
      await pump(app, tester, start: RoutePaths.adminNotifications);

      await tester.tap(find.text('Materials requested'));
      await tester.pumpAndSettle();

      expect(find.text('Material requests'), findsOneWidget);
      expect(find.text('Consumable materials'), findsNothing);
    });
  });

  testWidgets('the cards add up the stock, the alerts, the loans', (
    tester,
  ) async {
    final app = await console(tester);
    await pump(app, tester);

    expect(find.text('Total stock value'), findsOneWidget);
    // 40 × ₱100 + 2 × ₱50.
    expect(find.text('₱4,100'), findsOneWidget);
    expect(find.text('Across 2 materials'), findsOneWidget);
    expect(find.text('Low stock alerts'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(KpiTile, 'Low stock alerts'),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(find.text('Reorder soon'), findsOneWidget);
    expect(find.text('Of 1 tool in total'), findsOneWidget);
  });

  testWidgets('a low material offers Order, which records a delivery', (
    tester,
  ) async {
    final app = await console(tester);
    await pump(app, tester);

    expect(find.widgetWithText(ToneChip, 'Low stock'), findsOneWidget);
    expect(find.widgetWithText(ToneChip, 'In stock'), findsOneWidget);
    await tester.tap(find.text('Order'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Quantity received'),
      '10',
    );
    await tester.tap(find.text('Record delivery'));
    await tester.pumpAndSettle();

    expect(stock(await app.read(TableNames.inventoryItems, 'inv-tape')), 12);
    expect(
      find.text('Recorded 10 rolls of Insulation Tape received.'),
      findsOneWidget,
    );
    // No longer low: the alert clears.
    expect(find.widgetWithText(ToneChip, 'Low stock'), findsNothing);
  });

  testWidgets('Add Material registers one with its opening stock', (
    tester,
  ) async {
    final app = await console(tester);
    await pump(app, tester);

    await tester.tap(find.text('Add material'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Name'),
      'Wall Socket Plate',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Electrical',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Alert when at or below'),
      '5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Opening stock'),
      '20',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add material').last);
    await tester.pumpAndSettle();

    final items = await app.data.firestore
        .collection(TableNames.inventoryItems)
        .where('name', isEqualTo: 'Wall Socket Plate')
        .get();
    final item = items.docs.single.data();
    expect(item['qrCode'], 'INV-WALL-SOCKET-PLATE');
    expect(item['quantityAvailable'], 20);
    expect(find.text('Wall Socket Plate'), findsOneWidget);
  });

  testWidgets('Add Material dialog fits a narrow window', (tester) async {
    final app = await console(tester);
    await pump(app, tester, size: const Size(360, 900));

    await tester.ensureVisible(find.text('Add material'));
    await tester.tap(find.text('Add material'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Add a supply item to your inventory.'), findsOneWidget);
  });

  testWidgets('category menu opens below its trigger', (tester) async {
    final app = await console(tester);
    await pump(app, tester);
    final trigger = find.widgetWithText(OutlinedButton, 'Category: All');
    final triggerBottom = tester.getRect(trigger).bottom;

    await tester.tap(trigger);
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.text('All categories')).top,
      greaterThanOrEqualTo(triggerBottom),
    );
  });

  testWidgets('the Low stock key number opens the materials below minimum', (
    tester,
  ) async {
    final app = await console(tester);
    await pump(app, tester);
    await openTab(tester, 'Tools');

    await tester.tap(find.text('Low stock alerts'));
    await tester.pumpAndSettle();

    expect(find.text('Consumable materials'), findsOneWidget);
    expect(find.text('Insulation Tape'), findsOneWidget);
    expect(find.text('LED Bulbs'), findsNothing);
  });

  testWidgets('a material is deleted from its Edit dialog, after asking', (
    tester,
  ) async {
    final app = await console(tester);
    await pump(app, tester);

    await tester.tap(find.byTooltip('Edit Insulation Tape'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Insulation Tape?'), findsOneWidget);
    expect(
      find.textContaining('Its stock of 2 rolls goes with it.'),
      findsOneWidget,
    );

    // Cancel keeps it.
    await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
    await tester.pumpAndSettle();
    expect(find.text('Delete Insulation Tape?'), findsNothing);
    expect(find.text('Edit material'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    final tape = await app.read(TableNames.inventoryItems, 'inv-tape');
    expect(tape['deletedAt'], isNotNull);
    expect(stock(tape), 2, reason: 'deleting moves no stock');
    final audit = await app.data.firestore
        .collection(TableNames.auditLogs)
        .where('action', isEqualTo: 'deleted')
        .get();
    expect(
      audit.docs.single.data()['description'],
      'Deleted Insulation Tape from the inventory, with 2 rolls still '
      'recorded',
    );

    expect(find.text('Deleted Insulation Tape.'), findsOneWidget);
    expect(find.text('Edit material'), findsNothing);
    // Its card, its share of the totals and its alert are gone.
    expect(find.text('Insulation Tape'), findsNothing);
    expect(
      find.descendant(
        of: find.widgetWithText(KpiTile, 'Total stock value'),
        matching: find.text('₱4,000'),
      ),
      findsOneWidget,
    );
    expect(find.text('Across 1 material'), findsOneWidget);
    expect(find.widgetWithText(ToneChip, 'Low stock'), findsNothing);
  });

  testWidgets('a material is deleted from its details too', (tester) async {
    final app = await console(tester);
    await pump(app, tester);

    await tester.tap(find.text('LED Bulbs'));
    await tester.pumpAndSettle();
    expect(find.text('STOCK HISTORY'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      (await app.read(TableNames.inventoryItems, 'inv-led'))['deletedAt'],
      isNotNull,
    );
    expect(find.text('STOCK HISTORY'), findsNothing);
    expect(find.text('LED Bulbs'), findsNothing);
    expect(find.text('Insulation Tape'), findsOneWidget);
  });

  // Since 2026-11-16 Check Out and Check In ask; the technician confirms
  // each by scanning the tool in the app (done here through the
  // repository, as the app would). Since 2026-12-13 GSU then confirms it
  // here, and since 2026-12-16 all of it is on the tool's own line.
  group('check out and check in', () {
    const technician = AuditActor(id: 'personnel-1', name: 'Marcus Wright');

    Future<String> requestId(PersonnelHarness app) async =>
        (await app.data.firestore
                .collection(TableNames.toolRequests)
                .orderBy('requestedAt', descending: true)
                .limit(1)
                .get())
            .docs
            .single
            .id;

    Future<void> checkOut(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Check out'));
      await tester.tap(find.text('Check out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Technician'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcus Wright').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Purpose'),
        'Ceiling fan repair',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, 'Send checkout request'),
      );
      await tester.pumpAndSettle();
    }

    // 2026-12-19: under Not yet returned a tool asked for is only
    // reserved, so its Confirm was hidden while "1 to confirm" showed.
    testWidgets('a tool to confirm leads whatever the filter', (tester) async {
      final app = await console(tester);
      await pump(app, tester);
      await openTab(tester, 'Tools');
      await checkOut(tester);
      expect(
        (await app.data.tools.confirmCheckOut(
          requestId: await requestId(app),
          scannedCode: 'TOOL-TL-0001',
          actor: technician,
        )).isSuccess,
        isTrue,
      );
      await tester.pumpAndSettle();

      for (final filter in ToolFilter.values) {
        await tester.tap(find.byKey(ToolsSection.filterKey(filter)));
        await tester.pumpAndSettle();
        expect(
          find.text('Confirm checkout'),
          findsOneWidget,
          reason: filter.label,
        );
      }
    });

    testWidgets('a checkout waits for the technician, then a return does', (
      tester,
    ) async {
      final app = await console(tester);
      expect(fakeTechnician.uid, technician.id);
      await pump(app, tester);
      await openTab(tester, 'Tools');

      await checkOut(tester);

      // Asked, not lent: reserved for them, waiting, and cancellable.
      var tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.reserved.id);
      expect(tool['currentHolderId'], isNull);
      expect(find.widgetWithText(ToneChip, 'Reserved'), findsOneWidget);
      expect(find.textContaining('to collect · '), findsOneWidget);
      expect(find.text('Waiting for scan'), findsOneWidget);
      expect(
        find.byTooltip('Cancel the checkout of Fluke Multimeter'),
        findsOneWidget,
      );
      // The × takes Delete's place while the request is open.
      expect(find.byTooltip('Delete Fluke Multimeter'), findsNothing);
      expect(find.bySemanticsLabel('Tools (1)'), findsOneWidget);

      // The technician scans the tool and confirms.
      final checkout = await requestId(app);
      expect(
        (await app.data.tools.confirmCheckOut(
          requestId: checkout,
          scannedCode: 'TOOL-TL-0001',
          actor: technician,
        )).isSuccess,
        isTrue,
      );
      await tester.pumpAndSettle();

      // Scanned, not yet lent: its own line asks GSU to confirm it, and
      // no card above the table repeats it.
      expect(find.text('Waiting for a technician'), findsNothing);
      expect(find.text('Waiting for your confirmation'), findsNothing);
      expect(find.widgetWithText(ToneChip, 'To confirm'), findsOneWidget);
      expect(find.textContaining('wants to borrow · '), findsOneWidget);
      expect(find.text('Confirm checkout'), findsOneWidget);
      expect(find.textContaining('1 to confirm'), findsOneWidget);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        ToolStatus.reserved.id,
      );

      await tester.ensureVisible(find.text('Confirm checkout'));
      await tester.tap(find.text('Confirm checkout'));
      await tester.pumpAndSettle();
      expect(
        find.text('Confirm the checkout of Fluke Multimeter?'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Once you confirm, they can take it'),
        findsOneWidget,
      );
      expect(find.text('Purpose: Ceiling fan repair'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Confirm checkout'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ToneChip, 'Borrowed'), findsOneWidget);
      expect(find.widgetWithText(ToneChip, 'To confirm'), findsNothing);
      expect(find.byTooltip('Delete Fluke Multimeter'), findsOneWidget);
      final loanId =
          (await app.read(TableNames.toolRequests, checkout))['loanId']
              as String;

      await tester.ensureVisible(find.text('Check in'));
      await tester.tap(find.text('Check in'));
      await tester.pumpAndSettle();
      expect(find.text('Check in Fluke Multimeter'), findsOneWidget);
      expect(find.text('Marcus Wright'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(TextField, 'Message or instructions (optional)'),
        'Bring it to the GSU office.',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, 'Send return request'),
      );
      await tester.pumpAndSettle();

      // Asked back, still out.
      tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.borrowed.id);
      expect(find.text('Awaiting return'), findsOneWidget);
      expect(find.textContaining(RegExp('^return by ')), findsOneWidget);
      expect(
        find.byTooltip('Cancel the return of Fluke Multimeter'),
        findsOneWidget,
      );

      // The technician scans it back.
      expect(
        (await app.data.tools.returnTool(
          loanId: loanId,
          scannedCode: 'TOOL-TL-0001',
          conditionOnReturn: ItemCondition.good,
          actor: technician,
        )).isSuccess,
        isTrue,
      );
      await tester.pumpAndSettle();

      // Still out until the custodian confirms having it.
      tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.borrowed.id);
      expect(find.widgetWithText(ToneChip, 'To confirm'), findsOneWidget);
      expect(find.textContaining('returning · '), findsOneWidget);
      expect(find.textContaining('says good condition'), findsOneWidget);
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();
      expect(
        find.text('Confirm the return of Fluke Multimeter?'),
        findsOneWidget,
      );
      expect(find.text('Condition it came back in'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Confirm return'),
        ),
      );
      await tester.pumpAndSettle();

      tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.available.id);
      expect(find.widgetWithText(ToneChip, 'Available'), findsOneWidget);
      expect(
        (await app.read(
          TableNames.toolRequests,
          await requestId(app),
        ))['status'],
        'confirmed',
      );
    });

    testWidgets('a checkout still waiting is cancelled from its row', (
      tester,
    ) async {
      final app = await console(tester);
      await pump(app, tester);
      await openTab(tester, 'Tools');
      await checkOut(tester);

      final cancel = find.byTooltip('Cancel the checkout of Fluke Multimeter');
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(
        find.text('Cancel the checkout of Fluke Multimeter?'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel checkout'));
      await tester.pumpAndSettle();

      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        ToolStatus.available.id,
      );
      expect(
        (await app.read(
          TableNames.toolRequests,
          await requestId(app),
        ))['status'],
        'cancelled',
      );
      expect(find.text('Check out'), findsOneWidget);
    });

    /// Three tools; a technician scans the last to borrow it.
    Future<PersonnelHarness> asked(WidgetTester tester) async {
      final app = await console(tester);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Pipe Wrench',
      );
      await app.data.addTool(
        'tool-3',
        toolCode: 'TL-0003',
        name: 'Jack Hammer',
      );
      expect(
        (await app.data.tools.borrowTool(
          toolId: 'tool-3',
          scannedCode: 'TOOL-TL-0003',
          borrower: technician,
        )).isSuccess,
        isTrue,
      );
      await pump(app, tester);
      await openTab(tester, 'Tools');
      return app;
    }

    double top(WidgetTester tester, String tool) =>
        tester.getTopLeft(find.text(tool)).dy;

    testWidgets('the tool a technician wants to borrow is on the first line', (
      tester,
    ) async {
      final app = await asked(tester);
      expect(
        top(tester, 'Jack Hammer'),
        lessThan(top(tester, 'Fluke Multimeter')),
      );
      expect(
        top(tester, 'Fluke Multimeter'),
        lessThan(top(tester, 'Pipe Wrench')),
      );

      // A later one goes above it.
      expect(
        (await app.data.tools.borrowTool(
          toolId: 'tool-2',
          scannedCode: 'TOOL-TL-0002',
          borrower: technician,
        )).isSuccess,
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(top(tester, 'Pipe Wrench'), lessThan(top(tester, 'Jack Hammer')));
      expect(find.textContaining('2 to confirm'), findsOneWidget);
    });

    testWidgets('the × declines the request, with a reason', (tester) async {
      final app = await asked(tester);

      await tester.tap(find.byTooltip('Decline Marcus Wright’s request'));
      await tester.pumpAndSettle();
      expect(
        find.text('Decline Marcus Wright’s request for Jack Hammer?'),
        findsOneWidget,
      );
      for (final reason in DeclineToolReason.values) {
        expect(find.text(reason.label), findsOneWidget);
      }

      // A reason first; Other needs its own words.
      FilledButton decline() =>
          tester.widget(find.byKey(DeclineToolDialog.confirmKey));
      expect(decline().onPressed, isNull);
      await tester.tap(
        find.byKey(DeclineToolDialog.choiceKey(DeclineToolReason.other)),
      );
      await tester.pumpAndSettle();
      expect(decline().onPressed, isNull);
      await tester.tap(
        find.byKey(DeclineToolDialog.choiceKey(DeclineToolReason.needed)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(DeclineToolDialog.detailsKey),
        'the pump repair',
      );
      await tester.pump();
      await tester.tap(find.byKey(DeclineToolDialog.confirmKey));
      await tester.pumpAndSettle();

      expect(
        (await app.read(TableNames.tools, 'tool-3'))['status'],
        ToolStatus.available.id,
      );
      final request = await app.read(
        TableNames.toolRequests,
        await requestId(app),
      );
      expect(request['status'], 'cancelled');
      expect(request['closeReason'], 'Needed for another job: the pump repair');
      expect(find.widgetWithText(ToneChip, 'To confirm'), findsNothing);
      // Back in its place, and deletable again.
      expect(
        top(tester, 'Jack Hammer'),
        greaterThan(top(tester, 'Pipe Wrench')),
      );
      expect(find.byTooltip('Delete Jack Hammer'), findsOneWidget);

      // Its history says who declined it, and why.
      await tester.tap(find.text('Jack Hammer'));
      await tester.pumpAndSettle();
      expect(find.text('DECLINED'), findsOneWidget);
      expect(
        find.textContaining('Needed for another job: the pump repair'),
        findsOneWidget,
      );
    });

    testWidgets('keeping the request changes nothing', (tester) async {
      final app = await asked(tester);
      await tester.tap(find.byTooltip('Decline Marcus Wright’s request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep the request'));
      await tester.pumpAndSettle();
      expect(
        (await app.read(TableNames.tools, 'tool-3'))['status'],
        ToolStatus.reserved.id,
      );
      expect(find.text('Confirm checkout'), findsOneWidget);
    });

    testWidgets('a return not received yet stays with the technician', (
      tester,
    ) async {
      final app = await console(tester);
      final loan = await app.data.lendTool('tool-1');
      expect(
        (await app.data.tools.returnTool(
          loanId: loan.id,
          scannedCode: 'TOOL-TL-0001',
          conditionOnReturn: ItemCondition.good,
          actor: technician,
        )).isSuccess,
        isTrue,
      );
      await pump(app, tester);
      await openTab(tester, 'Tools');
      expect(find.text('Confirm return'), findsOneWidget);

      await tester.tap(find.byTooltip('Not received yet'));
      await tester.pumpAndSettle();
      expect(
        find.text('Haven’t received Fluke Multimeter yet?'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Not received yet'));
      await tester.pumpAndSettle();

      final tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.borrowed.id);
      expect(tool['currentHolderId'], technician.id);
      expect(find.widgetWithText(ToneChip, 'Borrowed'), findsOneWidget);
      expect(find.text('Check in'), findsOneWidget);
    });

    // Poor was removed 2026-12-16: Broken says what it was for.
    Future<void> openConditions(WidgetTester tester) async {
      final field = find.byType(DropdownButtonFormField<ItemCondition>);
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
    }

    testWidgets('a new tool is Excellent, Good, Fair or Broken', (
      tester,
    ) async {
      final app = await console(tester);
      await pump(app, tester);
      await openTab(tester, 'Tools');
      await tester.tap(find.text('Add new tool'));
      await tester.pumpAndSettle();
      await openConditions(tester);
      expect(
        {
          for (final item in tester.widgetList<DropdownMenuItem<ItemCondition>>(
            find.byType(DropdownMenuItem<ItemCondition>),
          ))
            item.value,
        },
        {
          ItemCondition.excellent,
          ItemCondition.good,
          ItemCondition.fair,
          ItemCondition.broken,
        },
      );
      expect(find.text('Poor'), findsNothing);
    });

    testWidgets('a tool still recorded as Poor is given another condition '
        'when it is edited', (tester) async {
      final app = await console(tester);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Cordless Drill',
        condition: ItemCondition.poor,
      );
      await pump(app, tester);
      await openTab(tester, 'Tools');
      expect(find.text('Poor'), findsOneWidget);

      await tester.tap(find.text('Cordless Drill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer used'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Choose the condition the tool is in.'), findsOneWidget);

      await openConditions(tester);
      await tester.tap(find.text('Fair').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        (await app.read(TableNames.tools, 'tool-2'))['condition'],
        ItemCondition.fair.id,
      );
    });

    testWidgets('a return sent as Poor by an older app waits for GSU to '
        'choose', (tester) async {
      final app = await console(tester);
      final loan = await app.data.lendTool('tool-1');
      expect(
        (await app.data.tools.returnTool(
          loanId: loan.id,
          scannedCode: 'TOOL-TL-0001',
          conditionOnReturn: ItemCondition.poor,
          actor: technician,
        )).isSuccess,
        isTrue,
      );
      await pump(app, tester);
      await openTab(tester, 'Tools');
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Confirm return'),
      );
      expect(find.textContaining('no longer used'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

      await openConditions(tester);
      expect(find.text('Poor'), findsNothing);
      await tester.tap(find.text('Broken').last);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final tool = await app.read(TableNames.tools, 'tool-1');
      expect(tool['status'], ToolStatus.inRepair.id);
      expect(tool['condition'], ItemCondition.broken.id);
    });

    testWidgets('Back from repair, on the tool’s line, shelves it', (
      tester,
    ) async {
      final app = await console(tester);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Cordless Drill',
        status: ToolStatus.inRepair,
        condition: ItemCondition.broken,
      );
      await pump(app, tester);
      await openTab(tester, 'Tools');
      expect(find.text('Locked'), findsNothing);

      await tester.tap(find.text('Back from repair'));
      await tester.pumpAndSettle();
      final tool = await app.read(TableNames.tools, 'tool-2');
      expect(tool['status'], ToolStatus.available.id);
      expect(tool['condition'], ItemCondition.good.id);
      expect(find.text('Back from repair'), findsNothing);
    });

    testWidgets('the form asks what the tool is for', (tester) async {
      final app = await console(tester);
      await pump(app, tester);
      await openTab(tester, 'Tools');

      await tester.ensureVisible(find.text('Check out'));
      await tester.tap(find.text('Check out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Technician'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcus Wright').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Send checkout request'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Say what the tool is for.'), findsOneWidget);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        ToolStatus.available.id,
      );
    });
  });

  // Both the GSU Administrator's, 2026-12-14.
  group('the job a tool is for, and the tools not yet returned', () {
    Future<PersonnelHarness> withJob(WidgetTester tester) async {
      final app = await console(tester);
      await app.data.addReport('r1', workOrderId: 'wo-1');
      await app.data.addWorkOrder(
        'wo-1',
        reportIds: ['r1'],
        status: WorkOrderStatus.inProgress,
      );
      return app;
    }

    testWidgets('a checkout asks for the work order when the technician has '
        'one', (tester) async {
      final app = await withJob(tester);
      await pump(app, tester);
      await openTab(tester, 'Tools');

      await tester.ensureVisible(find.text('Check out'));
      await tester.tap(find.text('Check out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Technician'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcus Wright').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Purpose'),
        'Ceiling fan repair',
      );
      final send = find.widgetWithText(FilledButton, 'Send checkout request');
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text(ToolWorkOrderField.ask), findsOneWidget);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        ToolStatus.available.id,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(ToolWorkOrderField),
          matching: find.byType(DropdownButtonFormField<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Flickering lights').last);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();

      final request =
          (await app.data.firestore.collection(TableNames.toolRequests).get())
              .docs
              .single
              .data();
      expect(request['workOrderId'], 'wo-1');
    });

    testWidgets('Not yet returned lists who has each, since when and for '
        'what', (tester) async {
      final app = await withJob(tester);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Pipe Wrench',
      );
      await app.data.addTool(
        'tool-3',
        toolCode: 'TL-0003',
        name: 'Cordless Drill',
        status: ToolStatus.inRepair,
        condition: ItemCondition.broken,
      );
      await app.data.lendTool('tool-1', workOrderId: 'wo-1');
      await pump(app, tester);
      await openTab(tester, 'Tools');

      expect(find.text('Pipe Wrench'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^since \w+ \d+$')), findsOneWidget);
      expect(find.text(DisplayId.workOrder('wo-1')), findsOneWidget);

      await tester.tap(
        find.byKey(ToolsSection.filterKey(ToolFilter.notReturned)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fluke Multimeter'), findsOneWidget);
      // Not the one in the page's header.
      expect(
        find.descendant(
          of: find.byType(ToolsSection),
          matching: find.text('Marcus Wright'),
        ),
        findsOneWidget,
      );
      expect(find.text('Pipe Wrench'), findsNothing);
      expect(find.text('Cordless Drill'), findsNothing);

      await tester.tap(find.byKey(ToolsSection.filterKey(ToolFilter.inRepair)));
      await tester.pumpAndSettle();
      expect(find.text('Cordless Drill'), findsOneWidget);
      expect(find.text('Broken'), findsOneWidget);
      expect(find.text('Fluke Multimeter'), findsNothing);
    });

    testWidgets('the cards open the tools they count', (tester) async {
      final app = await withJob(tester);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Pipe Wrench',
      );
      await pump(app, tester);

      await tester.tap(find.text('Active tool loans'));
      await tester.pumpAndSettle();
      expect(find.text('Every tool has been returned.'), findsOneWidget);

      await tester.tap(find.text('Tools in repair'));
      await tester.pumpAndSettle();
      expect(find.text('No tool is in repair.'), findsOneWidget);

      await tester.tap(find.byKey(ToolsSection.filterKey(ToolFilter.all)));
      await tester.pumpAndSettle();
      expect(find.text('Pipe Wrench'), findsOneWidget);
    });
  });

  testWidgets('a waiting request is approved onto its work order', (
    tester,
  ) async {
    final app = await console(tester);
    await app.data.addReport('r1', workOrderId: 'w1');
    await app.data.addWorkOrder(
      'w1',
      reportIds: ['r1'],
      status: WorkOrderStatus.inProgress,
    );
    await app.data.requests.submit(
      requestId: 'rq-1',
      workOrderId: 'w1',
      items: [
        MaterialLine(
          inventoryItemId: 'inv-led',
          itemName: 'LED Bulbs',
          quantity: 4,
          unitOfMeasurement: 'units',
        ),
      ],
      actor: FirestoreHarness.technician,
      note: 'Two more fixtures are out.',
    );
    await pump(app, tester);

    // The Requests tab counts what waits, before it is opened.
    expect(find.bySemanticsLabel('Requests (1)'), findsOneWidget);
    await openTab(tester, 'Requests');
    expect(find.text('Material requests'), findsOneWidget);
    expect(find.text('4 units of LED Bulbs'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve').last);
    await tester.pumpAndSettle();

    final request = await app.read(TableNames.materialRequests, 'rq-1');
    expect(request['status'], 'approved');
    final allocated = await app.data.firestore
        .collection(TableNames.workOrders)
        .doc('w1')
        .collection(TableNames.materialsAllocated)
        .doc('inv-led')
        .get();
    expect(allocated.data()?['quantity'], 4);
    expect(find.text('No request is waiting for review.'), findsOneWidget);
    expect(find.bySemanticsLabel('Requests (1)'), findsNothing);
    expect(find.bySemanticsLabel('Requests'), findsOneWidget);
  });

  testWidgets('Scan QR opens the tool whose label was read', (tester) async {
    final app = await console(tester)
      ..nextScan = 'TOOL-TL-0001';
    await pump(app, tester);
    await openTab(tester, 'Tools');

    await tester.tap(find.text('Scan QR'));
    await tester.pumpAndSettle();

    expect(app.scans, 1);
    expect(find.text('Send to repair'), findsOneWidget);
    expect(find.text('LOANS'), findsOneWidget);
  });

  testWidgets('a tool’s QR label downloads as a PDF', (tester) async {
    final app = await console(tester);
    await pump(app, tester);
    await openTab(tester, 'Tools');

    await tester.ensureVisible(find.byTooltip('QR label for TL-0001'));
    await tester.tap(find.byTooltip('QR label for TL-0001'));
    await tester.pumpAndSettle();
    expect(find.text('TOOL-TL-0001'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Download label'));
      // The PDF is laid out off the frame clock.
      for (var i = 0; i < 50 && app.downloads.savedBytes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    final saved = app.downloads.savedBytes.single;
    expect(saved.fileName, 'label-tool-tl-0001.pdf');
    expect(saved.mimeType, 'application/pdf');
    expect(String.fromCharCodes(saved.bytes.take(5)), '%PDF-');
  });

  // Export Report (2026-12-16; View report, 2026-12-13): a period, its
  // table, then Export report, under the X.
  testWidgets('Export Report: how often each tool was used this month, the '
      'materials and their value, and the PDF', (tester) async {
    final app = await console(tester);
    await app.data.lendTool('tool-1');
    await pump(app, tester);
    await openTab(tester, 'Tools');

    await tester.tap(find.byKey(InventoryDeskHeader.reportKey));
    await tester.pumpAndSettle();

    // On the open tab's report, this month.
    final window = find.byType(ReportWindow);
    expect(find.text('Monthly Tool Usage Report'), findsOneWidget);
    expect(find.text('Times each tool was borrowed (1)'), findsOneWidget);
    expect(find.text('Not yet returned (1)'), findsOneWidget);
    expect(find.text('Checkouts (1)'), findsOneWidget);
    // In each of the three.
    expect(
      find.descendant(of: window, matching: find.text('Marcus Wright')),
      findsNWidgets(3),
    );
    // The services are the work order report's.
    expect(find.byKey(ReportWindow.groupKey(null)), findsNothing);
    // Tool usage is read by the day, week, month or chosen days: no
    // Quarterly or Yearly (Chris, 2026-12-13).
    Finder period(String label) =>
        find.descendant(of: window, matching: find.text(label));
    for (final label in ['Daily', 'Weekly', 'Monthly', 'Custom']) {
      expect(period(label), findsOneWidget, reason: label);
    }
    expect(period('Quarterly'), findsNothing);
    expect(period('Yearly'), findsNothing);

    await tester.tap(find.text('Materials usage'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly Materials Usage Report'), findsOneWidget);
    expect(find.text('Materials used (0)'), findsOneWidget);
    expect(find.text('Stock on hand and its value (2)'), findsOneWidget);
    // 40 × ₱100 and 2 × ₱50.
    expect(
      find.descendant(of: window, matching: find.text('₱4,100.00')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(ReportExportMenu.buttonKey));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ReportExportMenu.rowKey(ReportFormat.pdf)));
      for (var i = 0; i < 50 && app.downloads.opened.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pump();
    final opened = app.downloads.opened.single;
    expect(opened.fileName, startsWith('gsuhub-materials-usage-monthly-'));
    expect(String.fromCharCodes(opened.bytes.take(5)), '%PDF-');

    // Materials keep every period; a year read there becomes this month
    // on Tool usage, which has no Yearly.
    await tester.tap(period('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('Yearly Materials Usage Report'), findsOneWidget);
    await tester.tap(find.text('Tool usage'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly Tool Usage Report'), findsOneWidget);
    expect(period('Yearly'), findsNothing);
  });
}
