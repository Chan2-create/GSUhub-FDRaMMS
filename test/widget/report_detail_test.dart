import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_work_details.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';

import '../support/fake_requestor_app.dart';

/// The requestor's report detail with its status timeline (Figma
/// `169:1355`, Objective 3.B), inside the real app and router.
void main() {
  const id = 'rep-0042';
  final filed = DateTime.now().subtract(const Duration(days: 3));

  StatusChange change(
    ReportStatus status,
    int hoursAfterFiling, {
    String? note,
    String? personnelName,
    DamageCategory? trade,
  }) => StatusChange(
    id: '${status.name}-$hoursAfterFiling',
    status: status,
    changedAt: filed.add(Duration(hours: hoursAfterFiling)),
    changedBy: 'admin-1',
    note: note,
    personnelName: personnelName,
    personnelSpecialization: trade,
  );

  /// The report at [status], as its history would have brought it there.
  DamageReport report(
    ReportStatus status, {
    DamageCategory? category,
    PriorityLevel? officialPriority,
    String? reviewedBy,
    String? workOrderId,
    String? rejectionReason,
    String? duplicateOf,
  }) => fakeMyReport(
    id,
    status: status,
    title: 'Leaking pipe under sink',
    location: 'Science Building, Laboratory 3',
    submittedAt: filed,
    category: category,
    officialPriority: officialPriority,
    reviewedBy: reviewedBy,
    workOrderId: workOrderId,
    rejectionReason: rejectionReason,
    duplicateOf: duplicateOf,
  );

  Future<RequestorHarness> open(
    WidgetTester tester,
    DamageReport report, {
    List<StatusChange> history = const [],
  }) async {
    final app = RequestorHarness(reports: [report]);
    for (final entry in history) {
      app.reports.record(report.id, entry);
    }
    await app.pump(tester, start: RoutePaths.staffReportDetailFor(report.id));
    return app;
  }

  testWidgets('a new report: its number, Pending, step one, awaiting review', (
    tester,
  ) async {
    await open(
      tester,
      report(ReportStatus.submitted),
      history: [change(ReportStatus.submitted, 0)],
    );

    expect(find.text('Report Details'), findsOneWidget);
    expect(find.text('#REP-0042'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Your Report'), findsOneWidget);
    expect(find.text('Leaking pipe under sink'), findsOneWidget);
    expect(find.text('Science Building'), findsOneWidget);
    expect(find.text('Laboratory 3'), findsOneWidget);
    expect(find.text('AWAITING REVIEW'), findsOneWidget);
    expect(find.text('Report received'), findsOneWidget);
    expect(find.text('Assigned Utility Personnel'), findsNothing);
    expect(find.text('Rate this Service'), findsNothing);
    // What they filed is still there.
    expect(
      find.text('The fan wobbles and sparks at the switch.'),
      findsOneWidget,
    );
    expect(find.text('DAMAGE TYPE YOU SUGGESTED'), findsOneWidget);
  });

  testWidgets(
    'the official priority and type show only once GSU sets them, and the '
    "requestor's suggestion never stands in for them",
    (tester) async {
      // Classified (by the keyword classifier, say) but not yet reviewed.
      final app = await open(
        tester,
        report(ReportStatus.underReview, category: DamageCategory.plumbing),
      );

      expect(find.text('AWAITING REVIEW'), findsOneWidget);
      expect(find.text('Plumbing'), findsNothing);
      // Their own suggestion appears only as theirs.
      expect(find.text('Electrical'), findsOneWidget);
      expect(find.text('DAMAGE TYPE YOU SUGGESTED'), findsOneWidget);
      // And GSU's side says, in words, that nothing is official yet.
      expect(find.text("GSU's review"), findsOneWidget);
      expect(find.text('OFFICIAL DAMAGE TYPE'), findsOneWidget);
      expect(find.text('OFFICIAL PRIORITY'), findsOneWidget);
      expect(find.text('Awaiting GSU review'), findsNWidgets(2));

      app.reports.put(
        report(
          ReportStatus.approved,
          category: DamageCategory.plumbing,
          officialPriority: PriorityLevel.high,
          reviewedBy: 'admin-1',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AWAITING REVIEW'), findsNothing);
      expect(find.text('HIGH PRIORITY'), findsOneWidget);
      // The official type: on the report card, and named in GSU's review.
      expect(find.text('Plumbing'), findsNWidgets(2));
      // The urgency they gave and the official priority, which agree here,
      // each under its own label.
      expect(find.text('High'), findsNWidgets(2));
      expect(find.text('Awaiting GSU review'), findsNothing);
      // What they chose themselves is still there, as theirs.
      expect(find.text('Electrical'), findsOneWidget);
      expect(find.text('URGENCY YOU GAVE'), findsOneWidget);
    },
  );

  testWidgets('once assigned it reads as the work order, naming who', (
    tester,
  ) async {
    await open(
      tester,
      report(
        ReportStatus.assigned,
        workOrderId: 'wo-0007',
        reviewedBy: 'admin-1',
      ),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.underReview, 1),
        change(ReportStatus.approved, 2),
        change(
          ReportStatus.assigned,
          6,
          personnelName: 'Juan Luna',
          trade: DamageCategory.plumbing,
        ),
      ],
    );

    expect(find.text('Work Order Details'), findsOneWidget);
    // Still the report's number (2026-12-19): the faculty app cannot read
    // the work order, so its number was made up.
    expect(find.text('#REP-0042'), findsOneWidget);
    expect(find.textContaining('#WO-'), findsNothing);
    expect(find.text('Linked Report'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Assigned Utility Personnel'), findsOneWidget);
    expect(find.text('Juan Luna'), findsOneWidget);
    expect(find.text('PLUMBING'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^Assigned [A-Z][a-z]{2} \d')),
      findsOne,
    );

    // Newest first.
    final order = [
      'Personnel assigned: Juan Luna',
      'Approved',
      'Under review',
      'Report received',
    ];
    for (var i = 1; i < order.length; i++) {
      expect(
        tester.getTopLeft(find.text(order[i - 1])).dy,
        lessThan(tester.getTopLeft(find.text(order[i])).dy),
        reason: '${order[i - 1]} above ${order[i]}',
      );
    }
  });

  group('every status reads in plain words on the timeline', () {
    for (final status in ReportStatus.values) {
      testWidgets('${status.name}: "${status.timelineLabel}"', (tester) async {
        await open(
          tester,
          report(status),
          history: [
            change(ReportStatus.submitted, 0),
            if (status != ReportStatus.submitted) change(status, 5),
          ],
        );

        expect(find.textContaining(status.timelineLabel), findsWidgets);
        // Never the enum's own name, nor the console's capitals as a step.
        expect(find.text(status.name), findsNothing);
        if (status != ReportStatus.submitted) {
          expect(find.text('Report received'), findsOneWidget);
        }
      });
    }
  });

  testWidgets("an administrator's move reaches the open page by itself", (
    tester,
  ) async {
    final app = await open(
      tester,
      report(ReportStatus.submitted),
      history: [change(ReportStatus.submitted, 0)],
    );
    expect(find.text('Under review'), findsNothing);

    // The report and its history entry, as one transaction lands them.
    app.reports
      ..put(report(ReportStatus.underReview))
      ..record(id, change(ReportStatus.underReview, 1));
    await tester.pumpAndSettle();
    expect(find.text('Under review'), findsOneWidget);

    app.reports
      ..put(
        report(
          ReportStatus.assigned,
          workOrderId: 'wo-0007',
          reviewedBy: 'admin-1',
        ),
      )
      ..record(id, change(ReportStatus.approved, 2))
      ..record(
        id,
        change(ReportStatus.assigned, 3, personnelName: 'Juan Luna'),
      );
    await tester.pumpAndSettle();

    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Juan Luna'), findsOneWidget);
    expect(find.text('#REP-0042'), findsOneWidget);
  });

  testWidgets('a rejected report says so, with the reason', (tester) async {
    await open(
      tester,
      report(
        ReportStatus.rejected,
        reviewedBy: 'admin-1',
        rejectionReason: 'Outside GSU scope.',
      ),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.underReview, 1),
        change(ReportStatus.rejected, 2, note: 'Outside GSU scope.'),
      ],
    );

    // At the top, in place of the steps, with the reason; the timeline
    // has the step, without the reason again (2026-12-16).
    expect(find.text('NOT ACCEPTED'), findsOneWidget);
    expect(find.text('"Outside GSU scope."'), findsOneWidget);
    expect(find.text('Not accepted'), findsOneWidget);
    expect(find.text('Active'), findsNothing);
    expect(find.text('Rate this Service'), findsNothing);
    // GSU has decided; there is no review left to await, and no type of
    // its own to show.
    expect(find.text('AWAITING REVIEW'), findsNothing);
  });

  testWidgets('a merged report says where it is tracked now', (tester) async {
    await open(
      tester,
      report(ReportStatus.merged, duplicateOf: 'rep-0001'),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.merged, 2),
      ],
    );

    expect(find.textContaining('#REP-0001'), findsNWidgets(2));
    expect(find.text('Merged with an existing report (#REP-0001)'), findsOne);
    // Not "filed earlier": GSU may have kept the later one (2026-12-13).
    expect(
      find.text('GSU is tracking this damage under report #REP-0001.'),
      findsOne,
    );
    expect(find.textContaining('earlier'), findsNothing);
  });

  testWidgets('work on hold says why, from the technician', (tester) async {
    await open(
      tester,
      report(ReportStatus.onHold, reviewedBy: 'admin-1', workOrderId: 'wo-1'),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.inProgress, 20),
        change(
          ReportStatus.onHold,
          30,
          note: 'Parts not available: valve on order',
        ),
      ],
    );

    expect(find.text('WORK ON HOLD'), findsOneWidget);
    // The reason once, in the card at the top; the timeline has the step
    // (2026-12-16).
    expect(find.text('"Parts not available: valve on order"'), findsOneWidget);
    expect(find.text('On hold'), findsOneWidget);
    // The pill says it is paused, not in progress.
    expect(find.text('On Hold'), findsOneWidget);
    expect(find.text('In Progress'), findsNothing);
  });

  testWidgets('a completed report asks "Is it fixed?" before rating', (
    tester,
  ) async {
    final app = await open(
      tester,
      report(ReportStatus.completed, reviewedBy: 'admin-1'),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.completed, 40),
      ],
    );

    // GSU's "Conformed by" (2026-12-05): the answer comes first.
    expect(find.text('Is it fixed?'), findsOneWidget);
    expect(find.text('Rate this Service'), findsNothing);

    final yes = find.text("It's fixed");
    await tester.ensureVisible(yes);
    await tester.pumpAndSettle();
    await tester.tap(yes);
    await tester.pumpAndSettle();
    expect(find.text('Confirm it is fixed?'), findsOneWidget);
    await tester.tap(find.text("Yes, it's fixed"));
    await tester.pumpAndSettle();

    expect(app.reports.confirmations.single.fixed, isTrue);
    expect(find.text('Is it fixed?'), findsNothing);
    expect(find.text('YOU CONFIRMED IT IS FIXED'), findsOneWidget);
    expect(find.text('Confirmed by requestor'), findsOneWidget);
    expect(find.text('Rate this Service'), findsOneWidget);
  });

  testWidgets('"Not fixed" takes a reason to GSU, and rating waits', (
    tester,
  ) async {
    final app = await open(
      tester,
      report(ReportStatus.completed, reviewedBy: 'admin-1'),
      history: [change(ReportStatus.completed, 40)],
    );

    final no = find.text('Not fixed');
    await tester.ensureVisible(no);
    await tester.pumpAndSettle();
    await tester.tap(no);
    await tester.pumpAndSettle();

    final send = find.widgetWithText(FilledButton, 'Send to GSU');
    // The reason first.
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(
      find.widgetWithText(TextField, 'What is still wrong'),
      'Still drips after an hour.',
    );
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();

    final answer = app.reports.confirmations.single;
    expect(answer.fixed, isFalse);
    expect(answer.reason, 'Still drips after an hour.');
    expect(find.text('YOU SAID IT IS NOT FIXED'), findsOneWidget);
    expect(find.text('"Still drips after an hour."'), findsWidgets);
    expect(find.text('Rate this Service'), findsNothing);
  });

  testWidgets('a completed report confirmed fixed offers to rate the service', (
    tester,
  ) async {
    await open(
      tester,
      report(ReportStatus.completed, reviewedBy: 'admin-1').copyWith(
        requestorConfirmation: RepairConfirmation.fixed,
        confirmedAt: filed.add(const Duration(hours: 50)),
      ),
      history: [
        change(ReportStatus.submitted, 0),
        change(ReportStatus.completed, 40),
      ],
    );

    expect(find.text('Completed'), findsWidgets);
    final rate = find.text('Rate this Service');
    await tester.ensureVisible(rate);
    await tester.pumpAndSettle();
    await tester.tap(rate);
    await tester.pumpAndSettle();

    // The Ratings screen (3.C), over the report it rates.
    expect(find.text('How would you rate the service?'), findsOneWidget);
    expect(currentPath(tester), RoutePaths.staffRateReportFor(id));
  });

  testWidgets('a report filed before 3.B still shows when it was filed', (
    tester,
  ) async {
    await open(tester, report(ReportStatus.approved, reviewedBy: 'admin-1'));

    expect(find.text('Report received'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
  });

  testWidgets('a failed history read says so and can be retried', (
    tester,
  ) async {
    final app = RequestorHarness(reports: [report(ReportStatus.submitted)]);
    app.reports.historyFailure = const NetworkFailure(
      'Cannot reach the server.',
    );
    await app.pump(tester, start: RoutePaths.staffReportDetailFor(id));

    expect(find.textContaining('Cannot reach the server.'), findsOneWidget);
    // The report itself still shows.
    expect(find.text('#REP-0042'), findsOneWidget);

    app.reports.historyFailure = null;
    // Below the fold on a phone since the text grew (2026-11-25).
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Report received'), findsOneWidget);
  });

  testWidgets('the listeners close when the page is left', (tester) async {
    final app = await open(tester, report(ReportStatus.submitted));
    // The report, its timeline, and what is said of the work (2026-12-22).
    expect(app.reports.openListeners, 3);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Back on My Reports: only its own listener is left.
    expect(currentPath(tester), RoutePaths.staffMyReports);
    expect(app.reports.openListeners, 1);
    expect(find.byType(Scaffold), findsWidgets);
  });

  group('what the page says of the work (2026-12-22)', () {
    StatusChange by(
      ReportStatus status,
      int hoursAfterFiling, {
      required String uid,
      UserRole? role,
      String? name,
      TimelineEvent? event,
      String? note,
      String? personnelName,
    }) => StatusChange(
      id: '${event?.name ?? status.name}-$hoursAfterFiling',
      status: status,
      event: event,
      changedAt: filed.add(Duration(hours: hoursAfterFiling)),
      changedBy: uid,
      changedByRole: role,
      changedByName: name,
      note: note,
      personnelName: personnelName,
    );

    testWidgets('five stages, the one under way said to be; nothing of the '
        'work while GSU is still reviewing', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await open(tester, report(ReportStatus.underReview));
      // Even were the database to answer, the page waits for the work.
      app.reports.putWork(
        id,
        ReportWorkDetails(
          plannedFor: filed.toUtc(),
          workDone: WorkDone(description: 'Early.', submittedAt: filed),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in [
        'Received',
        'Reviewed',
        'Assigned',
        'Being fixed',
        'Done',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(
        find.bySemanticsLabel('Stage 2 of 5: Reviewed, under way'),
        findsOneWidget,
      );
      expect(find.text('Active'), findsNothing);
      expect(find.text('PLANNED WORK DAY'), findsNothing);
      expect(find.text('What was done'), findsNothing);
      semantics.dispose();
    });

    testWidgets('assigned: the planned day, and who made each step: GSU, '
        'never an administrator by name', (tester) async {
      final day = DateTime.now().add(const Duration(days: 5));
      final app = await open(
        tester,
        report(
          ReportStatus.assigned,
          workOrderId: 'wo-0007',
          reviewedBy: 'admin-1',
        ),
        history: [
          by(
            ReportStatus.submitted,
            0,
            uid: fakeRequestor.uid,
            role: UserRole.requestor,
          ),
          by(
            ReportStatus.underReview,
            1,
            uid: 'admin-1',
            role: UserRole.admin,
            name: 'Ramon Dela Cruz',
          ),
          by(ReportStatus.approved, 2, uid: 'admin-1', role: UserRole.admin),
          by(
            ReportStatus.assigned,
            6,
            uid: 'admin-1',
            role: UserRole.admin,
            personnelName: 'Juan Luna',
          ),
        ],
      );
      app.reports.putWork(id, ReportWorkDetails(plannedFor: day.toUtc()));
      await tester.pumpAndSettle();

      final shown = DateFormat(
        day.year == DateTime.now().year ? 'EEE, MMM d' : 'EEE, MMM d, y',
      ).format(day);
      expect(find.text('PLANNED WORK DAY'), findsOneWidget);
      expect(find.text('GSU plans to do the work on $shown.'), findsOneWidget);
      expect(find.text('By you'), findsOneWidget);
      expect(find.text('By GSU'), findsNWidgets(3));
      expect(find.textContaining('Ramon'), findsNothing);
      // Assigned is reached, not under way.
      expect(find.bySemanticsLabel('Stage 3 of 5: Assigned'), findsOneWidget);
    });

    testWidgets('materials: waiting and ready on the timeline, by whoever '
        'did them, and the technician still the one assigned', (tester) async {
      await open(
        tester,
        report(
          ReportStatus.inProgress,
          workOrderId: 'wo-0007',
          reviewedBy: 'admin-1',
        ),
        history: [
          by(
            ReportStatus.assigned,
            6,
            uid: 'admin-1',
            role: UserRole.admin,
            personnelName: 'Juan Luna',
          ),
          by(
            ReportStatus.inProgress,
            20,
            uid: 'tech-1',
            role: UserRole.maintenancePersonnel,
            name: 'Juan Luna',
          ),
          by(
            ReportStatus.inProgress,
            22,
            uid: 'tech-1',
            role: UserRole.maintenancePersonnel,
            name: 'Juan Luna',
            event: TimelineEvent.waitingForMaterials,
            note:
                'Waiting for materials: the technician asked GSU for what '
                'the work needs.',
          ),
          by(
            ReportStatus.inProgress,
            26,
            uid: 'admin-1',
            role: UserRole.admin,
            event: TimelineEvent.materialsReady,
            note:
                'Materials ready: GSU approved the materials, so the work '
                'can go on.',
          ),
        ],
      );

      expect(find.text('Waiting for materials'), findsOneWidget);
      expect(find.text('Materials ready'), findsOneWidget);
      // The note is for older apps; here the label says it.
      expect(find.textContaining('asked GSU for what'), findsNothing);
      expect(find.textContaining('so the work can go on'), findsNothing);
      expect(find.text('By Juan Luna'), findsNWidgets(2));
      expect(find.text('By GSU'), findsNWidgets(2));
      // The assignment card still names who was assigned.
      expect(find.text('Assigned Utility Personnel'), findsOneWidget);
      expect(find.text('Juan Luna'), findsOneWidget);
      // "Work started", not "Resumed": the steps are not moves.
      expect(find.text('Work started'), findsOneWidget);
    });

    testWidgets('the work sent in: what was done, read before "Is it '
        'fixed?", and no planned day any more', (tester) async {
      final app = await open(
        tester,
        report(
          ReportStatus.completed,
          workOrderId: 'wo-0007',
          reviewedBy: 'admin-1',
        ),
        history: [
          by(
            ReportStatus.submitted,
            0,
            uid: fakeRequestor.uid,
            role: UserRole.requestor,
          ),
          by(ReportStatus.completed, 40, uid: 'admin-1', role: UserRole.admin),
        ],
      );
      app.reports.putWork(
        id,
        ReportWorkDetails(
          plannedFor: filed.toUtc(),
          workDone: WorkDone(
            description: 'Replaced the trap and its seal.',
            submittedAt: filed.add(const Duration(hours: 30)).toUtc(),
            technicianName: 'Juan Luna',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('What was done'), findsOneWidget);
      expect(find.text('WORK DESCRIPTION'), findsOneWidget);
      expect(find.text('Replaced the trap and its seal.'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^Juan Luna · ')), findsOneWidget);
      expect(find.text('PLANNED WORK DAY'), findsNothing);
      expect(
        tester.getTopLeft(find.text('What was done')).dy,
        lessThan(tester.getTopLeft(find.text('Is it fixed?')).dy),
      );
    });
  });
}
