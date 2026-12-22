import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';
import 'package:gsuhub/features/damage_reports/presentation/my_reports/report_timeline.dart';

import '../../support/fake_requestor_app.dart';

/// The requestor's progress timeline (Objective 3.B), built from a report
/// and its status history.
void main() {
  final filed = DateTime.utc(2026, 9, 20, 8);

  StatusChange change(
    ReportStatus status,
    int hoursAfterFiling, {
    String? note,
    String? personnelName,
  }) => StatusChange(
    id: '${status.name}-$hoursAfterFiling',
    status: status,
    changedAt: filed.add(Duration(hours: hoursAfterFiling)),
    changedBy: 'admin-1',
    note: note,
    personnelName: personnelName,
    personnelSpecialization: personnelName == null
        ? null
        : DamageCategory.plumbing,
  );

  List<ReportStatus> statusesOf(ReportTimeline timeline) => [
    for (final entry in timeline.entries) entry.status,
  ];

  test('lists every recorded step, newest first', () {
    final report = fakeMyReport(
      'r1',
      status: ReportStatus.inProgress,
      submittedAt: filed,
    );

    final timeline = ReportTimeline.of(report, [
      change(ReportStatus.approved, 2),
      change(ReportStatus.submitted, 0),
      change(ReportStatus.inProgress, 30),
      change(ReportStatus.underReview, 1),
      change(ReportStatus.assigned, 6, personnelName: 'Juan Luna'),
    ]);

    expect(statusesOf(timeline), [
      ReportStatus.inProgress,
      ReportStatus.assigned,
      ReportStatus.approved,
      ReportStatus.underReview,
      ReportStatus.submitted,
    ]);
    expect(timeline.entries.first.at, filed.add(const Duration(hours: 30)));
  });

  test('names who the report was last assigned to', () {
    final report = fakeMyReport('r1', status: ReportStatus.assigned);

    final timeline = ReportTimeline.of(report, [
      change(ReportStatus.submitted, 0),
      change(ReportStatus.assigned, 6, personnelName: 'Juan Luna'),
    ]);

    expect(timeline.assignment?.personnelName, 'Juan Luna');
    expect(
      timeline.assignment?.personnelSpecialization,
      DamageCategory.plumbing,
    );
  });

  test('a repair GSUhub confirmed itself does not say the requestor did '
      '(2026-12-16)', () {
    StatusChange confirmed(String by) => StatusChange(
      id: 'confirmed-$by',
      status: ReportStatus.completed,
      event: TimelineEvent.confirmed,
      changedAt: filed.add(const Duration(hours: 90)),
      changedBy: by,
    );
    final report = fakeMyReport('r1', status: ReportStatus.completed);
    String labelBy(String by) => ReportTimeline.of(report, [
      change(ReportStatus.submitted, 0),
      change(ReportStatus.completed, 40),
      confirmed(by),
    ]).entries.first.label;

    expect(labelBy('system'), 'Confirmed automatically');
    expect(labelBy('faculty-1'), 'Confirmed by requestor');
  });

  test('has no assignment before the report is assigned', () {
    final report = fakeMyReport('r1', status: ReportStatus.approved);

    final timeline = ReportTimeline.of(report, [
      change(ReportStatus.submitted, 0),
      change(ReportStatus.approved, 2),
    ]);

    expect(timeline.assignment, isNull);
  });

  test('a report with no history still shows when it was filed', () {
    // Filed before 3.B, and never moved since.
    final report = fakeMyReport('r1', submittedAt: filed);

    final timeline = ReportTimeline.of(report, const []);

    expect(statusesOf(timeline), [ReportStatus.submitted]);
    expect(timeline.entries.single.at, filed);
  });

  test('a current status the history has not reached is still shown', () {
    // Moved to rejected before 3.B wrote any history.
    final report = fakeMyReport(
      'r1',
      status: ReportStatus.rejected,
      submittedAt: filed,
      rejectionReason: 'Outside GSU scope.',
    );

    final timeline = ReportTimeline.of(report, const []);

    expect(statusesOf(timeline), [
      ReportStatus.rejected,
      ReportStatus.submitted,
    ]);
    expect(timeline.entries.first.at, report.updatedAt);
    expect(timeline.entries.first.note, 'Outside GSU scope.');
  });

  test('a history begun after filing gains the filing', () {
    final report = fakeMyReport(
      'r1',
      status: ReportStatus.approved,
      submittedAt: filed,
    );

    final timeline = ReportTimeline.of(report, [
      change(ReportStatus.approved, 2),
    ]);

    expect(statusesOf(timeline), [
      ReportStatus.approved,
      ReportStatus.submitted,
    ]);
  });

  test('every status has its own plain timeline wording', () {
    final labels = {
      for (final status in ReportStatus.values) status.timelineLabel,
    };
    expect(labels, hasLength(ReportStatus.values.length));
    for (final status in ReportStatus.values) {
      expect(status.timelineLabel, isNot(status.name), reason: '$status');
      expect(status.timelineLabel, isNot(status.label), reason: '$status');
    }
  });

  group('who made each step (2026-12-22)', () {
    final report = fakeMyReport(
      'r1',
      status: ReportStatus.inProgress,
      submittedAt: filed,
    );

    TimelineEntry by(String uid, {UserRole? role, String? name}) =>
        TimelineEntry.of(
          StatusChange(
            id: 'h-$uid',
            status: ReportStatus.inProgress,
            changedAt: filed,
            changedBy: uid,
            changedByRole: role,
            changedByName: name,
          ),
        );

    test('the requestor is "You"', () {
      expect(
        by(
          report.reporterId,
          role: UserRole.requestor,
        ).actorFor(report.reporterId),
        'You',
      );
    });

    test('an administrator is GSU, never by name', () {
      expect(
        by(
          'admin-1',
          role: UserRole.admin,
          name: 'Ramon Dela Cruz',
        ).actorFor(report.reporterId),
        'GSU',
      );
    });

    test('a technician by name', () {
      expect(
        by(
          'tech-1',
          role: UserRole.maintenancePersonnel,
          name: 'Juan Luna',
        ).actorFor(report.reporterId),
        'Juan Luna',
      );
      expect(
        by(
          'tech-1',
          role: UserRole.maintenancePersonnel,
        ).actorFor(report.reporterId),
        'Utility personnel',
      );
    });

    test('GSUhub for what it did itself; nobody when nothing is known', () {
      expect(
        by(StatusChange.systemActor).actorFor(report.reporterId),
        'GSUhub',
      );
      // Written before the database kept who: no line rather than a guess.
      expect(by('admin-1').actorFor(report.reporterId), isNull);
      // A step the page fills in itself.
      expect(
        TimelineEntry(
          status: ReportStatus.submitted,
          at: filed,
        ).actorFor(report.reporterId),
        isNull,
      );
    });
  });

  test('a material step is a step: never the assignment, never what a move '
      'moved from (2026-12-22)', () {
    final report = fakeMyReport(
      'r1',
      status: ReportStatus.inProgress,
      submittedAt: filed,
    );
    final timeline = ReportTimeline.of(report, [
      change(ReportStatus.submitted, 0),
      change(ReportStatus.assigned, 6, personnelName: 'Juan Luna'),
      StatusChange(
        id: 'wait',
        status: ReportStatus.assigned,
        event: TimelineEvent.waitingForMaterials,
        changedAt: filed.add(const Duration(hours: 8)),
        changedBy: 'tech-1',
        note:
            'Waiting for materials: the technician asked GSU for what the '
            'work needs.',
      ),
      change(ReportStatus.inProgress, 30),
    ]);

    final waiting = timeline.entries[1];
    expect(waiting.label, 'Waiting for materials');
    expect(waiting.isMaterialStep, isTrue);
    expect(waiting.status, ReportStatus.assigned);
    expect(timeline.assignment?.personnelName, 'Juan Luna');
    // The work starting moved from Assigned, the step aside.
    expect(timeline.entries.first.after, ReportStatus.assigned);
    expect(timeline.entries.first.label, 'Work started');
  });

  group('the five stages (2026-12-22)', () {
    test('every status that goes on to the work has its stage', () {
      const expected = {
        ReportStatus.submitted: StageProgress(ReportStage.received),
        ReportStatus.underReview: StageProgress(
          ReportStage.reviewed,
          underway: true,
        ),
        ReportStatus.approved: StageProgress(
          ReportStage.assigned,
          underway: true,
        ),
        ReportStatus.assigned: StageProgress(ReportStage.assigned),
        ReportStatus.inProgress: StageProgress(
          ReportStage.beingFixed,
          underway: true,
        ),
        ReportStatus.onHold: StageProgress(
          ReportStage.beingFixed,
          underway: true,
        ),
        ReportStatus.forReview: StageProgress(
          ReportStage.beingFixed,
          underway: true,
        ),
        ReportStatus.completed: StageProgress(ReportStage.done),
        ReportStatus.closed: StageProgress(ReportStage.done),
      };
      for (final MapEntry(key: status, value: stage) in expected.entries) {
        expect(StageProgress.of(status), stage, reason: status.name);
      }
    });

    test('a report that ended without the work has none', () {
      for (final status in [
        ReportStatus.merged,
        ReportStatus.rejected,
        ReportStatus.archived,
      ]) {
        expect(StageProgress.of(status), isNull, reason: status.name);
      }
    });

    test('they read as the requestor would say them', () {
      expect(
        [for (final stage in ReportStage.values) stage.label],
        ['Received', 'Reviewed', 'Assigned', 'Being fixed', 'Done'],
      );
    });
  });
}
