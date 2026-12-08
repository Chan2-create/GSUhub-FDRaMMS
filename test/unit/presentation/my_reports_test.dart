import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/presentation/my_reports/my_reports_providers.dart';

/// The faculty and staff app's view of its own reports (Objective 3.A):
/// the three stages, the home screen's counts, and My Reports' filter and
/// search.
void main() {
  DamageReport report(
    String id,
    ReportStatus status, {
    String title = 'Broken fan',
    String location = 'Science Building, Laboratory 1',
    DamageCategory? requestorCategory,
  }) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: title,
    description: 'The ceiling fan wobbles.',
    requestorPriority: PriorityLevel.medium,
    requestorCategory: requestorCategory,
    status: status,
    locationDescription: location,
    submittedAt: DateTime.utc(2026, 9),
    updatedAt: DateTime.utc(2026, 9),
  );

  group('ReportStatus.progress', () {
    test('collapses the twelve statuses into the stages a requestor sees', () {
      expect(
        {for (final status in ReportStatus.values) status: status.progress},
        {
          ReportStatus.submitted: ReportProgress.pending,
          ReportStatus.underReview: ReportProgress.pending,
          ReportStatus.approved: ReportProgress.inProgress,
          ReportStatus.assigned: ReportProgress.inProgress,
          ReportStatus.inProgress: ReportProgress.inProgress,
          ReportStatus.onHold: ReportProgress.inProgress,
          ReportStatus.forReview: ReportProgress.inProgress,
          ReportStatus.completed: ReportProgress.completed,
          ReportStatus.closed: ReportProgress.completed,
          ReportStatus.merged: ReportProgress.closedOut,
          ReportStatus.rejected: ReportProgress.closedOut,
          ReportStatus.archived: ReportProgress.closedOut,
        },
      );
    });
  });

  group('ReportOverview', () {
    test('counts each stage, leaving out reports that ended unworked', () {
      final overview = ReportOverview.of([
        report('a', ReportStatus.submitted),
        report('b', ReportStatus.underReview),
        report('c', ReportStatus.assigned),
        report('d', ReportStatus.completed),
        report('e', ReportStatus.closed),
        report('f', ReportStatus.rejected),
      ]);

      expect(overview.active, 2);
      expect(overview.inProgress, 1);
      expect(overview.completed, 2);
      expect(overview.summary, '2 Active • 1 In-Progress • 2 Completed');
    });

    test('an empty history is all zeroes', () {
      expect(
        ReportOverview.of(const []).summary,
        '0 Active • 0 In-Progress • 0 Completed',
      );
    });
  });

  group('MyReportsView', () {
    final reports = [
      report('a', ReportStatus.submitted, location: 'Main Library, Level 2'),
      report(
        'b',
        ReportStatus.inProgress,
        title: 'Leaking pipe',
        requestorCategory: DamageCategory.plumbing,
      ),
      report('c', ReportStatus.completed),
      report('d', ReportStatus.merged),
    ];

    List<String> shown(MyReportsView view) => [
      for (final report in reports.where(view.matches)) report.id,
    ];

    // The Feed (2026-12-08): a finished report is on History instead.
    test('All shows every report still under way, not the finished ones', () {
      expect(shown(const MyReportsView()), ['a', 'b', 'c']);
    });

    test('a report is finished once closed, merged, rejected or archived', () {
      for (final status in ReportStatus.values) {
        expect(
          isFinishedReport(report('x', status)),
          finishedReportStatuses.contains(status),
        );
      }
      expect(finishedReportStatuses, {
        ReportStatus.closed,
        ReportStatus.merged,
        ReportStatus.rejected,
        ReportStatus.archived,
      });
      // Completed waits for the requestor's rating, so it stays on the Feed.
      expect(isFinishedReport(report('y', ReportStatus.completed)), isFalse);
    });

    test('a stage filter shows that stage only', () {
      expect(shown(const MyReportsView(progress: ReportProgress.pending)), [
        'a',
      ]);
      expect(shown(const MyReportsView(progress: ReportProgress.completed)), [
        'c',
      ]);
    });

    test('a damage type filter shows that type only, as the card shows it', () {
      expect(shown(const MyReportsView(category: DamageCategory.plumbing)), [
        'b',
      ]);
      expect(
        shown(const MyReportsView(category: DamageCategory.structural)),
        isEmpty,
      );
    });

    test('isNarrowed: a filter or a search, not spaces', () {
      expect(const MyReportsView().isNarrowed, isFalse);
      expect(const MyReportsView(search: '  ').isNarrowed, isFalse);
      expect(
        const MyReportsView(category: DamageCategory.plumbing).isNarrowed,
        isTrue,
      );
      expect(
        const MyReportsView(progress: ReportProgress.pending).isNarrowed,
        isTrue,
      );
    });

    test('the search matches location, title and damage type', () {
      expect(shown(const MyReportsView(search: 'library')), ['a']);
      expect(shown(const MyReportsView(search: 'LEAK')), ['b']);
      expect(shown(const MyReportsView(search: 'plumbing')), ['b']);
      expect(shown(const MyReportsView(search: 'nothing like it')), isEmpty);
    });

    test('search and filter apply together', () {
      expect(
        shown(
          const MyReportsView(progress: ReportProgress.pending, search: 'leak'),
        ),
        isEmpty,
      );
    });
  });
}
