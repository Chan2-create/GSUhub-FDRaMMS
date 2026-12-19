import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/personnel_availability.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/inventory/presentation/desktop/inventory_desk_parts.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/presentation/task_assignment_screen.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_card.dart';
import 'package:gsuhub/shells/admin/dashboard/status_chip.dart';

import '../support/fake_admin_backend.dart';

/// Task Assignment (Objective 2.B).
void main() {
  DamageReport approved({
    required String id,
    required String title,
    DamageCategory? category = DamageCategory.electrical,
    PriorityLevel? officialPriority = PriorityLevel.high,
    ReportStatus status = ReportStatus.approved,
    String? workOrderId,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: title,
    description: 'Seeded for test.',
    category: category,
    officialPriority: officialPriority,
    facilityName: 'Engineering Building',
    requestorPriority: PriorityLevel.high,
    status: status,
    workOrderId: workOrderId,
    submittedAt: DateTime.utc(2026, 9, 18),
    updatedAt: DateTime.utc(2026, 9, 18),
  );

  final electrician = fakePersonnel(id: 'p1', fullName: 'Marcus Wright');
  final plumber = fakePersonnel(
    id: 'p2',
    fullName: 'Juan Luna',
    specialization: DamageCategory.plumbing,
  );
  final inactive = fakePersonnel(
    id: 'p3',
    fullName: 'Elena Santillan',
    accountStatus: AccountStatus.inactive,
  );

  Future<FakeWorkOrderRepository> pump(
    WidgetTester tester, {
    required List<DamageReport> reports,
    required List<AppUser> personnel,
    Result<String> assignResult = const Result.success('wo-new'),
    String? preselected,
    Size size = const Size(1600, 2000),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final workOrders = FakeWorkOrderRepository(
      const Result.success([]),
      assignResult: assignResult,
    );

    // The queue sends a report not yet reviewed to its page (4.C); the
    // stand-in page says which report it was opened for.
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TaskAssignmentScreen(preselectedReportId: preselected),
          ),
        ),
        GoRoute(
          path: RoutePaths.adminReportDetail,
          builder: (context, state) => Scaffold(
            body: Text('Report page ${state.pathParameters['reportId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      fakeAdminScope(
        reports: Result.success(reports),
        personnel: Result.success(personnel),
        workOrderRepository: workOrders,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return workOrders;
  }

  group('queue', () {
    testWidgets('lists only approved reports with no work order', (
      tester,
    ) async {
      await pump(
        tester,
        reports: [
          approved(id: 'rep-1', title: 'Flickering Lights'),
          approved(
            id: 'rep-2',
            title: 'Still under review',
            status: ReportStatus.underReview,
          ),
          approved(
            id: 'rep-3',
            title: 'Already assigned',
            status: ReportStatus.assigned,
            workOrderId: 'wo-1',
          ),
        ],
        personnel: [electrician],
      );

      expect(find.text('Flickering Lights'), findsOneWidget);
      expect(find.text('Still under review'), findsNothing);
      expect(find.text('Already assigned'), findsNothing);
      expect(find.text('1 waiting · choose one to assign it'), findsOneWidget);
    });

    testWidgets('filters unassigned reports by damage priority', (
      tester,
    ) async {
      await pump(
        tester,
        reports: [
          approved(
            id: 'rep-low',
            title: 'Low priority issue',
            officialPriority: PriorityLevel.low,
          ),
          approved(
            id: 'rep-critical',
            title: 'Critical priority issue',
            officialPriority: PriorityLevel.critical,
          ),
          approved(
            id: 'rep-medium',
            title: 'Medium priority issue',
            officialPriority: PriorityLevel.medium,
          ),
        ],
        personnel: [electrician],
      );

      expect(find.text('Low priority issue'), findsOneWidget);
      expect(find.text('Critical priority issue'), findsOneWidget);
      expect(find.text('Medium priority issue'), findsOneWidget);

      await tester.tap(find.byTooltip('Damage priority'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Critical'));
      await tester.pumpAndSettle();

      expect(find.text('Critical priority issue'), findsOneWidget);
      expect(find.text('Low priority issue'), findsNothing);
      expect(find.text('Medium priority issue'), findsNothing);
      expect(find.text('3 waiting · choose one to assign it'), findsOneWidget);
    });

    // The repository raises no work order without a damage type, which
    // routes the job to a trade, or without a confirmed official priority
    // (§1.5, Objective 4.C). The queue says so up front, and opens the page
    // where both are set, rather than let an administrator pick a
    // technician and then fail.
    testWidgets('sends a report with no damage type to its page', (
      tester,
    ) async {
      await pump(
        tester,
        reports: [
          approved(id: 'rep-1', title: 'Ceiling Stain', category: null),
        ],
        personnel: [electrician],
      );

      // Still listed: an approved report that vanished would be worse.
      expect(find.text('Ceiling Stain'), findsOneWidget);
      expect(find.text('Review type and priority'), findsOneWidget);

      await tester.tap(find.text('Review type and priority'));
      await tester.pumpAndSettle();

      expect(find.text('Report page rep-1'), findsOneWidget);
    });

    testWidgets('sends a report with no official priority to its page', (
      tester,
    ) async {
      await pump(
        tester,
        reports: [
          approved(id: 'rep-2', title: 'Broken Faucet', officialPriority: null),
        ],
        personnel: [electrician],
      );

      expect(find.text('Broken Faucet'), findsOneWidget);
      expect(find.text('Review type and priority'), findsOneWidget);

      await tester.tap(find.text('Review type and priority'));
      await tester.pumpAndSettle();

      expect(find.text('Report page rep-2'), findsOneWidget);
    });
    testWidgets('says why the queue is empty', (tester) async {
      await pump(tester, reports: [], personnel: [electrician]);

      expect(
        find.textContaining('once they have been approved'),
        findsOneWidget,
      );
    });
  });

  group('personnel panel', () {
    testWidgets('shows workload and account status', (tester) async {
      await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [
          fakePersonnel(
            id: 'p1',
            fullName: 'Marcus Wright',
            activeTaskCount: 2,
          ),
          inactive,
        ],
      );

      expect(find.text('Marcus Wright'), findsOneWidget);
      expect(find.text('2 active'), findsOneWidget);
      // Two jobs: busy; the other account is closed.
      expect(find.widgetWithText(ToneChip, 'Busy'), findsOneWidget);
      expect(find.widgetWithText(ToneChip, 'Inactive'), findsOneWidget);
      // The queue and the people, each in the console's card.
      expect(find.byType(DashboardCard), findsNWidgets(2));
    });

    testWidgets('with a report picked, lists its trade only (Table 3.3, '
        '2026-11-26)', (tester) async {
      // Until 2026-11-26 the other trades stayed on screen, lower down;
      // the adviser asked for a lights report to list electricians only,
      // as the report's own page does.
      await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [plumber, electrician],
      );
      expect(find.text('Juan Luna'), findsOneWidget, reason: 'none picked');

      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();

      expect(find.text('Marcus Wright'), findsOneWidget);
      expect(find.text('Juan Luna'), findsNothing);
    });

    testWidgets('stacked on a short window, picking a report brings the '
        'people into view', (tester) async {
      await pump(
        tester,
        size: const Size(1000, 700),
        reports: [
          for (var i = 0; i < 4; i++)
            approved(id: 'rep-$i', title: 'Report $i'),
        ],
        personnel: [electrician],
      );
      final rowAssign = find.widgetWithText(OutlinedButton, 'Assign');
      expect(tester.getRect(find.text('Marcus Wright')).top, greaterThan(700));

      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();

      expect(tester.getRect(rowAssign).bottom, lessThanOrEqualTo(700));
      expect(tester.widget<OutlinedButton>(rowAssign).onPressed, isNotNull);
    });

    testWidgets('cannot assign before a report is chosen', (tester) async {
      await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [electrician],
      );

      // One button per report, Choose, and no Assign at all until a report
      // is chosen (2026-12-16): two kinds of Assign side by side were
      // taken for the same button.
      expect(find.text('Choose'), findsOneWidget);
      expect(find.text('Assign'), findsNothing);

      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      expect(find.text('Choose'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Assign'), findsOneWidget);
    });

    testWidgets('someone on leave can never be assigned (2026-12-16)', (
      tester,
    ) async {
      final repository = await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [
          electrician,
          fakePersonnel(
            id: 'p4',
            fullName: 'Pedro Reyes',
            availability: PersonnelAvailability.onLeave,
          ),
        ],
      );
      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();

      final away = find.ancestor(
        of: find.byTooltip('Pedro Reyes is on leave.'),
        matching: find.byType(InventoryTableRow),
      );
      expect(away, findsOneWidget);
      final button = find.descendant(
        of: away,
        matching: find.widgetWithText(OutlinedButton, 'Assign'),
      );
      expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Assign this report'), findsNothing);
      expect(repository.assignments, isEmpty);
    });

    testWidgets('an inactive account can never be assigned', (tester) async {
      await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [inactive],
      );

      await tester.tap(find.text('Choose').first); // select the report
      await tester.pumpAndSettle();

      final rowAssign = find.widgetWithText(OutlinedButton, 'Assign');
      expect(tester.widget<OutlinedButton>(rowAssign).onPressed, isNull);
    });
  });

  group('assigning', () {
    Future<void> selectAndAssign(WidgetTester tester) async {
      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Assign'));
      await tester.pumpAndSettle();
    }

    testWidgets('confirms the pairing before writing anything', (tester) async {
      final repository = await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [electrician],
      );

      await selectAndAssign(tester);

      expect(find.text('Assign this report'), findsOneWidget);
      expect(find.text('No target completion date'), findsOneWidget);
      // Nothing is written until the dialog is confirmed.
      expect(repository.assignments, isEmpty);
    });

    testWidgets('passes the report and person to the repository', (
      tester,
    ) async {
      final repository = await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [electrician],
      );

      await selectAndAssign(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Assign'));
      await tester.pumpAndSettle();

      expect(repository.assignments, hasLength(1));
      expect(repository.assignments.single.reportId, 'rep-1');
      expect(repository.assignments.single.personnelId, 'p1');
      // The date is optional and was not set.
      expect(repository.assignments.single.scheduledFor, isNull);
      expect(find.textContaining('assigned to Marcus Wright'), findsOneWidget);
    });

    testWidgets('with nobody of the trade, it says so, and to reschedule', (
      tester,
    ) async {
      final repository = await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [plumber],
      );

      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();

      expect(find.textContaining('No Electrician accounts.'), findsOneWidget);
      expect(find.textContaining('reschedule the report'), findsOneWidget);
      expect(repository.assignments, isEmpty);
    });

    testWidgets('surfaces a refusal from the repository', (tester) async {
      // A refusal the screen cannot pre-empt: another administrator
      // assigned this report between the queue loading and the button
      // being pressed. The repository re-reads the report inside its
      // transaction, so it is the one that catches this.
      final repository = await pump(
        tester,
        reports: [approved(id: 'rep-1', title: 'Flickering Lights')],
        personnel: [electrician],
        assignResult: const Result.failure(
          ValidationFailure('This report already has a work order.'),
        ),
      );

      await selectAndAssign(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Assign'));
      await tester.pumpAndSettle();

      expect(repository.assignments, hasLength(1));
      expect(find.textContaining('already has a work order'), findsOneWidget);
    });

    testWidgets('arrives with a report already selected from the table', (
      tester,
    ) async {
      await pump(
        tester,
        reports: [
          approved(id: 'rep-1', title: 'Flickering Lights'),
          approved(id: 'rep-2', title: 'Leaking Pipe'),
        ],
        personnel: [electrician],
        preselected: 'rep-2',
      );

      // Selecting is what enables the personnel row's Assign button.
      final rowAssign = find.widgetWithText(OutlinedButton, 'Assign');
      expect(tester.widget<OutlinedButton>(rowAssign).onPressed, isNotNull);
      expect(find.text('Chosen — now pick a person'), findsOneWidget);
    });
  });
}
