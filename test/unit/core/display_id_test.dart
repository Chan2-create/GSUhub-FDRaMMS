import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/data/data_record.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/utils/display_id.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

/// Record numbers on screen: the reference numbers (2026-12-11), and the
/// shortened ids before them.
void main() {
  tearDown(DisplayId.forgetAll);

  const reportId = 'K3mPq9TzXa81Bc0dEfGh';
  const workOrderId = 'W8nRt2YuLp45Qs9vWxYz';

  test('before a row is read, a generated id shows its first six', () {
    expect(DisplayId.report(reportId), '#DR-K3MPQ9');
    expect(DisplayId.workOrder(workOrderId), '#WO-W8NRT2');
  });

  test('a report read with its number is shown by it everywhere', () {
    DamageReport.fromRecord(
      DataRecord(reportId, {
        'reporterId': 'faculty-1',
        'reporterName': 'Maria Santos',
        'title': 'Flickering lights',
        'description': 'Room 101.',
        'requestorPriority': PriorityLevel.high.id,
        'status': ReportStatus.submitted.id,
        'submittedAt': DateTime.utc(2026, 12, 11),
        'updatedAt': DateTime.utc(2026, 12, 11),
        'refNo': 'DR-2026-0042',
      }),
    );
    expect(DisplayId.report(reportId), '#DR-2026-0042');
  });

  test('so is a work order', () {
    final workOrder = WorkOrder(
      id: workOrderId,
      reportIds: const [reportId],
      title: 'Flickering lights',
      description: 'Room 101.',
      category: DamageCategory.electrical,
      priority: PriorityLevel.high,
      status: WorkOrderStatus.pending,
      createdBy: 'admin-1',
      createdAt: DateTime.utc(2026, 12, 11),
      updatedAt: DateTime.utc(2026, 12, 11),
      refNo: 'WO-2026-0017',
    );
    expect(DisplayId.workOrder(workOrderId), '#WO-2026-0017');
    expect(workOrder.copyWith(title: 'Lights').refNo, 'WO-2026-0017');
  });

  test('a seeded id that reads well is shown as it is', () {
    DisplayId.remember('rep-0001', 'DR-2026-0001');
    expect(DisplayId.report('rep-0001'), '#REP-0001');
  });

  test('a material request is not mistaken for a numbered record', () {
    DisplayId.remember(reportId, 'DR-2026-0042');
    expect(DisplayId.materialRequest(reportId), '#RQ-K3MPQ9');
  });
}
