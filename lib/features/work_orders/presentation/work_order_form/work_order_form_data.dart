import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../accomplishment/data/models/accomplishment_report.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../../../feedback/data/models/service_feedback.dart';
import '../../../inventory/data/models/material_balance.dart';
import '../../data/models/work_order.dart';

/// The five boxes of the form's Workmanship Rating, left to right.
enum WorkmanshipRating {
  outstanding('Outstanding'),
  verySatisfactory('Very Satisfactory'),
  satisfactory('Satisfactory'),
  unsatisfactory('Unsatisfactory'),
  poor('Poor');

  const WorkmanshipRating(this.label);

  final String label;

  /// The box for a 1–5 star rating: 5 is Outstanding, 1 is Poor.
  static WorkmanshipRating ofStars(int stars) =>
      values[(5 - stars).clamp(0, values.length - 1)];
}

/// One line of the form's Materials and Tools Reconciliation.
@immutable
class ReconciliationLine {
  const ReconciliationLine({
    required this.item,
    required this.quantityIn,
    required this.quantityUsed,
    required this.quantityOut,
  });

  /// "PVC pipe ½ in (pcs)".
  final String item;

  /// Blank when none.
  final String quantityIn;
  final String quantityUsed;
  final String quantityOut;
}

/// What GSUhub writes on GSU's paper Work Order Form,
/// FM-DOrSU-GENSRVC-04 (2026-12-09), box by box. A box is null, and left
/// blank on the form, until the step that fills it has happened: the
/// form holds only what has been done.
///
/// The form itself is not changed: its boxes, their labels and their
/// order are GSU's. This only decides what goes in each.
@immutable
class WorkOrderFormData {
  const WorkOrderFormData({
    this.department,
    this.dateRequested,
    this.classroomOffice,
    this.dateStarted,
    this.timeStarted,
    this.timeFinished,
    this.dateCompleted,
    this.dateNeeded,
    this.problem,
    this.workDescription,
    this.workDetails,
    this.generalRemarks,
    this.materials = const [],
    this.requestedBy,
    this.assignedTo,
    this.inspectedBy,
    this.conformedBy,
    this.rating,
  });

  /// The form for [report], from what GSUhub holds about it.
  ///
  /// [names] are people's names by account id: the assigned personnel and
  /// whoever signed the work off. [approvalNote] is the remark the
  /// administrator left when signing it off, from the audit trail.
  factory WorkOrderFormData.of({
    required DamageReport report,
    WorkOrder? workOrder,
    List<AccomplishmentReport> accomplishments = const [],
    List<MaterialBalance> materials = const [],
    ServiceFeedback? feedback,
    String? department,
    Map<String, String> names = const {},
    String? approvalNote,
  }) {
    final started = workOrder?.startedAt?.toLocal();
    final signedOff = workOrder?.status == WorkOrderStatus.completed;
    // The report the work was signed off on: the latest, once it was.
    final latest = [...accomplishments]
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    final approved = signedOff ? latest.firstOrNull : null;
    // The work done, as the technician reported it: once it is filed for
    // sign-off, or signed off.
    final reported = workOrder?.status == WorkOrderStatus.forReview || signedOff
        ? latest.firstOrNull
        : null;
    final finished = approved?.submittedAt.toLocal();
    final assigned = [
      for (final id in workOrder?.assignedPersonnelIds ?? const <String>[])
        ?names[id],
    ];
    final conformed =
        report.requestorConfirmation == RepairConfirmation.fixed &&
        !report.confirmedAutomatically;

    return WorkOrderFormData(
      department: _text(department),
      dateRequested: _date.format(report.submittedAt.toLocal()),
      classroomOffice: _text(report.locationDescription ?? report.facilityName),
      dateStarted: started == null ? null : _date.format(started),
      timeStarted: started == null ? null : _time.format(started),
      timeFinished: finished == null ? null : _time.format(finished),
      dateCompleted: finished == null ? null : _date.format(finished),
      // A calendar day, kept at UTC midnight: not moved to local time.
      dateNeeded: report.dateNeeded == null
          ? null
          : _date.format(report.dateNeeded!),
      problem: [
        report.title.trim(),
        report.description.trim(),
      ].where((part) => part.isNotEmpty).join('\n'),
      workDescription: _text(workOrder?.diagnosis),
      workDetails: _text(reported?.completionNotes),
      generalRemarks: signedOff ? _text(approvalNote) : null,
      materials: [
        for (final line in materials)
          if (line.issued > 0 || line.used > 0 || line.returned > 0)
            ReconciliationLine(
              item: '${line.itemName} (${line.unitOfMeasurement})',
              quantityIn: _quantity(line.issued),
              quantityUsed: _quantity(line.used),
              quantityOut: _quantity(line.returned),
            ),
      ],
      requestedBy: _text(report.reporterName),
      assignedTo: assigned.isEmpty ? null : assigned.join(', '),
      inspectedBy: approved?.reviewedBy == null
          ? null
          : names[approved!.reviewedBy],
      conformedBy: conformed ? _text(report.reporterName) : null,
      rating: feedback == null
          ? null
          : WorkmanshipRating.ofStars(feedback.serviceQualityRating),
    );
  }

  final String? department;
  final String? dateRequested;
  final String? classroomOffice;
  final String? dateStarted;
  final String? timeStarted;
  final String? timeFinished;
  final String? dateCompleted;
  final String? dateNeeded;
  final String? problem;
  final String? workDescription;
  final String? workDetails;
  final String? generalRemarks;
  final List<ReconciliationLine> materials;
  final String? requestedBy;
  final String? assignedTo;
  final String? inspectedBy;
  final String? conformedBy;
  final WorkmanshipRating? rating;

  static final DateFormat _date = DateFormat('MMMM d, y');
  static final DateFormat _time = DateFormat('h:mm a');

  static String? _text(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// "2", "1.5"; blank for none.
  static String _quantity(double value) {
    if (value <= 0) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value
              .toStringAsFixed(2)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
  }
}

/// Whether [report] is done, so its form is whole: Completed or Closed.
/// Any other report exports with a warning first.
bool workOrderFormIsComplete(DamageReport report) =>
    report.status == ReportStatus.completed ||
    report.status == ReportStatus.closed;
