import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/table_names.dart';
import 'package:gsuhub/core/enums/task_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/work_orders/presentation/work_order_controller.dart';
import 'package:gsuhub/features/work_orders/presentation/work_orders_screen.dart';

import '../support/fake_firestore_repositories.dart';
import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart' show currentPath;

/// The console's work-order page (Objective 5.A–5.B): the administrator
/// adds tasks, and signs off or sends back the technician's report.
void main() {
  Future<PersonnelHarness> console(
    WidgetTester tester, {
    WorkOrderStatus status = WorkOrderStatus.pending,
    bool submitted = false,
    String? start,
  }) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.seedJob(status: status, diagnosed: submitted);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    if (submitted) {
      final filed = await app.data.accomplishments.submit(
        reportId: 'acc-1',
        workOrderId: 'wo-1',
        completionNotes: 'Replaced the ballast and tested every tube.',
        photoUrls: const ['https://storage.test/after.jpg'],
        materialsUsed: const [],
        actor: FirestoreHarness.technician,
      );
      expect(filed.isSuccess, isTrue);
    }
    await app.pump(
      tester,
      start: start ?? RoutePaths.adminWorkOrderDetailFor('wo-1'),
      size: const Size(1440, 1000),
    );
    return app;
  }

  testWidgets('the administrator adds a task, and the technician is told', (
    tester,
  ) async {
    final app = await console(tester);
    final noticesBefore = (await app.data.notifications()).length;

    await tester.enterText(
      find.widgetWithText(TextField, 'Task'),
      'Replace the switch cover',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Add task'));
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();

    expect(await app.data.count(TableNames.tasks), 2);
    expect(find.text('Replace the switch cover'), findsOneWidget);
    expect(
      find.text('Task added. The technician has been told.'),
      findsOneWidget,
    );
    final notices = await app.data.notifications();
    expect(notices, hasLength(noticesBefore + 1));
    expect(
      notices.where((notice) => notice['recipientId'] == 'personnel-1'),
      isNotEmpty,
    );
  });

  testWidgets('signing off the report completes the work order', (
    tester,
  ) async {
    final app = await console(
      tester,
      status: WorkOrderStatus.inProgress,
      submitted: true,
    );
    expect(find.text('Accomplishment report'), findsOneWidget);

    await tester.ensureVisible(find.text('Approve and sign off'));
    await tester.tap(find.text('Approve and sign off'));
    await tester.pumpAndSettle();

    expect(await app.workOrderStatus(), WorkOrderStatus.completed.id);
    final report = await app.read(TableNames.accomplishmentReports, 'acc-1');
    expect(report['reviewedBy'], fakeAdministrator.uid);
    expect(
      find.text('Signed off. The work order is completed.'),
      findsOneWidget,
    );
    expect(find.text('Approve and sign off'), findsNothing);
  });

  // Seen in the practice run (ADR §77), fixed 2026-12-22: on signed-off
  // work the note is kept as it was, and a task the technician left
  // unticked says so.
  testWidgets('signed-off work keeps its note and shows unticked tasks', (
    tester,
  ) async {
    final app = PersonnelHarness(signedIn: fakeAdministrator);
    await app.seedJob(status: WorkOrderStatus.completed, diagnosed: true);
    await app.data.addPersonnel(fakeAdministrator.uid, role: UserRole.admin);
    await app.data.firestore
        .collection(TableNames.workOrders)
        .doc('wo-1')
        .update({'adminNotes': 'Bring the long ladder.'});
    await app.data.firestore.collection(TableNames.tasks).doc('task-1').update({
      'status': TaskStatus.inProgress.id,
    });
    await app.pump(
      tester,
      start: RoutePaths.adminWorkOrderDetailFor('wo-1'),
      size: const Size(1440, 1000),
    );

    expect(find.text('Bring the long ladder.'), findsOneWidget);
    expect(
      find.text('This work order is Completed; the note no longer changes.'),
      findsOneWidget,
    );
    expect(find.text('Save note'), findsNothing);
    expect(find.textContaining('Not ticked off'), findsOneWidget);
    expect(find.textContaining('In progress'), findsNothing);
  });

  testWidgets('sending it back reopens the work, with the note', (
    tester,
  ) async {
    final app = await console(
      tester,
      status: WorkOrderStatus.inProgress,
      submitted: true,
    );

    await tester.ensureVisible(find.text('Send back for rework'));
    await tester.tap(find.text('Send back for rework'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'What still needs doing'),
      'Two clips on the next panel are loose too.',
    );
    await tester.pump();
    await tester.tap(find.text('Send back'));
    await tester.pumpAndSettle();

    final workOrder = await app.read(TableNames.workOrders, 'wo-1');
    expect(workOrder['status'], WorkOrderStatus.inProgress.id);
    expect(
      workOrder['adminNotes'],
      'Two clips on the next panel are loose too.',
    );
    expect(
      find.text('Sent back. The technician has been told.'),
      findsOneWidget,
    );
  });

  testWidgets('Reschedule asks for a working day and a reason, and moves the '
      'target date (2026-11-26)', (tester) async {
    final app = await console(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('reschedule-work-order')),
    );
    await tester.tap(find.byKey(const ValueKey('reschedule-work-order')));
    await tester.pumpAndSettle();
    expect(find.text('Reschedule this work order'), findsOneWidget);

    // Both are required.
    await tester.tap(find.byKey(const ValueKey('reschedule-work-order-save')));
    await tester.pumpAndSettle();
    expect(find.text('Choose the new date.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reschedule-work-order-date')));
    await tester.pumpAndSettle();
    // The picker opens on a working day; OK keeps it.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reschedule-work-order-save')));
    await tester.pumpAndSettle();
    expect(find.text('Give the reason for rescheduling.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('reschedule-work-order-reason')),
      'The replacement ballast arrives next week.',
    );
    await tester.tap(find.byKey(const ValueKey('reschedule-work-order-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rescheduled to'), findsOneWidget);
    final saved = await app.read(TableNames.workOrders, 'wo-1');
    final day = (saved['scheduledFor'] as Timestamp).toDate().toLocal();
    expect(day.weekday, lessThan(DateTime.saturday));
  });

  testWidgets('the administrator reassigns open work, and everyone is told', (
    tester,
  ) async {
    final app = await console(tester);
    await app.data.addPersonnel('personnel-2', fullName: 'Juan Luna');
    await tester.pumpAndSettle();

    // Reassign staff, at the top of the work order (2026-11-26).
    await tester.ensureVisible(
      find.byKey(const ValueKey('reassign-work-order')),
    );
    await tester.tap(find.byKey(const ValueKey('reassign-work-order')));
    await tester.pumpAndSettle();
    expect(find.text('Reassign staff'), findsWidgets);
    expect(
      find.textContaining('Electrical work goes to Electrician'),
      findsOneWidget,
    );

    await tester.tap(find.text('Juan Luna'));
    await tester.pumpAndSettle();
    // A reason is required.
    await tester.tap(find.byKey(const ValueKey('reassign-save')));
    await tester.pumpAndSettle();
    expect(find.text('Give the reason for reassigning.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('reassign-reason')),
      'Marcus is on leave this week.',
    );
    await tester.tap(find.byKey(const ValueKey('reassign-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Reassigned to Juan Luna.'), findsOneWidget);
    final workOrder = await app.read(TableNames.workOrders, 'wo-1');
    expect(workOrder['assignedPersonnelIds'], ['personnel-2']);
    final task = await app.read(TableNames.tasks, 'task-1');
    expect(
      task['assignedTo'],
      'personnel-2',
      reason: "the work's task goes too",
    );
    final notices = await app.data.notifications();
    expect(
      notices.where(
        (n) =>
            n['recipientId'] == 'personnel-2' && n['title'] == 'New work order',
      ),
      isNotEmpty,
    );
    expect(
      notices.where(
        (n) =>
            n['recipientId'] == 'personnel-1' &&
            n['title'] == 'Work reassigned',
      ),
      isNotEmpty,
    );
  });

  // GSU holds work from the console, with a reason, even before the
  // technician has recorded a diagnosis; the technician is told
  // (2026-12-10).
  testWidgets('GSU puts work on hold and resumes it; the technician is told', (
    tester,
  ) async {
    final app = await console(tester, status: WorkOrderStatus.inProgress);
    expect(
      (await app.read(TableNames.workOrders, 'wo-1'))['diagnosis'],
      isNull,
    );

    final hold = find.byKey(const ValueKey('hold-work-order'));
    await tester.ensureVisible(hold);
    await tester.tap(hold);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hold-parts')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hold-confirm')));
    await tester.pumpAndSettle();

    expect(await app.workOrderStatus(), WorkOrderStatus.onHold.id);
    expect(
      (await app.read(TableNames.workOrders, 'wo-1'))['holdReason'],
      'Parts not available',
    );
    expect(find.textContaining('On hold. The technician'), findsOneWidget);
    var notices = await app.data.notifications();
    expect(
      notices.where(
        (n) =>
            n['recipientId'] == 'personnel-1' &&
            (n['body'] as String).contains('Stop the work until it is resumed'),
      ),
      hasLength(1),
    );
    // Put on hold is gone; the hold notice offers Resume work.
    expect(hold, findsNothing);

    final resume = find.widgetWithText(TextButton, 'Resume work');
    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await tester.pumpAndSettle();

    expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
    notices = await app.data.notifications();
    expect(
      notices.where(
        (n) =>
            n['recipientId'] == 'personnel-1' &&
            (n['body'] as String).contains('You can carry on with the work'),
      ),
      hasLength(1),
    );
  });

  testWidgets('work sent for review cannot be reassigned', (tester) async {
    await console(tester, status: WorkOrderStatus.inProgress, submitted: true);

    expect(find.widgetWithText(TextButton, 'Reassign'), findsNothing);
  });

  // The board cannot skip the sign-off (Objective 7.B; found testing on
  // live, 2026-10-20).
  group('the board and the sign-off', () {
    testWidgets('work waiting for sign-off opens at its report to review', (
      tester,
    ) async {
      final app = await console(
        tester,
        status: WorkOrderStatus.inProgress,
        submitted: true,
        start: RoutePaths.adminWorkOrders,
      );
      expect(await app.workOrderStatus(), WorkOrderStatus.forReview.id);

      await tester.tap(find.byTooltip('Actions for #WO-1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review the accomplishment report'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.adminWorkOrderDetailFor('wo-1'));
      expect(find.text('Approve and sign off'), findsOneWidget);
      expect(
        await app.workOrderStatus(),
        WorkOrderStatus.forReview.id,
        reason: 'nothing moved on the way',
      );
    });

    testWidgets('work in progress has no move on the board', (tester) async {
      await console(
        tester,
        status: WorkOrderStatus.inProgress,
        start: RoutePaths.adminWorkOrders,
      );

      // Its menu offers no move and no review: it goes for review when
      // the technician submits the report.
      await tester.tap(find.byTooltip('Actions for #WO-1'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Move to'), findsNothing);
      expect(find.text('Review the accomplishment report'), findsNothing);
    });

    testWidgets('a drop on For Review or Completed is refused, with why', (
      tester,
    ) async {
      final app = await console(
        tester,
        status: WorkOrderStatus.inProgress,
        start: RoutePaths.adminWorkOrders,
      );
      final context = tester.element(find.byType(WorkOrdersScreen));
      final workOrder = switch (await app.data.workOrders.getById('wo-1')) {
        Success(:final value) => value,
        Error(:final failure) => fail(failure.message),
      };
      final controller = ProviderScope.containerOf(context)
          .read(workOrderControllerProvider);

      await controller.move(
        context: context,
        workOrder: workOrder,
        to: WorkOrderStatus.forReview,
      );
      await tester.pump();
      expect(
        find.text(
          'Work goes to For Review when its technician submits the '
          'accomplishment report.',
        ),
        findsOneWidget,
      );

      await controller.move(
        context: context,
        workOrder: workOrder,
        to: WorkOrderStatus.completed,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sign off the accomplishment report'),
        findsOneWidget,
      );
      expect(await app.workOrderStatus(), WorkOrderStatus.inProgress.id);
    });
  });
}
