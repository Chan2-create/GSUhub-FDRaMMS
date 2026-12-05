import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';

void main() {
  group('WorkOrderStatus transitions', () {
    test('follows the Kanban column order', () {
      expect(
        WorkOrderStatus.pending.canTransitionTo(WorkOrderStatus.inProgress),
        isTrue,
      );
      expect(
        WorkOrderStatus.inProgress.canTransitionTo(WorkOrderStatus.forReview),
        isTrue,
      );
      expect(
        WorkOrderStatus.forReview.canTransitionTo(WorkOrderStatus.completed),
        isTrue,
      );
    });

    test('forReview allows a rework loop back to inProgress', () {
      expect(
        WorkOrderStatus.forReview.canTransitionTo(WorkOrderStatus.inProgress),
        isTrue,
      );
    });

    test('cannot jump straight from pending to completed', () {
      expect(
        WorkOrderStatus.pending.canTransitionTo(WorkOrderStatus.completed),
        isFalse,
      );
    });

    test('completed is terminal, but for rework', () {
      expect(WorkOrderStatus.completed.isTerminal, isTrue);
      // 2026-12-05: GSU reopens it when the requestor says it is not
      // fixed, back to In Progress and nowhere else.
      for (final other in WorkOrderStatus.values) {
        expect(
          WorkOrderStatus.completed.canTransitionTo(other),
          other == WorkOrderStatus.inProgress,
          reason: '$other',
        );
      }
    });

    test('on hold comes from in progress and goes back to it', () {
      for (final from in WorkOrderStatus.values) {
        expect(
          from.canTransitionTo(WorkOrderStatus.onHold),
          from == WorkOrderStatus.inProgress,
          reason: '$from',
        );
      }
      for (final to in WorkOrderStatus.values) {
        expect(
          WorkOrderStatus.onHold.canTransitionTo(to),
          to == WorkOrderStatus.inProgress,
          reason: '$to',
        );
      }
    });

    test('id round-trips through fromId', () {
      for (final status in WorkOrderStatus.values) {
        expect(WorkOrderStatus.fromId(status.id), status);
      }
    });
  });
}
