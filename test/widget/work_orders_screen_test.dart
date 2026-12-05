import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/features/work_orders/presentation/widgets/kanban_board.dart';
import 'package:gsuhub/features/work_orders/presentation/work_orders_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/kpi_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_admin_backend.dart';

/// Work Order Management: board, filters and guarded moves (Objective 2.B).
void main() {
  WorkOrder order({
    required String id,
    required String title,
    WorkOrderStatus status = WorkOrderStatus.pending,
    PriorityLevel priority = PriorityLevel.medium,
    String facility = 'Engineering Building',
    List<String> assignees = const ['p1'],
    DateTime? scheduledFor,
    DateTime? completedAt,
  }) => WorkOrder(
    id: id,
    reportIds: ['rep-$id'],
    title: title,
    description: 'Seeded for test.',
    category: DamageCategory.electrical,
    priority: priority,
    status: status,
    assignedPersonnelIds: assignees,
    facilityName: facility,
    scheduledFor: scheduledFor,
    completedAt: completedAt,
    createdBy: 'admin-1',
    createdAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
    updatedAt: DateTime.now().toUtc(),
  );

  Future<FakeWorkOrderRepository> pump(
    WidgetTester tester,
    List<WorkOrder> workOrders, {
    Result<void> moveResult = const Result.success(null),
  }) async {
    tester.view
      ..physicalSize = const Size(1800, 1800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = FakeWorkOrderRepository(
      Result.success(workOrders),
      statusResult: moveResult,
    );

    await tester.pumpWidget(
      fakeAdminScope(
        workOrderRepository: repository,
        personnel: Result.success([
          fakePersonnel(id: 'p1', fullName: 'Marcus Wright'),
        ]),
        child: const MaterialApp(home: Scaffold(body: WorkOrdersScreen())),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  Finder onBoard(Finder finder) =>
      find.descendant(of: find.byType(KanbanBoard), matching: finder);

  Future<void> openMenu(WidgetTester tester, String id) async {
    await tester.tap(find.byTooltip('Actions for $id'));
    await tester.pumpAndSettle();
  }

  group('board', () {
    testWidgets('groups work orders into the four columns with counts', (
      tester,
    ) async {
      await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
        order(id: 'w2', title: 'Filter Replacement'),
        order(
          id: 'w3',
          title: 'HVAC Repair',
          status: WorkOrderStatus.inProgress,
        ),
      ]);

      expect(onBoard(find.text('Pending')), findsOneWidget);
      expect(onBoard(find.text('In progress')), findsOneWidget);
      expect(onBoard(find.text('For review')), findsOneWidget);
      expect(onBoard(find.text('Completed')), findsOneWidget);

      expect(find.text('Window Gasket'), findsOneWidget);
      expect(find.text('Filter Replacement'), findsOneWidget);
      expect(find.text('HVAC Repair'), findsOneWidget);
      // The Pending column's count reads 2, In progress 1.
      expect(onBoard(find.text('2')), findsOneWidget);
      expect(onBoard(find.text('1')), findsOneWidget);
    });

    testWidgets('shows the assignee, or says it is unassigned', (tester) async {
      await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
        order(id: 'w2', title: 'Orphan', assignees: const []),
      ]);

      expect(find.text('Marcus Wright'), findsOneWidget);
      expect(find.text('Unassigned'), findsOneWidget);
    });

    testWidgets('explains an empty board rather than showing nothing', (
      tester,
    ) async {
      await pump(tester, []);

      expect(find.textContaining('Task Assignment screen'), findsOneWidget);
    });
  });

  group('moving a work order', () {
    Future<void> moveVia(WidgetTester tester, String target) async {
      await openMenu(tester, '#WO-W1');
      await tester.tap(find.text('Move to $target'));
      await tester.pumpAndSettle();
    }

    testWidgets('offers only the moves the lifecycle allows', (tester) async {
      await pump(tester, [order(id: 'w1', title: 'Window Gasket')]);

      await openMenu(tester, '#WO-W1');

      // Pending goes to In Progress and nowhere else.
      expect(find.text('Move to In Progress'), findsOneWidget);
      expect(find.text('Move to Completed'), findsNothing);
      expect(find.text('Move to For Review'), findsNothing);
    });

    testWidgets('a legal move reaches the repository', (tester) async {
      final repository = await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
      ]);

      await moveVia(tester, 'In Progress');

      expect(repository.moves, hasLength(1));
      expect(repository.moves.single.workOrderId, 'w1');
      expect(repository.moves.single.status, WorkOrderStatus.inProgress);
      expect(find.textContaining('moved to In Progress'), findsOneWidget);
    });

    testWidgets('a refusal is shown, and the card does not move', (
      tester,
    ) async {
      // The repository is the authority: it re-reads the stored status in a
      // transaction and can refuse a move the board thought was fine.
      final repository = await pump(
        tester,
        [order(id: 'w1', title: 'Window Gasket')],
        moveResult: const Result.failure(
          ValidationFailure(
            'A work order cannot move from Pending to Completed.',
          ),
        ),
      );

      await moveVia(tester, 'In Progress');

      expect(repository.moves, hasLength(1));
      expect(
        find.text('A work order cannot move from Pending to Completed.'),
        findsOneWidget,
      );
      // The board renders from the stream, which never changed.
      expect(find.text('Window Gasket'), findsOneWidget);
    });

    testWidgets('open work stays on the board however old; finished work '
        'leaves it with the period', (tester) async {
      final longAgo = DateTime.now().toUtc().subtract(const Duration(days: 90));
      await pump(tester, [
        WorkOrder(
          id: 'w-old',
          reportIds: const ['rep-old'],
          title: 'Overdue Gutter Repair',
          description: 'Raised long ago.',
          category: DamageCategory.structural,
          priority: PriorityLevel.high,
          status: WorkOrderStatus.inProgress,
          assignedPersonnelIds: const ['p1'],
          createdBy: 'admin-1',
          createdAt: longAgo,
          updatedAt: longAgo,
        ),
        order(
          id: 'w-done',
          title: 'Finished Long Ago',
          status: WorkOrderStatus.completed,
          completedAt: longAgo,
        ),
      ]);

      expect(find.text('Overdue Gutter Repair'), findsOneWidget);
      expect(find.text('Finished Long Ago'), findsNothing);
    });

    testWidgets('a completed order offers no moves, only Archive', (
      tester,
    ) async {
      await pump(tester, [
        order(
          id: 'w1',
          title: 'Light Fixture',
          status: WorkOrderStatus.completed,
        ),
      ]);

      await openMenu(tester, '#WO-W1');
      expect(find.text('Archive'), findsOneWidget);
      expect(find.textContaining('Move to'), findsNothing);
    });
  });

  group('filters', () {
    // No Apply since 2026-11-26: a filter takes effect as it changes, and
    // the search a moment after typing stops.
    testWidgets('the search applies itself a moment after typing', (
      tester,
    ) async {
      await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
        order(id: 'w2', title: 'HVAC Repair'),
      ]);
      expect(find.text('Apply'), findsNothing);

      await tester.enterText(find.byType(TextField), 'HVAC');
      await tester.pump(const Duration(milliseconds: 100));
      // Not on every keystroke.
      expect(find.text('Window Gasket'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('HVAC Repair'), findsOneWidget);
      expect(find.text('Window Gasket'), findsNothing);
    });

    testWidgets('search matches the location as well as the title', (
      tester,
    ) async {
      await pump(tester, [
        order(id: 'w1', title: 'Window Gasket', facility: 'Main Library'),
        order(id: 'w2', title: 'HVAC Repair'),
      ]);

      await tester.enterText(find.byType(TextField), 'Library');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Window Gasket'), findsOneWidget);
      expect(find.text('HVAC Repair'), findsNothing);
    });

    testWidgets('Enter applies the search at once', (tester) async {
      await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
        order(id: 'w2', title: 'HVAC Repair'),
      ]);

      await tester.enterText(find.byType(TextField), 'HVAC');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Window Gasket'), findsNothing);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('work orders are listed by priority, Critical first, the oldest '
      'first within each (2026-11-26)', (tester) async {
    await pump(tester, [
      order(id: 'w1', title: 'Low job', priority: PriorityLevel.low),
      order(id: 'w2', title: 'Critical job', priority: PriorityLevel.critical),
      order(id: 'w3', title: 'High job', priority: PriorityLevel.high),
    ]);
    // The Kanban column holds all three, in that order.
    double top(String title) => tester.getTopLeft(find.text(title)).dy;
    expect(top('Critical job'), lessThan(top('High job')));
    expect(top('High job'), lessThan(top('Low job')));
  });

  group('view toggle', () {
    testWidgets('switches between the board and the table', (tester) async {
      await pump(tester, [order(id: 'w1', title: 'Window Gasket')]);

      // The board is the default.
      expect(onBoard(find.text('Pending')), findsOneWidget);

      await tester.tap(find.text('Table'));
      await tester.pumpAndSettle();

      // The table carries column headers the board does not.
      expect(find.byType(KanbanBoard), findsNothing);
      expect(find.text('Work order'), findsOneWidget);
      expect(find.text('Assignee'), findsOneWidget);
      // An auto-style id is shortened and prefixed for display.
      expect(find.text('#WO-W1'), findsOneWidget);
    });
  });

  group('stat cards', () {
    testWidgets('count overdue and completed today from the data', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      await pump(tester, [
        order(
          id: 'w1',
          title: 'Late one',
          scheduledFor: now.subtract(const Duration(days: 2)),
        ),
        order(
          id: 'w2',
          title: 'Done today',
          status: WorkOrderStatus.completed,
          completedAt: now,
        ),
        order(id: 'w3', title: 'On track', status: WorkOrderStatus.inProgress),
      ]);

      String valueOf(String label) => tester
          .widget<Text>(
            find.descendant(
              of: find.widgetWithText(KpiTile, label),
              matching: find.byWidgetPredicate(
                (w) => w is Text && RegExp(r'^\d+$').hasMatch(w.data ?? ''),
              ),
            ),
          )
          .data!;
      expect(valueOf('Total orders'), '3');
      expect(valueOf('In progress'), '1');
      expect(valueOf('Overdue'), '1');
      expect(valueOf('Completed today'), '1');
      // The late one says so on its card.
      expect(onBoard(find.text('Overdue')), findsOneWidget);
    });
  });

  // Since 2026-11-15 (§34): the table's rows end in View and one menu with
  // the board's moves and Archive, as the reports table's rows do.
  group('table rows', () {
    Future<void> table(WidgetTester tester) async {
      await tester.tap(find.text('Table'));
      await tester.pumpAndSettle();
    }

    bool enabled(WidgetTester tester, String label) =>
        tester
            .widget<MenuItemButton>(find.widgetWithText(MenuItemButton, label))
            .onPressed !=
        null;

    testWidgets('pending work starts from its row, through the repository', (
      tester,
    ) async {
      final repository = await pump(tester, [
        order(id: 'w1', title: 'Window Gasket'),
      ]);
      await table(tester);

      expect(find.widgetWithText(OutlinedButton, 'View'), findsOneWidget);
      await openMenu(tester, '#WO-W1');
      await tester.tap(find.text('Move to In Progress'));
      await tester.pumpAndSettle();

      expect(repository.moves.single.workOrderId, 'w1');
      expect(repository.moves.single.status, WorkOrderStatus.inProgress);
    });

    testWidgets('work in progress has no move, and says when it can be '
        'archived', (tester) async {
      await pump(tester, [
        order(
          id: 'w1',
          title: 'Window Gasket',
          status: WorkOrderStatus.inProgress,
        ),
      ]);
      await table(tester);
      await openMenu(tester, '#WO-W1');

      expect(find.textContaining('Move to'), findsNothing);
      expect(enabled(tester, 'Archive'), isFalse);
      expect(find.text('Only completed work can be archived.'), findsOneWidget);
    });

    testWidgets('finished work offers Archive; work for review, its report', (
      tester,
    ) async {
      await pump(tester, [
        order(
          id: 'w1',
          title: 'Light Fixture',
          status: WorkOrderStatus.completed,
          completedAt: DateTime.now().toUtc(),
        ),
        order(id: 'w2', title: 'Door Hinge', status: WorkOrderStatus.forReview),
      ]);
      await table(tester);

      await openMenu(tester, '#WO-W1');
      expect(enabled(tester, 'Archive'), isTrue);
      // Its button closes it again.
      await openMenu(tester, '#WO-W1');
      expect(find.text('Archive'), findsNothing);

      await openMenu(tester, '#WO-W2');
      expect(find.text('Review the accomplishment report'), findsOneWidget);
    });
  });
}
