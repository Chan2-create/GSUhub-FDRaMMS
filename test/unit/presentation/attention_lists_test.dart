import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/shells/admin/dashboard/attention_queue.dart';

/// Every Needs attention row starts its second line with the record's
/// number (2026-12-09): two reports titled "Test only" in the same
/// building looked like one report listed twice.
void main() {
  final now = DateTime(2026, 12, 9, 10);

  DamageReport report(String id, ReportStatus status) => DamageReport(
    id: id,
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Test only',
    description: 'Seeded for test.',
    category: DamageCategory.electrical,
    facilityId: 'it',
    facilityName: 'IT Building',
    requestorPriority: PriorityLevel.medium,
    status: status,
    submittedAt: now.subtract(const Duration(hours: 2)),
    updatedAt: now.subtract(const Duration(hours: 2)),
  );

  WorkOrder workOrder(String id, List<String> reportIds) => WorkOrder(
    id: id,
    reportIds: reportIds,
    title: 'Test only',
    description: 'Seeded.',
    category: DamageCategory.electrical,
    priority: PriorityLevel.medium,
    status: WorkOrderStatus.inProgress,
    assignedPersonnelIds: const ['p-1'],
    facilityName: 'IT Building',
    scheduledFor: DateTime(2026, 11, 28),
    createdBy: 'admin-1',
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
  );

  test('overdue and review rows lead with the report number', () {
    final pending = report('jl7kcukeXYaPavUxmzGp', ReportStatus.submitted);
    final lists = AttentionLists.from(
      overdue: [
        workOrder('a0ICYmJ4oeZxiRXOtQlI', ['f1qkCFkmaK3UHsdfVIfQ']),
        workOrder('zU4Np9Cs8fKG5eks2bo8', ['I8NPcyt6YwGnrEt96H6L']),
      ],
      stuck: const {},
      allReports: [pending],
      counted: [pending],
      now: now,
    );

    final details = [for (final item in lists.all) item.detail];
    expect(details[0], startsWith('#DR-F1QKCF · IT Building · due '));
    expect(details[1], startsWith('#DR-I8NPCY · IT Building · due '));
    expect(details[2], '#DR-JL7KCU · IT Building · filed today');
  });
}
