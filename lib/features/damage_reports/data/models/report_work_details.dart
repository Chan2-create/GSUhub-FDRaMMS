import 'package:flutter/foundation.dart';

/// What the requestor's report page says about the work (2026-12-22,
/// docs/architecture_decisions.md §81), from the database's
/// `report_work_details`: the day the work is planned for, while it is to
/// be done, and what the technician did, once they have sent it in.
///
/// A requestor cannot read the work order or the technician's
/// accomplishment report, and is not told the rest of them: the task list,
/// the materials, the note to the technician.
@immutable
class ReportWorkDetails {
  const ReportWorkDetails({this.plannedFor, this.workDone});

  /// From the function's answer; a key it leaves out is null.
  factory ReportWorkDetails.fromJson(Map<String, dynamic> json) =>
      ReportWorkDetails(
        plannedFor: _time(json['plannedFor']),
        workDone: switch (json['workDone']) {
          final Map<String, dynamic> done => WorkDone.fromJson(done),
          _ => null,
        },
      );

  /// Nothing to say yet: no work order, or nothing planned or sent in.
  static const ReportWorkDetails none = ReportWorkDetails();

  /// The work order's scheduled day, while the report is assigned or in
  /// progress.
  final DateTime? plannedFor;

  /// The technician's latest accomplishment report, once the work is
  /// submitted for review, signed off or rated.
  final WorkDone? workDone;

  @override
  bool operator ==(Object other) =>
      other is ReportWorkDetails &&
      other.plannedFor == plannedFor &&
      other.workDone == workDone;

  @override
  int get hashCode => Object.hash(plannedFor, workDone);

  @override
  String toString() =>
      'ReportWorkDetails(plannedFor: $plannedFor, workDone: $workDone)';
}

/// What the technician wrote of the work and the photos they sent with it.
@immutable
class WorkDone {
  const WorkDone({
    required this.description,
    required this.submittedAt,
    this.photoUrls = const [],
    this.technicianName,
  });

  factory WorkDone.fromJson(Map<String, dynamic> json) => WorkDone(
    description: json['description'] as String? ?? '',
    submittedAt: _time(json['submittedAt']) ?? DateTime.utc(1970),
    photoUrls: [
      for (final url in json['photoUrls'] as List<dynamic>? ?? const [])
        if (url is String && url.isNotEmpty) url,
    ],
    technicianName: json['technicianName'] as String?,
  );

  /// The Work Order Form's "Work Description/Details".
  final String description;
  final DateTime submittedAt;

  /// The photos of the finished work, at most five.
  final List<String> photoUrls;
  final String? technicianName;

  @override
  bool operator ==(Object other) =>
      other is WorkDone &&
      other.description == description &&
      other.submittedAt == submittedAt &&
      listEquals(other.photoUrls, photoUrls) &&
      other.technicianName == technicianName;

  @override
  int get hashCode => Object.hash(
    description,
    submittedAt,
    Object.hashAll(photoUrls),
    technicianName,
  );

  @override
  String toString() => 'WorkDone(by $technicianName at $submittedAt)';
}

DateTime? _time(Object? value) => switch (value) {
  final String text => DateTime.tryParse(text)?.toUtc(),
  _ => null,
};
