import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/mobile_report_overview.dart';
import 'package:gsuhub/features/dashboard/presentation/widgets/status_banner.dart';

import '../../support/fake_requestor_app.dart';

/// The faculty Home's four counts and its banner.
void main() {
  DamageReport report(
    String id,
    ReportStatus status, {
    RepairConfirmation? answer,
    bool archived = false,
  }) => fakeMyReport(id, status: status).copyWith(
    requestorConfirmation: answer,
    confirmedAt: answer == null ? null : DateTime.utc(2026, 12, 16),
    archivedAt: archived ? DateTime.utc(2026, 12, 16) : null,
  );

  test('each report is counted once, under the stage the faculty is at', () {
    MobileReportGroup? of(ReportStatus status, {RepairConfirmation? answer}) =>
        MobileReportGroup.of(report('r', status, answer: answer));

    for (final status in [ReportStatus.submitted, ReportStatus.underReview]) {
      expect(of(status), MobileReportGroup.pending, reason: status.name);
    }
    for (final status in [
      ReportStatus.approved,
      ReportStatus.assigned,
      ReportStatus.inProgress,
      ReportStatus.onHold,
      // GSU is still checking the work: nothing for the faculty to confirm
      // yet (2026-12-16), and its own chip says In Progress.
      ReportStatus.forReview,
    ]) {
      expect(of(status), MobileReportGroup.inProgress, reason: status.name);
    }
    expect(of(ReportStatus.completed), MobileReportGroup.forConfirmation);
    expect(
      of(ReportStatus.completed, answer: RepairConfirmation.fixed),
      MobileReportGroup.completed,
    );
    expect(of(ReportStatus.closed), MobileReportGroup.completed);
    for (final status in [
      ReportStatus.rejected,
      ReportStatus.merged,
      ReportStatus.archived,
    ]) {
      expect(of(status), isNull, reason: status.name);
    }
  });

  test('the counts leave out what ended without a repair', () {
    final overview = MobileReportOverview.of([
      report('a', ReportStatus.submitted),
      report('b', ReportStatus.forReview),
      report('c', ReportStatus.completed),
      report('d', ReportStatus.completed, answer: RepairConfirmation.fixed),
      report('e', ReportStatus.closed),
      report('f', ReportStatus.rejected),
      report('g', ReportStatus.merged),
      report('h', ReportStatus.closed, archived: true),
    ]);
    expect(overview.groups, [
      (MobileReportGroup.pending, 1),
      (MobileReportGroup.inProgress, 1),
      (MobileReportGroup.forConfirmation, 1),
      (MobileReportGroup.completed, 2),
    ]);
    expect(overview.total, 5);
  });

  group('the banner', () {
    test('asks "Is it fixed?" only about a repair waiting for the answer', () {
      // Until 2026-12-16 it asked while GSU was still checking the work,
      // and said nothing once the question was really open.
      expect(findUrgentAction([report('a', ReportStatus.forReview)]), isNull);
      expect(
        findUrgentAction([
          report('a', ReportStatus.completed, answer: RepairConfirmation.fixed),
        ]),
        isNull,
      );

      final urgent = findUrgentAction([
        report('checking', ReportStatus.forReview),
        report('held', ReportStatus.onHold),
        report('done', ReportStatus.completed),
      ]);
      expect(urgent?.action, UrgentAction.confirmFixed);
      expect(urgent?.report.id, 'done');
    });

    test('else points at work on hold', () {
      final urgent = findUrgentAction([
        report('checking', ReportStatus.forReview),
        report('held', ReportStatus.onHold),
      ]);
      expect(urgent?.action, UrgentAction.viewOnHold);
      expect(urgent?.report.id, 'held');
    });
  });
}
