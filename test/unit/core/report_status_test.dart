import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/report_status.dart';

void main() {
  group('ReportStatus transitions', () {
    test('forward happy path is allowed step by step', () {
      const path = [
        ReportStatus.submitted,
        ReportStatus.underReview,
        ReportStatus.approved,
        ReportStatus.assigned,
        ReportStatus.inProgress,
        ReportStatus.forReview,
        ReportStatus.completed,
        ReportStatus.closed,
      ];
      for (var i = 0; i < path.length - 1; i++) {
        expect(
          path[i].canTransitionTo(path[i + 1]),
          isTrue,
          reason: '${path[i]} -> ${path[i + 1]} should be allowed',
        );
      }
    });

    test('underReview may branch to merged, rejected, or archived', () {
      expect(
        ReportStatus.underReview.canTransitionTo(ReportStatus.merged),
        isTrue,
      );
      expect(
        ReportStatus.underReview.canTransitionTo(ReportStatus.rejected),
        isTrue,
      );
      expect(
        ReportStatus.underReview.canTransitionTo(ReportStatus.archived),
        isTrue,
      );
    });

    test('a submitted report may be merged as a duplicate straight away', () {
      // Objective 4.C: a duplicate is usually flagged before anyone has
      // started reviewing it.
      expect(
        ReportStatus.submitted.canTransitionTo(ReportStatus.merged),
        isTrue,
      );
      // ...but not turned down or archived without a review.
      expect(
        ReportStatus.submitted.canTransitionTo(ReportStatus.rejected),
        isFalse,
      );
      expect(
        ReportStatus.approved.canTransitionTo(ReportStatus.merged),
        isFalse,
      );
    });

    test('the review steps back one at a time, and not once assigned', () {
      // 2026-12-10: an approval undone, a review started by mistake.
      expect(
        ReportStatus.approved.canTransitionTo(ReportStatus.underReview),
        isTrue,
      );
      expect(
        ReportStatus.underReview.canTransitionTo(ReportStatus.submitted),
        isTrue,
      );
      expect(
        ReportStatus.approved.canTransitionTo(ReportStatus.submitted),
        isFalse,
      );
      expect(
        ReportStatus.assigned.canTransitionTo(ReportStatus.approved),
        isFalse,
      );
      expect(
        ReportStatus.assigned.canTransitionTo(ReportStatus.underReview),
        isFalse,
      );
    });

    test('cannot skip stages', () {
      expect(
        ReportStatus.submitted.canTransitionTo(ReportStatus.assigned),
        isFalse,
      );
    });

    test('terminal statuses accept no further transitions', () {
      for (final status in [
        ReportStatus.closed,
        ReportStatus.merged,
        ReportStatus.rejected,
        ReportStatus.archived,
      ]) {
        expect(status.isTerminal, isTrue);
        for (final other in ReportStatus.values) {
          expect(status.canTransitionTo(other), isFalse);
        }
      }
    });

    test('id round-trips through fromId', () {
      for (final status in ReportStatus.values) {
        expect(ReportStatus.fromId(status.id), status);
      }
    });

    test('fromId throws on unknown value', () {
      expect(() => ReportStatus.fromId('not_a_status'), throwsArgumentError);
    });
  });
}
