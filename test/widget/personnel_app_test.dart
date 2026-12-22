import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/item_condition.dart';
import 'package:gsuhub/core/enums/task_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/qr_codes/domain/personnel_scan_resolver.dart';
import 'package:gsuhub/features/tools/presentation/widgets/tool_work_order_field.dart';
import 'package:gsuhub/features/work_orders/presentation/personnel/widgets/next_step.dart';
import 'package:gsuhub/shells/mobile/brand_header.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart' show currentPath;

/// The personnel app (Objective 5.A–5.C), end to end over an in-memory
/// Firestore: what the technician sees, and what each action writes.
void main() {
  group('home (5.A)', () {
    testWidgets('greets the technician with the day and their work', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester);

      expect(find.textContaining('Marcus Wright'), findsOneWidget);
      expect(find.text("Today's Tasks"), findsOneWidget);
      expect(find.text('Replace the ballast'), findsOneWidget);
      expect(find.text('My Work Orders'), findsOneWidget);
      expect(find.text('Flickering lights'), findsWidgets);
    });

    testWidgets('ticking a task on pending work starts the work', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester);

      await tester.tap(find.bySemanticsLabel('Mark as done'));
      await tester.pumpAndSettle();

      final task = await app.read(TableNames.tasks, 'task-1');
      expect(task['status'], 'completed');
      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
      expect(find.bySemanticsLabel('Mark as not done'), findsOneWidget);
    });

    testWidgets('the tabs and the bell lead where they say', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester);

      await tester.tap(find.text('Tasks').last);
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelTasks);
      expect(find.text('Today'), findsOneWidget);

      await tester.tap(find.text('Materials').last);
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelMaterials);
      expect(find.text('Materials & Tools'), findsOneWidget);

      // The bell stays in this app's header: Help took its place only in
      // the faculty one (2026-11-26).
      expect(find.byKey(BrandHeader.helpKey), findsNothing);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelAlerts);
    });

    testWidgets('a work order card opens the work order', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester);

      await tester.tap(find.text('View all'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelWorkOrders);

      await tester.tap(find.text('Flickering lights').first);
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelWorkOrderFor('wo-1'));
      expect(find.text('Start work'), findsOneWidget);
    });
  });

  group('work order (5.B)', () {
    testWidgets('Start work moves it to in progress, after the safety '
        'check', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      // The form's start and finish times, neither yet (2026-12-13).
      expect(find.text('STARTED'), findsOneWidget);
      expect(find.text('FINISHED'), findsOneWidget);
      expect(find.text('Not yet'), findsNWidgets(2));

      await tester.tap(find.text('Start work'));
      await tester.pumpAndSettle();

      // THINK SAFETY!!! first, with the electrical job's own line.
      expect(find.text('THINK SAFETY!!!'), findsOneWidget);
      expect(
        find.textContaining('Switch off the power at the breaker'),
        findsOneWidget,
      );
      expect(await app.workOrderStatus(), WorkOrderStatus.pending.id);
      await tester.tap(find.text("I'm ready, start work"));
      await tester.pumpAndSettle();

      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
      expect(
        find.text('Work started. The requestor has been told.'),
        findsOneWidget,
      );
      expect(find.text('Start work'), findsNothing);
      expect(find.text('THINK SAFETY!!!'), findsNothing);
      // Started now has its time; finished has not.
      expect(find.text('Not yet'), findsOneWidget);
    });

    testWidgets('Not yet on the safety check leaves the work pending', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      await tester.tap(find.text('Start work'));
      await tester.pumpAndSettle();
      // The sheet's button, not the strip's "Not yet" times behind it.
      await tester.tap(find.widgetWithText(TextButton, 'Not yet'));
      await tester.pumpAndSettle();

      expect(find.text('THINK SAFETY!!!'), findsNothing);
      expect(await app.workOrderStatus(), WorkOrderStatus.pending.id);
      expect(find.text('Start work'), findsOneWidget);
    });

    testWidgets('the form names its boxes: Problem, Work Description', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      expect(find.text('PROBLEM'), findsOneWidget);
      expect(find.text('DAMAGE DESCRIPTION'), findsNothing);
      await reveal(tester, find.text('Work Description'));
      expect(find.text('Diagnosis'), findsNothing);
      expect(find.text('The ballast is burnt out.'), findsOneWidget);
      await reveal(tester, find.text('Work Details'));
      expect(find.text('Completion Notes'), findsNothing);
    });

    testWidgets('the page follows the Work Order Form, top to bottom', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      // The request half of the form (2026-12-13).
      expect(find.text('WORK ORDER'), findsOneWidget);
      // In the request, and again in Sign-off at the foot.
      expect(find.text('Requested by'), findsNWidgets(2));
      expect(find.text('Maria Santos'), findsNWidgets(2));
      expect(find.text('Date requested'), findsOneWidget);
      expect(find.text('Classroom/Office'), findsOneWidget);
      expect(find.text('Not recorded'), findsOneWidget);
      expect(find.textContaining('Reported by'), findsNothing);

      double top(Finder finder) => tester.getTopLeft(finder).dy;
      await reveal(tester, find.text('MATERIALS AND TOOLS RECONCILIATION'));
      expect(find.textContaining('IN is what GSU issued you'), findsOneWidget);
      expect(
        top(find.text('MATERIALS AND TOOLS RECONCILIATION')),
        lessThan(top(find.text('Pre-assigned Materials'))),
      );

      await reveal(tester, find.text('Mark Complete'));
      expect(
        find.text(
          'After you mark it complete: GSU inspects it → the requester '
          'confirms and rates it',
        ),
        findsOneWidget,
      );

      // The signatures, last.
      await reveal(tester, find.text('Sign-off'));
      expect(
        top(find.text('Work Details')),
        lessThan(top(find.text('Sign-off'))),
      );
      expect(find.text('Requested by'), findsWidgets);
      expect(find.text('Assigned to'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('GSU · After you mark it complete'), findsOneWidget);
      expect(find.text('Maria Santos · After GSU signs off'), findsOneWidget);
    });

    testWidgets('Sign-off follows the work: GSU checking, then the '
        'requester', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.forReview, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));
      await reveal(tester, find.text('Sign-off'));
      expect(find.text('GSU · Checking your work'), findsOneWidget);

      final signedOff = PersonnelHarness();
      await signedOff.seedJob(
        status: WorkOrderStatus.completed,
        diagnosed: true,
      );
      await signedOff.pump(
        tester,
        start: RoutePaths.personnelWorkOrderFor('wo-1'),
      );
      await reveal(tester, find.text('Sign-off'));
      expect(find.textContaining('GSU · Signed off'), findsOneWidget);
      expect(
        find.text('Maria Santos · Waiting for them to confirm'),
        findsOneWidget,
      );
    });

    // Mark Complete lets a task go unticked; once GSU signs off it must
    // not read as still going, or overdue (2026-12-22).
    testWidgets('a task left unticked on signed-off work reads "Not ticked '
        'off"', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.completed, diagnosed: true);
      // Started (a proof photo went up) and due three days ago.
      await app.data.addTask(
        'task-2',
        workOrderId: 'wo-1',
        status: TaskStatus.inProgress,
        dueDate: DateTime.now().subtract(const Duration(days: 3)),
      );
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));
      await reveal(tester, find.text('Not ticked off').first);

      expect(find.text('Not ticked off'), findsNWidgets(2));
      expect(find.textContaining('Overdue'), findsNothing);
    });

    // No Photo Evidence of its own since 2026-12-10: the photos are the
    // tasks' proof.
    testWidgets('Mark Complete waits for proof on a task and for the notes, '
        'and the checklist says which', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      final complete = find.byKey(const ValueKey('mark-complete'));
      await reveal(tester, complete);
      expect(
        find.text('2 things left before you mark it complete'),
        findsOneWidget,
      );
      expect(find.text('Photo Evidence'), findsNothing);
      expect(find.bySemanticsLabel('Add a photo'), findsNothing);
      expect(
        find.byKey(const ValueKey('completion-needs-proof')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(complete).onPressed, isNull);

      await uploadProof(tester);
      await reveal(tester, complete);
      expect(
        find.text('The proof photo from your task goes with this report.'),
        findsOneWidget,
      );
      // The photo itself, shown in the Work Details card.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('completion-proofs')),
          matching: find.bySemanticsLabel('Open photo'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('completion-needs-proof')),
        findsNothing,
      );

      // The notes are all that is left: the button waits for them too.
      expect(
        find.text('1 thing left before you mark it complete'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(complete).onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'e.g. Replaced both ballasts and tested the lights.',
        ),
        'Replaced the ballast.',
      );
      await tester.pump();
      expect(find.text('Ready to mark complete'), findsOneWidget);
      // A task not ticked is said, and does not stop it.
      expect(
        find.text('1 is not ticked; you can still submit'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(complete).onPressed, isNotNull);
      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
    });

    testWidgets('one button at the top does the next thing, from Start work '
        'to Mark Complete', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));
      final next = find.byKey(NextStepButton.buttonKey);
      Future<void> press(String caption, String label) async {
        expect(find.text(caption), findsOneWidget);
        expect(
          find.descendant(of: next, matching: find.text(label)),
          findsOneWidget,
          reason: caption,
        );
        await tester.ensureVisible(next);
        await tester.pumpAndSettle();
        await tester.tap(next);
        await tester.pumpAndSettle();
      }

      await press('NEXT STEP · 1 OF 4', 'Start work');
      await tester.tap(find.text("I'm ready, start work"));
      await tester.pumpAndSettle();

      await press('NEXT STEP · 2 OF 4', 'Record what you found');
      await tester.enterText(
        find.widgetWithText(TextField, 'What you found'),
        'The ballast is burnt out.',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      await press('NEXT STEP · 3 OF 4', 'Add a proof photo');
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      expect(find.text('Proof uploaded.'), findsOneWidget);

      // No notes yet: it goes to them, the keyboard ready.
      await press('NEXT STEP · 4 OF 4', 'Write what you did');
      final notes = find.widgetWithText(
        TextField,
        'e.g. Replaced both ballasts and tested the lights.',
      );
      expect(tester.widget<TextField>(notes).focusNode!.hasFocus, isTrue);
      await tester.enterText(notes, 'Replaced the ballast.');
      await tester.pump();

      // Then it files the report, once confirmed.
      await press('NEXT STEP · 4 OF 4', 'Mark Complete');
      expect(find.text('Mark complete?'), findsOneWidget);
      // The requestor hears once GSU signs it off, not now (2026-12-19).
      expect(
        find.text(
          'Your report goes to GSU for sign-off. Once GSU signs it off, the '
          'requestor is asked to confirm the repair.',
        ),
        findsOneWidget,
      );
      expect(find.text('1 task is not ticked off.'), findsOneWidget);
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(await app.workOrderStatus(), WorkOrderStatus.forReview.id);
      expect(next, findsNothing);
    });

    testWidgets('each line of the checklist goes to what it asks for', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      await reveal(tester, find.text('Record the work description'));
      expect(
        find.text('3 things left before you mark it complete'),
        findsOneWidget,
      );
      await tester.tap(find.text('Record the work description'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'What you found'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await reveal(tester, find.text('At least one, of the finished work'));
      await tester.tap(find.text('At least one, of the finished work'));
      await tester.pumpAndSettle();
      expect(find.text('Choose from gallery'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await reveal(tester, find.text('Write the work details'));
      await tester.tap(find.text('Write the work details'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.widgetWithText(
                TextField,
                'e.g. Replaced both ballasts and tested the lights.',
              ),
            )
            .focusNode!
            .hasFocus,
        isTrue,
      );
    });

    // Lost until 2026-12-16: the page was a lazy list, and scrolling up to
    // add a proof photo threw the notes below away.
    testWidgets('notes typed are still there after scrolling up for a proof '
        'photo', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      final notes = find.widgetWithText(
        TextField,
        'e.g. Replaced both ballasts and tested the lights.',
      );
      await reveal(tester, find.text('Mark Complete'));
      await tester.enterText(notes, 'Replaced the ballast.');
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await uploadProof(tester);
      await reveal(tester, find.byKey(const ValueKey('mark-complete')));
      expect(find.text('Replaced the ballast.'), findsOneWidget);
    });

    testWidgets('a task ticked done can still take its proof', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.data.addTask(
        'task-1',
        workOrderId: 'wo-1',
        status: TaskStatus.completed,
      );
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      await uploadProof(tester);
      final task = await app.read(TableNames.tasks, 'task-1');
      expect(task['status'], TaskStatus.completed.id);
      expect(task['proofPhotoUrls'], hasLength(1));
    });

    testWidgets('submitting the report sends the work for sign-off', (
      tester,
    ) async {
      final app = PersonnelHarness();
      await app.seedJob(status: WorkOrderStatus.inProgress, diagnosed: true);
      await app.pump(tester, start: RoutePaths.personnelWorkOrderFor('wo-1'));

      await uploadProof(tester);
      await reveal(tester, find.text('Mark Complete'));
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'e.g. Replaced both ballasts and tested the lights.',
        ),
        'Replaced the ballast and tested every tube.',
      );
      final complete = find.byKey(const ValueKey('mark-complete'));
      await reveal(tester, complete);
      await tester.tap(complete);
      await tester.pumpAndSettle();

      expect(find.text('Mark complete?'), findsOneWidget);
      expect(
        find.text('The proof photo from your task goes with it.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();

      expect(await app.workOrderStatus(), WorkOrderStatus.forReview.id);
      expect(await app.data.count(TableNames.accomplishmentReports), 1);
      // One upload, the task's proof; the report carries that photo.
      expect(app.storage.uploadedPaths.single, startsWith('tasks/task-1/'));
      final task = await app.read(TableNames.tasks, 'task-1');
      final filed = await app.data.firestore
          .collection(TableNames.accomplishmentReports)
          .get();
      expect(filed.docs.single.data()['photoUrls'], task['proofPhotoUrls']);
      expect(
        find.text('Report submitted. GSU will review it and sign it off.'),
        findsOneWidget,
      );

      // The technician can read back what they filed, and where its
      // review stands (Objective 7.B: "view accomplishment reports").
      await reveal(tester, find.text('Accomplishment Report'));
      expect(
        find.textContaining('Waiting for GSU to sign it off.'),
        findsOneWidget,
      );
      expect(
        find.text('Replaced the ballast and tested every tube.'),
        findsOneWidget,
      );
    });
  });

  group('scanning (5.C)', () {
    testWidgets('a scanned material is recorded on the work order', (
      tester,
    ) async {
      final app = PersonnelHarness()..nextScan = 'INV-INV-LED';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();
      expect(currentPath(tester), RoutePaths.personnelScanning);
      expect(find.text('LED Bulbs'), findsWidgets);

      await tester.tap(find.text('Record use on a work order'));
      await tester.pumpAndSettle();
      // The technician's only open work order is already chosen (7.B).
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.textContaining('Flickering lights'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Quantity used'),
        '3',
      );
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();

      final used = await app.data.firestore
          .collection(TableNames.workOrders)
          .doc('wo-1')
          .collection(TableNames.materialsUsed)
          .doc('inv-led')
          .get();
      expect(used.data()?['quantityUsed'], 3);
    });

    testWidgets('a scanned tool is borrowed, then returned, each confirmed '
        'by GSU', (tester) async {
      final app = PersonnelHarness()..nextScan = 'TOOL-TL-0001';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrow'));
      await tester.pumpAndSettle();
      // Which job it is for is asked, not assumed (2026-12-16).
      await tester.tap(find.text('Borrow').last);
      await tester.pumpAndSettle();
      expect(find.text(ToolWorkOrderField.ask), findsOneWidget);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'available',
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text(ToolWorkOrderField.noneLabel), findsWidgets);
      await tester.tap(find.textContaining('Flickering lights').last);
      await tester.pumpAndSettle();
      expect(find.text(ToolWorkOrderField.ask), findsNothing);
      await tester.tap(find.text('Borrow').last);
      await tester.pumpAndSettle();

      // Scanned: held for the technician until GSU confirms (2026-12-13).
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'reserved',
      );
      expect(find.text('Borrow'), findsNothing);
      expect(
        find.text(
          'Request sent. Wait for GSU to confirm before you take '
          'Fluke Multimeter.',
        ),
        findsOneWidget,
      );
      expect(find.text('You asked to borrow it'), findsOneWidget);
      expect(
        find.textContaining('Wait for GSU to confirm before you take it'),
        findsOneWidget,
      );

      // GSU confirms; the open page reads the tool again.
      expect(await app.data.confirmScanned(), 1);
      await tester.pumpAndSettle();
      final out = await app.read(TableNames.tools, 'tool-1');
      expect(out['status'], 'borrowed');
      expect(
        (await app.read(
          TableNames.toolLoans,
          out['currentLoanId'] as String,
        ))['workOrderId'],
        'wo-1',
      );

      // Lets the "Scanned" message go; it sits over the sheet's button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'borrowed',
      );
      expect(find.text('You scanned it to return'), findsOneWidget);

      expect(await app.data.confirmScanned(), 1);
      await tester.pumpAndSettle();
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'available',
      );
      expect(find.text('Borrow'), findsOneWidget);
    });

    testWidgets('a tool for no work order says so, and one that came back '
        'broken goes to repair', (tester) async {
      final app = PersonnelHarness()..nextScan = 'TOOL-TL-0001';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrow'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ToolWorkOrderField.noneLabel).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrow').last);
      await tester.pumpAndSettle();
      expect(await app.data.confirmScanned(), 1);
      await tester.pumpAndSettle();
      final out = await app.read(TableNames.tools, 'tool-1');
      expect(out['status'], 'borrowed');
      expect(
        (await app.read(
          TableNames.toolLoans,
          out['currentLoanId'] as String,
        ))['workOrderId'],
        isNull,
      );

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      // What Fair and Broken each mean is said where they are chosen;
      // Poor is not offered (2026-12-16).
      expect(find.byType(ChoiceChip), findsNWidgets(4));
      expect(find.byKey(const ValueKey('condition-poor')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('condition-fair')));
      await tester.pumpAndSettle();
      expect(find.text(ItemCondition.fair.meaning!), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('condition-broken')));
      await tester.pumpAndSettle();
      expect(find.text(ItemCondition.broken.meaning!), findsOneWidget);
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();
      expect(await app.data.confirmScanned(), 1);
      await tester.pumpAndSettle();

      final back = await app.read(TableNames.tools, 'tool-1');
      expect(back['status'], 'inRepair');
      expect(back['condition'], 'broken');
    });

    testWidgets('an unknown code says so', (tester) async {
      final app = PersonnelHarness()..nextScan = 'HELLO';
      await app.seedJob();
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();

      expect(find.text(PersonnelScanResolver.unregistered), findsOneWidget);
      expect(find.text('Scan again'), findsOneWidget);
      // Looking up the same unknown code again cannot help (2026-12-16).
      expect(find.text('Try again'), findsNothing);
    });

    // §3.4: "scan QR codes to access facility or asset information and
    // linked work orders". "Your work here" answers "was I sent here?":
    // finished work sits apart, under its own heading (2026-12-18).
    testWidgets('a scanned room shows open work apart from finished work', (
      tester,
    ) async {
      final app = PersonnelHarness()..nextScan = 'FAC-FAC-ENG-101';
      await app.data.addPersonnel(fakeTechnician.uid);
      await app.data.addRoom('fac-eng-101');
      await app.data.addRoom('fac-eng-203', room: 'Room 203');
      await app.data.addWorkOrder(
        'wo-open',
        reportIds: ['rep-1'],
        status: WorkOrderStatus.forReview,
        facilityId: 'fac-eng-101',
      );
      await app.data.addWorkOrder(
        'wo-done',
        reportIds: ['rep-2'],
        status: WorkOrderStatus.completed,
        title: 'Broken door knob',
        facilityId: 'fac-eng-101',
      );
      await app.data.addWorkOrder(
        'wo-elsewhere',
        reportIds: ['rep-3'],
        status: WorkOrderStatus.inProgress,
        title: 'Leaking faucet',
        facilityId: 'fac-eng-203',
      );
      await app.data.addWorkOrder(
        'wo-someone-else',
        reportIds: ['rep-4'],
        status: WorkOrderStatus.pending,
        title: 'Cracked window',
        facilityId: 'fac-eng-101',
        assignedPersonnelIds: const ['personnel-2'],
      );
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();

      expect(find.text('Engineering Building, Room 101'), findsOneWidget);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      // Waiting for GSU's sign-off is still the technician's work.
      expect(
        top(find.text('Flickering lights')),
        lessThan(top(find.text('Done here before'))),
      );
      expect(
        top(find.text('Broken door knob')),
        greaterThan(top(find.text('Done here before'))),
      );
      expect(find.text('Leaking faucet'), findsNothing);
      expect(find.text('Cracked window'), findsNothing);
    });

    testWidgets('a room with only finished work, or none, says so', (
      tester,
    ) async {
      final app = PersonnelHarness()..nextScan = 'FAC-FAC-ENG-101';
      await app.data.addPersonnel(fakeTechnician.uid);
      await app.data.addRoom('fac-eng-101');
      await app.data.addRoom('fac-eng-203', room: 'Room 203');
      await app.data.addWorkOrder(
        'wo-done',
        reportIds: ['rep-1'],
        status: WorkOrderStatus.completed,
        facilityId: 'fac-eng-101',
      );
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();
      expect(
        find.text('You have no open work here. Your finished work is below.'),
        findsOneWidget,
      );
      expect(find.text('Done here before'), findsOneWidget);
      expect(find.text('Flickering lights'), findsOneWidget);

      app.nextScan = 'FAC-FAC-ENG-203';
      await tester.tap(find.text('Scan again'));
      await tester.pumpAndSettle();
      expect(
        find.text('None of your work orders is at this place.'),
        findsOneWidget,
      );
      expect(find.text('Done here before'), findsNothing);
    });

    testWidgets('Materials & Tools scans with the bar\'s +, not a button of '
        'its own', (tester) async {
      final app = PersonnelHarness()..nextScan = 'INV-INV-LED';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      // The page's gold button did what the + does (2026-11-27).
      expect(find.text('Scan a material or tool'), findsNothing);
      expect(
        find.text(
          'Record what you use on each job, and the tools you borrow. '
          'Tap + to scan a material or tool.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();
      expect(app.scans, 1);
      expect(currentPath(tester), RoutePaths.personnelScanning);
      expect(find.text('LED Bulbs'), findsWidgets);
    });

    testWidgets('backing out of the scanner stays put', (tester) async {
      final app = PersonnelHarness();
      await app.seedJob();
      await app.pump(tester);

      await tester.tap(find.byTooltip('Scan a code'));
      await tester.pumpAndSettle();

      expect(app.scans, 1);
      expect(currentPath(tester), RoutePaths.personnelDashboard);
    });
  });

  // GSU's tool requests (2026-11-16): the console asks, the technician
  // confirms by scanning the tool.
  group('tool requests from GSU', () {
    Future<String> askToCollect(PersonnelHarness app) async =>
        (await app.data.tools.requestCheckOut(
          toolId: 'tool-1',
          personnelId: fakeTechnician.uid,
          checkoutAt: DateTime.now(),
          purpose: 'Ceiling fan repair',
          message: 'Bring the charger back too.',
          actor: FirestoreHarness.admin,
        )).fold((id) => id, (f) => fail(f.message));

    testWidgets('a checkout is confirmed by scanning the tool', (tester) async {
      final app = PersonnelHarness()..nextScan = 'TOOL-TL-0001';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      final id = await askToCollect(app);
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      // Waiting for you, with its count (2026-12-05; was From GSU).
      expect(find.text('Waiting for you'), findsOneWidget);
      expect(find.text('GSU checked out to you'), findsOneWidget);
      expect(find.text('For: Ceiling fan repair'), findsOneWidget);
      expect(find.text('“Bring the charger back too.”'), findsOneWidget);
      // The card's ⋮ holds the scan (2026-12-05; it was a button on
      // the card).
      await reveal(tester, find.byTooltip('Actions for Fluke Multimeter'));
      await tester.tap(find.byTooltip('Actions for Fluke Multimeter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Collect by scanning'));
      await tester.pumpAndSettle();

      expect(app.scans, 1);
      expect(find.text('Collect Fluke Multimeter'), findsOneWidget);
      await tester.tap(find.text('Collect'));
      await tester.pumpAndSettle();

      // Scanned: the tool is the technician's once GSU confirms
      // (2026-12-13).
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'reserved',
      );
      expect(
        (await app.read(TableNames.toolRequests, id))['status'],
        'scanned',
      );
      expect(find.text('Waiting for you'), findsNothing);
      expect(find.text('Waiting for GSU'), findsOneWidget);

      expect(await app.data.confirmScanned(), 1);
      await tester.pumpAndSettle();
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'borrowed',
      );
      expect(
        (await app.read(TableNames.toolRequests, id))['status'],
        'confirmed',
      );
      expect(find.text('Waiting for GSU'), findsNothing);
    });

    testWidgets('scanning the wrong tool confirms nothing', (tester) async {
      final app = PersonnelHarness()..nextScan = 'TOOL-TL-0002';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      await app.data.addTool(
        'tool-2',
        toolCode: 'TL-0002',
        name: 'Pipe Wrench',
      );
      await askToCollect(app);
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      await reveal(tester, find.byTooltip('Actions for Fluke Multimeter'));
      await tester.tap(find.byTooltip('Actions for Fluke Multimeter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Collect by scanning'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'That is Pipe Wrench (TL-0002), not Fluke Multimeter (TL-0001). '
          'Scan the QR code on Fluke Multimeter.',
        ),
        findsOneWidget,
      );
      expect(find.text('Collect'), findsNothing);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'reserved',
      );
    });

    testWidgets('a return GSU asked for is confirmed by scanning the tool', (
      tester,
    ) async {
      final app = PersonnelHarness()..nextScan = 'TOOL-TL-0001';
      await app.seedJob(status: WorkOrderStatus.inProgress);
      final loan = await app.data.lendTool('tool-1');
      final id = (await app.data.tools.requestReturn(
        loanId: loan.id,
        dueAt: DateTime.now().add(const Duration(hours: 3)),
        message: 'Please bring it to the GSU office.',
        actor: FirestoreHarness.admin,
      )).fold((id) => id, (f) => fail(f.message));
      await app.pump(tester, start: RoutePaths.personnelMaterials);

      expect(find.text('GSU asks for it back'), findsOneWidget);
      expect(find.text('AWAITING RETURN'), findsOneWidget);
      // Clear of the floating bar, whose gold + would take the tap. The
      // request's card comes first, then the tool's row: each has a ⋮.
      final actions = find.byTooltip('Actions for Fluke Multimeter').first;
      await reveal(tester, actions);
      await tester.tap(actions);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return by scanning'));
      await tester.pumpAndSettle();
      expect(find.text('Return Fluke Multimeter'), findsOneWidget);
      // The sheet scrolls: the request, the condition, the notes, then
      // the button.
      await tester.ensureVisible(find.text('Confirm return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm return'));
      await tester.pumpAndSettle();

      // Handed back; out until GSU confirms the return (2026-12-13).
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'borrowed',
      );
      expect(
        (await app.read(TableNames.toolRequests, id))['status'],
        'scanned',
      );
      expect(await app.data.confirmScanned(), 1);
      expect(
        (await app.read(TableNames.tools, 'tool-1'))['status'],
        'available',
      );
      expect(
        (await app.read(TableNames.toolRequests, id))['status'],
        'confirmed',
      );
    });
  });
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

/// Uploads a proof photo on the work order's task, from the gallery: what
/// goes with the accomplishment report since 2026-12-10.
Future<void> uploadProof(WidgetTester tester) async {
  // From the top, where the tasks are.
  await tester.fling(
    find.byType(Scrollable).first,
    const Offset(0, 3000),
    3000,
  );
  await tester.pumpAndSettle();
  final button = find.text('Upload Proof');
  await reveal(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose from gallery'));
  await tester.pumpAndSettle();
  // "Proof uploaded." times out, clear of Mark Complete.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
