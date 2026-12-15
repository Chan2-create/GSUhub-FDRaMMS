import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';

/// The steps GSU's paper forms add to the workflow (2026-12-05), end to
/// end over the in-memory backend: the technician's diagnosis, on hold
/// with a reason, returning unused material, and on the console the
/// requestor's answer, rework, issuing material and the date needed.
void main() {
  Future<PersonnelHarness> technicianAt(
    WidgetTester tester, {
    WorkOrderStatus status = WorkOrderStatus.inProgress,
    bool diagnosed = false,
    Future<void> Function(PersonnelHarness app)? seed,
  }) async {
    final app = PersonnelHarness();
    await app.seedJob(status: status, diagnosed: diagnosed);
    await seed?.call(app);
    await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));
    return app;
  }

  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<ButtonStyleButton>(button).onPressed != null;

  group('the Utility app', () {
    testWidgets('Mark Complete waits for the diagnosis, recorded on the '
        'page', (tester) async {
      final app = await technicianAt(tester);

      final complete = find.byKey(const ValueKey('mark-complete'));
      await reveal(tester, complete);
      expect(enabled(tester, complete), isFalse);
      expect(find.text('Record the work description'), findsOneWidget);

      await reveal(tester, find.text('Record'), up: true);
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'What you found'),
        'Two ballasts are burnt out; the wiring is fine.',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      final workOrder = await app.read(TableNames.workOrders, 'wo-1');
      expect(
        workOrder['diagnosis'],
        'Two ballasts are burnt out; the wiring is fine.',
      );
      expect(workOrder['diagnosedBy'], fakeTechnician.uid);
      expect(
        find.text('Two ballasts are burnt out; the wiring is fine.'),
        findsOneWidget,
      );
      expect(find.text('Record the work description'), findsNothing);
      // And for the notes, and a proof photo on a task (2026-12-10), once
      // the saved notice has gone from in front of it.
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'e.g. Replaced both ballasts and tested the lights.',
        ),
        'Replaced both ballasts.',
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(Scrollable).first,
        const Offset(0, 3000),
        3000,
      );
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Upload Proof'));
      await tester.tap(find.text('Upload Proof'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await reveal(tester, complete);
      expect(enabled(tester, complete), isTrue);
    });

    testWidgets('on hold needs the diagnosis first', (tester) async {
      final app = await technicianAt(tester);

      await tester.tap(find.text('Put on hold'));
      await tester.pumpAndSettle();

      expect(
        find.text('Record the work description first: what you found.'),
        findsOneWidget,
      );
      expect(find.text('Put the work on hold'), findsNothing);
      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
    });

    testWidgets('on hold with a reason, then resumed', (tester) async {
      final app = await technicianAt(
        tester,
        diagnosed: true,
        seed: (app) => app.data.addPersonnel('admin-1', role: UserRole.admin),
      );

      await tester.tap(find.text('Put on hold'));
      await tester.pumpAndSettle();
      final hold = find.widgetWithText(FilledButton, 'Put on hold');
      // A reason is picked first; Other also needs the words.
      expect(enabled(tester, hold), isFalse);
      await tester.tap(find.text('Other'));
      await tester.pump();
      expect(enabled(tester, hold), isFalse);
      await tester.tap(find.text('Parts not available'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('hold-details')),
        'Ballast on order',
      );
      await tester.pump();
      await tester.tap(hold);
      await tester.pumpAndSettle();

      final held = await app.read(TableNames.workOrders, 'wo-1');
      expect(held['status'], WorkOrderStatus.onHold.id);
      expect(held['holdReason'], 'Parts not available: Ballast on order');
      expect(
        (await app.read(TableNames.damageReports, 'rep-1'))['status'],
        ReportStatus.onHold.id,
      );
      // GSU is told.
      final notices = await app.data.notifications();
      expect(notices.where((n) => n['type'] == 'workOnHold'), isNotEmpty);
      expect(
        find.text('Parts not available: Ballast on order'),
        findsOneWidget,
      );

      await tester.tap(find.text('Resume work'));
      await tester.pumpAndSettle();
      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
      expect(find.text('Put on hold'), findsOneWidget);
    });

    testWidgets('unused issued material goes back to the store', (
      tester,
    ) async {
      final app = await technicianAt(
        tester,
        diagnosed: true,
        seed: (app) async {
          await app.data.allocations.allocate(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 4,
            actor: FirestoreHarness.admin,
          );
          final issued = await app.data.allocations.issue(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 4,
            actor: FirestoreHarness.admin,
          );
          expect(issued.isSuccess, isTrue);
        },
      );
      // Issued: out of the store.
      expect(
        (await app.read(
          TableNames.inventoryItems,
          'inv-led',
        ))['quantityAvailable'],
        6,
      );

      await reveal(tester, find.text('Issued to you'));
      expect(
        find.textContaining('Issued 4 · used 0 · returned 0'),
        findsOneWidget,
      );
      await reveal(tester, find.byTooltip('Actions for LED Bulbs'));
      await tester.tap(find.byTooltip('Actions for LED Bulbs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return unused'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Returning'), '3');
      await tester.pump();
      await tester.tap(find.text('Return to the store'));
      await tester.pumpAndSettle();

      expect(
        (await app.read(
          TableNames.inventoryItems,
          'inv-led',
        ))['quantityAvailable'],
        9,
      );
      final balance = (await app.data.allocations.reconciliation('wo-1'))
          .fold((value) => value.single, (failure) => fail(failure.message));
      expect(balance.issued, 4);
      expect(balance.returned, 3);
      expect(balance.unused, 1);
      expect(
        find.textContaining('Issued 4 · used 0 · returned 3'),
        findsOneWidget,
      );
    });

    testWidgets('more than is unused cannot be returned', (tester) async {
      final app = await technicianAt(
        tester,
        diagnosed: true,
        seed: (app) async {
          await app.data.allocations.allocate(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 2,
            actor: FirestoreHarness.admin,
          );
          await app.data.allocations.issue(
            workOrderId: 'wo-1',
            inventoryItemId: 'inv-led',
            quantity: 2,
            actor: FirestoreHarness.admin,
          );
        },
      );

      await reveal(tester, find.byTooltip('Actions for LED Bulbs'));
      await tester.tap(find.byTooltip('Actions for LED Bulbs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return unused'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Returning'), '5');
      await tester.pump();
      await tester.tap(find.text('Return to the store'));
      await tester.pumpAndSettle();

      // Refused, with the reason, and the sheet stays open.
      expect(find.text('Return to the store'), findsOneWidget);
      expect(
        (await app.read(
          TableNames.inventoryItems,
          'inv-led',
        ))['quantityAvailable'],
        8,
      );
    });
  });

  group('the console', () {
    Future<PersonnelHarness> console(
      WidgetTester tester,
      String start, {
      Future<void> Function(PersonnelHarness app)? seed,
      WorkOrderStatus status = WorkOrderStatus.inProgress,
    }) async {
      final app = PersonnelHarness(signedIn: fakeAdministrator);
      await app.seedJob(status: status, diagnosed: true);
      await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
      await seed?.call(app);
      await app.pump(tester, start: start, size: const Size(1440, 1000));
      return app;
    }

    testWidgets('the work order shows the diagnosis', (tester) async {
      await console(tester, RoutePaths.adminWorkOrderDetailFor('wo-1'));

      expect(find.text('Diagnosis'), findsWidgets);
      expect(find.text('The ballast is burnt out.'), findsOneWidget);
    });

    testWidgets('pre-assigned material is issued from the work order', (
      tester,
    ) async {
      final app = await console(
        tester,
        RoutePaths.adminWorkOrderDetailFor('wo-1'),
        seed: (app) => app.data.allocations.allocate(
          workOrderId: 'wo-1',
          inventoryItemId: 'inv-led',
          quantity: 3,
          actor: FirestoreHarness.admin,
        ),
      );

      final issue = find.byKey(const ValueKey('issue-inv-led'));
      await tester.ensureVisible(issue);
      await tester.pumpAndSettle();
      await tester.tap(issue);
      await tester.pumpAndSettle();
      expect(find.text('Issue LED Bulbs'), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)),
        '2',
      );
      await tester.tap(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(FilledButton, 'Issue'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        (await app.read(
          TableNames.inventoryItems,
          'inv-led',
        ))['quantityAvailable'],
        8,
      );
      expect(find.textContaining('Issued 2 units · used 0'), findsOneWidget);
    });

    testWidgets('"not fixed" is shown on the report, and it is reopened for '
        'rework', (tester) async {
      final app = await console(
        tester,
        RoutePaths.adminReportDetailFor('rep-1'),
        status: WorkOrderStatus.completed,
        seed: (app) async {
          await app.data.addReport(
            'rep-1',
            status: ReportStatus.completed,
            workOrderId: 'wo-1',
            confirmation: RepairConfirmation.notFixed,
            confirmationNote: 'Still flickers after a minute.',
          );
        },
      );

      expect(find.text("Requestor's confirmation"), findsOneWidget);
      expect(find.text('Still flickers after a minute.'), findsOneWidget);

      final reopen = find.byKey(const ValueKey('reopen-for-rework'));
      await tester.ensureVisible(reopen);
      await tester.pumpAndSettle();
      await tester.tap(reopen);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Note to the technician (optional)'),
        'Check the starter too.',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Reopen for rework'),
        ),
      );
      await tester.pumpAndSettle();

      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
      final report = await app.read(TableNames.damageReports, 'rep-1');
      expect(report['status'], ReportStatus.inProgress.id);
      expect(report['requestorConfirmation'], isNull);
    });

    testWidgets('scheduling after the date needed is warned of', (
      tester,
    ) async {
      final app = await console(
        tester,
        RoutePaths.adminWorkOrderDetailFor('wo-1'),
      );
      // The requestor needs it by yesterday: any working day is later.
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await app.data.firestore
          .collection(TableNames.damageReports)
          .doc('rep-1')
          .update({
            'dateNeeded': DateTime(
              yesterday.year,
              yesterday.month,
              yesterday.day,
            ),
          });
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('reschedule-work-order')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('date-needed-warning')), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('reschedule-work-order-date')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('date-needed-warning')), findsOneWidget);
      expect(
        find.textContaining('Later than the requestor needs it'),
        findsOneWidget,
      );
    });
  });
}

/// Scrolls [finder] to the middle of the page, clear of the bottom bar.
/// [up]: it lies above what is on screen.
Future<void> reveal(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    up ? -300 : 300,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}
