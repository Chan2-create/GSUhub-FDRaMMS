import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/enums/priority_level.dart';
import 'package:gsuhub/core/enums/repair_confirmation.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/features/accomplishment/data/models/accomplishment_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/feedback/data/models/service_feedback.dart';
import 'package:gsuhub/features/inventory/data/models/material_balance.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';
import 'package:gsuhub/features/work_orders/presentation/work_order_form/work_order_form_data.dart';
import 'package:gsuhub/features/work_orders/presentation/work_order_form/work_order_form_pdf.dart';

/// GSU's Work Order Form, FM-DOrSU-GENSRVC-04 (2026-12-09): what GSUhub
/// writes in each box, and that a box stays blank until its step is done.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DamageReport report({
    ReportStatus status = ReportStatus.submitted,
    String? workOrderId,
    DateTime? dateNeeded,
    RepairConfirmation? confirmation,
    bool confirmedAutomatically = false,
  }) => DamageReport(
    id: 'rep-1',
    reporterId: 'faculty-1',
    reporterName: 'Maria Santos',
    title: 'Broken ceiling fan',
    description: 'It wobbles and grinds.',
    requestorPriority: PriorityLevel.high,
    status: status,
    facilityId: 'fac-eng-203',
    facilityName: 'Engineering Building',
    locationDescription: 'Engineering Building, Room 203',
    workOrderId: workOrderId,
    dateNeeded: dateNeeded,
    requestorConfirmation: confirmation,
    confirmedAutomatically: confirmedAutomatically,
    confirmedAt: confirmation == null ? null : DateTime.utc(2026, 12, 10),
    submittedAt: DateTime(2026, 12, 8, 9, 30),
    updatedAt: DateTime(2026, 12, 8, 9, 30),
  );

  WorkOrder workOrder(WorkOrderStatus status) => WorkOrder(
    id: 'wo-1',
    reportIds: const ['rep-1'],
    title: 'Broken ceiling fan',
    description: 'It wobbles and grinds.',
    category: DamageCategory.electrical,
    priority: PriorityLevel.high,
    status: status,
    assignedPersonnelIds: const ['tech-1', 'tech-2'],
    diagnosis: 'Worn bearing.',
    startedAt: DateTime(2026, 12, 9, 8, 30),
    completedAt: status == WorkOrderStatus.completed
        ? DateTime(2026, 12, 9, 15)
        : null,
    createdBy: 'admin-1',
    createdAt: DateTime(2026, 12, 8, 10),
    updatedAt: DateTime(2026, 12, 9, 15),
  );

  final accomplishment = AccomplishmentReport(
    id: 'acc-1',
    workOrderId: 'wo-1',
    submittedBy: 'tech-1',
    completionNotes: 'Replaced the bearing.',
    submittedAt: DateTime(2026, 12, 9, 11, 15),
    reviewedBy: 'admin-1',
    reviewedAt: DateTime(2026, 12, 9, 15),
  );

  const names = {
    'tech-1': 'Juan Dela Cruz',
    'tech-2': 'Pedro Penduko',
    'admin-1': 'Ana Reyes',
  };

  test('a report just filed fills only what the requester gave', () {
    final form = WorkOrderFormData.of(
      report: report(dateNeeded: DateTime.utc(2026, 12, 14)),
      department: 'FCET',
    );

    expect(form.department, 'FCET');
    expect(form.dateRequested, 'December 8, 2026');
    expect(form.classroomOffice, 'Engineering Building, Room 203');
    expect(form.problem, 'Broken ceiling fan\nIt wobbles and grinds.');
    expect(form.requestedBy, 'Maria Santos');
    // A calendar day: not moved by the time zone.
    expect(form.dateNeeded, 'December 14, 2026');
    for (final blank in [
      form.dateStarted,
      form.timeStarted,
      form.timeFinished,
      form.dateCompleted,
      form.workDescription,
      form.workDetails,
      form.generalRemarks,
      form.assignedTo,
      form.inspectedBy,
      form.conformedBy,
    ]) {
      expect(blank, isNull);
    }
    expect(form.materials, isEmpty);
    expect(form.rating, isNull);
  });

  test('work under way: started, assigned and described, not finished', () {
    final form = WorkOrderFormData.of(
      report: report(status: ReportStatus.inProgress, workOrderId: 'wo-1'),
      workOrder: workOrder(WorkOrderStatus.inProgress),
      accomplishments: [accomplishment],
      names: names,
      approvalNote: 'Good work.',
    );

    expect(form.dateStarted, 'December 9, 2026');
    expect(form.timeStarted, '8:30 AM');
    expect(form.assignedTo, 'Juan Dela Cruz, Pedro Penduko');
    expect(form.workDescription, 'Worn bearing.');
    // Not filed for sign-off, so not reported as done.
    expect(form.workDetails, isNull);
    expect(form.timeFinished, isNull);
    expect(form.dateCompleted, isNull);
    expect(form.inspectedBy, isNull);
    expect(form.generalRemarks, isNull);
  });

  test('signed off, confirmed and rated: the whole form', () {
    final form = WorkOrderFormData.of(
      report: report(
        status: ReportStatus.closed,
        workOrderId: 'wo-1',
        confirmation: RepairConfirmation.fixed,
      ),
      workOrder: workOrder(WorkOrderStatus.completed),
      accomplishments: [accomplishment],
      materials: const [
        MaterialBalance(
          inventoryItemId: 'inv-1',
          itemName: 'Fan bearing',
          unitOfMeasurement: 'pcs',
          allocated: 2,
          issued: 2,
          used: 1,
          returned: 1,
        ),
        MaterialBalance(
          inventoryItemId: 'inv-2',
          itemName: 'Coolant',
          unitOfMeasurement: 'L',
          issued: 1.5,
          used: 1.25,
        ),
        // Pre-assigned and never handed over: not on the form.
        MaterialBalance(
          inventoryItemId: 'inv-3',
          itemName: 'Wire',
          unitOfMeasurement: 'm',
          allocated: 5,
        ),
      ],
      feedback: ServiceFeedback(
        id: 'fb-1',
        workOrderId: 'wo-1',
        reportId: 'rep-1',
        submittedBy: 'faculty-1',
        responseTimeRating: 2,
        serviceQualityRating: 4,
        overallSatisfactionRating: 3,
        submittedAt: DateTime(2026, 12, 10),
      ),
      names: names,
      approvalNote: 'Good work.',
    );

    expect(form.workDetails, 'Replaced the bearing.');
    expect(form.timeFinished, '11:15 AM');
    expect(form.dateCompleted, 'December 9, 2026');
    expect(form.generalRemarks, 'Good work.');
    expect(form.inspectedBy, 'Ana Reyes');
    expect(form.conformedBy, 'Maria Santos');
    expect(form.materials.map((line) => line.item), [
      'Fan bearing (pcs)',
      'Coolant (L)',
    ]);
    final coolant = form.materials.last;
    expect(
      [coolant.quantityIn, coolant.quantityUsed, coolant.quantityOut],
      ['1.5', '1.25', ''],
    );
    // Workmanship is the quality of the repair: four stars.
    expect(form.rating, WorkmanshipRating.verySatisfactory);
  });

  test('confirmed only by the timer is not "Conformed by"', () {
    final form = WorkOrderFormData.of(
      report: report(
        status: ReportStatus.completed,
        confirmation: RepairConfirmation.fixed,
        confirmedAutomatically: true,
      ),
    );
    expect(form.conformedBy, isNull);
  });

  test('the stars map to the form five boxes', () {
    expect(WorkmanshipRating.ofStars(5), WorkmanshipRating.outstanding);
    expect(WorkmanshipRating.ofStars(3), WorkmanshipRating.satisfactory);
    expect(WorkmanshipRating.ofStars(1), WorkmanshipRating.poor);
  });

  test('only a completed or closed report is whole', () {
    expect(
      workOrderFormIsComplete(report(status: ReportStatus.closed)),
      isTrue,
    );
    expect(
      workOrderFormIsComplete(report(status: ReportStatus.completed)),
      isTrue,
    );
    expect(
      workOrderFormIsComplete(report(status: ReportStatus.inProgress)),
      isFalse,
    );
  });

  test(
    'the form is drawn as a PDF, blank or filled, remarks on any length',
    () async {
      final blank = await WorkOrderFormPdf.build(const WorkOrderFormData());
      final filled = await WorkOrderFormPdf.build(
        WorkOrderFormData(
          problem: 'Broken ceiling fan',
          generalRemarks: List.filled(60, 'remark').join(' '),
          materials: [
            for (var i = 0; i < 7; i++)
              ReconciliationLine(
                item: 'Item $i (pcs)',
                quantityIn: '2',
                quantityUsed: '1',
                quantityOut: '1',
              ),
          ],
          rating: WorkmanshipRating.outstanding,
        ),
      );
      for (final pdf in [blank, filled]) {
        expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      }
    },
  );
}
