import 'package:flutter/foundation.dart' show listEquals;

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/data/data_record.dart';
import '../../../../core/data/geo_coordinates.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/repair_confirmation.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/record_converters.dart';

/// A `damage_reports` document — the facility damage report a requestor
/// submits, and the primary input to the whole maintenance lifecycle
/// (manuscript §1.7 "Facility Damage Report").
///
/// Carries three distinct notions of priority, which the manuscript keeps
/// deliberately separate (§1.2, §3.4):
///
/// 1. [requestorPriority] — what the requestor picked at submission, as
///    supplementary information only. Never authoritative.
/// 2. [recommendedPriority] / [priorityScore] — what the weighted
///    rule-based formula computed. Decision-support only.
/// 3. [officialPriority] — what the authorized GSU Administrator
///    confirmed or overrode. The only one that drives scheduling.
///
/// The four 1–4 criterion ratings that feed [priorityScore] are given by
/// an administrator while reviewing the report — the manuscript never says
/// who rates them, and Chris decided this on 2026-10-12 (Objective 4.B).
/// They stay null until then. See docs/data_dictionary.md.
class DamageReport {
  DamageReport({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    required this.title,
    required this.description,
    required this.requestorPriority,
    required this.status,
    required this.submittedAt,
    required this.updatedAt,
    this.archivedAt,
    this.category,
    this.classifiedAutomatically = false,
    this.requestorCategory,
    this.facilityId,
    this.facilityName,
    this.locationDescription,
    this.assetId,
    this.coordinates,
    this.photoUrls = const [],
    this.severityRating,
    this.safetyRiskRating,
    this.frequencyRating,
    this.locationImportanceRating,
    this.priorityScore,
    this.recommendedPriority,
    this.officialPriority,
    this.duplicateOf,
    this.dismissedDuplicateIds = const [],
    this.workOrderId,
    this.reviewedBy,
    this.reviewedAt,
    this.rejectionReason,
    this.dateNeeded,
    this.requestorConfirmation,
    this.confirmationNote,
    this.confirmationPhotoUrl,
    this.confirmedAt,
    this.confirmedAutomatically = false,
    this.rescheduledTo,
    this.rescheduleReason,
    this.refNo,
  }) {
    DisplayId.remember(id, refNo);
    RecordConverters.validateNotBlank(reporterId, 'reporterId');
    RecordConverters.validateNotBlank(title, 'title');
    // Manuscript §3.4 Reporting Policy: "Each report must contain complete
    // and accurate information, including the description of the issue".
    RecordConverters.validateNotBlank(description, 'description');
    _validateRating(severityRating, 'severityRating');
    _validateRating(safetyRiskRating, 'safetyRiskRating');
    _validateRating(frequencyRating, 'frequencyRating');
    _validateRating(locationImportanceRating, 'locationImportanceRating');
    if (priorityScore != null) {
      // Bounds of the weighted formula when every criterion is rated 1–4
      // (manuscript Table 3.4 / Table 3.5).
      RecordConverters.validateRange(priorityScore!, 1.0, 4.0, 'priorityScore');
    }
  }

  factory DamageReport.fromRecord(DataRecord record) {
    final data = record.fields;
    return DamageReport(
      id: record.id,
      reporterId: RecordConverters.require<String>(data, 'reporterId'),
      reporterName: RecordConverters.require<String>(data, 'reporterName'),
      title: RecordConverters.require<String>(data, 'title'),
      description: RecordConverters.require<String>(data, 'description'),
      requestorPriority: RecordConverters.requireEnum(
        data,
        'requestorPriority',
        PriorityLevel.fromId,
      ),
      status: RecordConverters.requireEnum(data, 'status', ReportStatus.fromId),
      category: RecordConverters.optionalEnum(
        data,
        'category',
        DamageCategory.fromId,
      ),
      classifiedAutomatically:
          RecordConverters.optional<bool>(data, 'classifiedAutomatically') ??
          false,
      requestorCategory: RecordConverters.optionalEnum(
        data,
        'requestorCategory',
        DamageCategory.fromId,
      ),
      facilityId: RecordConverters.optional<String>(data, 'facilityId'),
      facilityName: RecordConverters.optional<String>(data, 'facilityName'),
      locationDescription: RecordConverters.optional<String>(
        data,
        'locationDescription',
      ),
      assetId: RecordConverters.optional<String>(data, 'assetId'),
      coordinates: RecordConverters.optional<GeoCoordinates>(
        data,
        'coordinates',
      ),
      photoUrls: RecordConverters.stringList(data, 'photoUrls'),
      severityRating: RecordConverters.optional<int>(data, 'severityRating'),
      safetyRiskRating: RecordConverters.optional<int>(
        data,
        'safetyRiskRating',
      ),
      frequencyRating: RecordConverters.optional<int>(data, 'frequencyRating'),
      locationImportanceRating: RecordConverters.optional<int>(
        data,
        'locationImportanceRating',
      ),
      priorityScore: RecordConverters.optional<num>(
        data,
        'priorityScore',
      )?.toDouble(),
      recommendedPriority: RecordConverters.optionalEnum(
        data,
        'recommendedPriority',
        PriorityLevel.fromId,
      ),
      officialPriority: RecordConverters.optionalEnum(
        data,
        'officialPriority',
        PriorityLevel.fromId,
      ),
      duplicateOf: RecordConverters.optional<String>(data, 'duplicateOf'),
      dismissedDuplicateIds: RecordConverters.stringList(
        data,
        'dismissedDuplicateIds',
      ),
      workOrderId: RecordConverters.optional<String>(data, 'workOrderId'),
      reviewedBy: RecordConverters.optional<String>(data, 'reviewedBy'),
      reviewedAt: RecordConverters.optionalDate(data, 'reviewedAt'),
      rejectionReason: RecordConverters.optional<String>(
        data,
        'rejectionReason',
      ),
      dateNeeded: RecordConverters.optionalDate(data, 'dateNeeded'),
      requestorConfirmation: RecordConverters.optionalEnum(
        data,
        'requestorConfirmation',
        RepairConfirmation.fromId,
      ),
      confirmationNote: RecordConverters.optional<String>(
        data,
        'confirmationNote',
      ),
      confirmationPhotoUrl: RecordConverters.optional<String>(
        data,
        'confirmationPhotoUrl',
      ),
      confirmedAt: RecordConverters.optionalDate(data, 'confirmedAt'),
      confirmedAutomatically:
          RecordConverters.optional<bool>(data, 'confirmedAutomatically') ??
          false,
      submittedAt: RecordConverters.requireDate(data, 'submittedAt'),
      updatedAt: RecordConverters.requireDate(data, 'updatedAt'),
      archivedAt: RecordConverters.optionalDate(data, 'archivedAt'),
      rescheduledTo: RecordConverters.optionalDate(data, 'rescheduledTo'),
      rescheduleReason: RecordConverters.optional<String>(
        data,
        'rescheduleReason',
      ),
      refNo: RecordConverters.optional<String>(data, 'refNo'),
    );
  }

  static void _validateRating(int? value, String field) {
    if (value == null) return;
    RecordConverters.validateRange(value, 1, 4, field);
  }

  final String id;

  final String reporterId;

  /// DENORMALIZED from `users.fullName` — lets the Admin report table
  /// (manuscript Figure 16, "REPORTER" column) render without an N+1
  /// lookup per row. Written at submission; refreshed if the user renames.
  final String reporterName;

  /// Short summary shown in list views (Figure 21, "FACILITY / ISSUE
  /// TITLE").
  final String title;

  final String description;

  /// Set by the rule-based classifier, or by an Administrator when no
  /// keyword matched. Null until classified — manuscript §3.4: reports
  /// that match no keyword "are forwarded to the authorized GSU
  /// Administrator for manual review and classification".
  final DamageCategory? category;

  /// Whether [category] came from keyword matching (`true`) or an
  /// Administrator's manual classification (`false`). Shows how often the
  /// keyword dictionary actually fires (Objective 4.A).
  final bool classifiedAutomatically;

  /// The damage type the requestor picked on the form (Objective 3.C,
  /// Figma "DAMAGE TYPE"). A suggestion only, kept apart from [category]
  /// the way [requestorPriority] is kept apart from [officialPriority]:
  /// the manuscript has the keyword classifier or an Administrator decide
  /// the category (§3.4), and a requestor's guess at the trade must not
  /// route the job by itself. Null when they left it unpicked.
  final DamageCategory? requestorCategory;

  final String? facilityId;

  /// DENORMALIZED from `facilities.name` — same read-performance reason as
  /// [reporterName] (Figure 16, "LOCATION" column).
  final String? facilityName;

  final String? locationDescription;

  /// Set when the requestor scanned an asset's QR code rather than only
  /// naming a facility.
  final String? assetId;

  /// Device GPS at submission. Explicitly supplementary — manuscript §2.2:
  /// geo-tagging "does not replace the requestor's own location details".
  final GeoCoordinates? coordinates;

  /// Cloud Storage download URLs for photo evidence.
  final List<String> photoUrls;

  /// The requestor's own urgency selection (§1.2). Supplementary; does not
  /// determine [officialPriority].
  final PriorityLevel requestorPriority;

  /// 1–4 weighted-formula criteria (manuscript Table 3.4), rated by an
  /// administrator during review (Objective 4.B). Null until then.
  final int? severityRating;
  final int? safetyRiskRating;
  final int? frequencyRating;
  final int? locationImportanceRating;

  /// Computed weighted score, 1.00–4.00 (Objective 4.B). Null until the
  /// criteria above are rated.
  final double? priorityScore;

  /// [priorityScore] mapped through the Table 3.5 thresholds. Decision
  /// support only.
  final PriorityLevel? recommendedPriority;

  /// The Administrator's confirmed or modified priority — the only
  /// authoritative one (§1.2). Null until reviewed.
  final PriorityLevel? officialPriority;

  final ReportStatus status;

  /// Set when this report was merged into another as a duplicate. The
  /// merged report keeps its own document and id (manuscript §3.4:
  /// administrators may "merge, dismiss, or retain" flagged duplicates).
  final String? duplicateOf;

  /// Reports an administrator has ruled are *not* duplicates of this one —
  /// §3.4's "dismiss duplicate flags, or retain reports as separate
  /// maintenance requests" (Objective 4.C). Kept on both reports of the
  /// pair, so the detector never flags them together again.
  final List<String> dismissedDuplicateIds;

  /// The work order raised from this report. Several reports can point at
  /// the same work order — see `WorkOrder.reportIds`.
  final String? workOrderId;

  final String? reviewedBy;
  final DateTime? reviewedAt;

  /// Why an administrator rejected the report. Required on rejection and
  /// null otherwise: a dismissed report with no recorded reason tells the
  /// requestor nothing and leaves no trail for the next reviewer.
  final String? rejectionReason;

  /// By when the requestor needs it fixed, if they said (2026-12-05).
  /// GSU is warned when it is scheduled later.
  final DateTime? dateNeeded;

  /// The requestor's answer once the work is signed off (2026-12-05):
  /// fixed, or not fixed with [confirmationNote] and maybe a photo. Null
  /// until they answer, or it confirms itself.
  final RepairConfirmation? requestorConfirmation;
  final String? confirmationNote;
  final String? confirmationPhotoUrl;
  final DateTime? confirmedAt;

  /// Confirmed by GSUhub after the set working days without an answer.
  final bool confirmedAutomatically;

  /// Completed, signed off, and waiting for the requestor to say whether
  /// it is fixed.
  bool get awaitsConfirmation =>
      status == ReportStatus.completed && requestorConfirmation == null;

  final DateTime submittedAt;
  final DateTime updatedAt;

  /// When an administrator archived the report (2026-11-08): out of the
  /// console's lists, its status and history untouched. Null when not.
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  /// The date an administrator moved the work to because nobody, or no
  /// equipment, was free to take it yet (2026-11-26), with [rescheduleReason]
  /// saying why. The report stays approved meanwhile; both are shown to
  /// the requestor. Null when it was never rescheduled.
  final DateTime? rescheduledTo;

  /// Why the work waits until [rescheduledTo]. Required with it.
  final String? rescheduleReason;

  /// The reference number the database gave it, DR-2026-0042
  /// (2026-12-11); null where none is stored. Read only: the database
  /// numbers each report as it is filed.
  final String? refNo;

  /// Approved, waiting for assignment, and moved to a later date: what the
  /// report page and the requestor's app call "rescheduled".
  bool get isRescheduled => awaitsAssignment && rescheduledTo != null;

  /// Whether this report was merged into another and should be hidden from
  /// active queues.
  bool get isDuplicate => duplicateOf != null;

  /// The priority that should actually drive scheduling: the
  /// Administrator's decision once made, falling back to the computed
  /// recommendation, then to the requestor's own selection.
  PriorityLevel get effectivePriority =>
      officialPriority ?? recommendedPriority ?? requestorPriority;

  /// Whether an administrator has confirmed the official priority. Until
  /// then [effectivePriority] is only a suggestion, and the UI marks it as
  /// one.
  bool get isPriorityConfirmed => officialPriority != null;

  /// The damage type the General Services Unit has decided on: the
  /// **official classification**. Null until it has: an administrator set
  /// it by hand, confirmed it with the official priority (4.C), or approved
  /// the report with it. The keyword classifier's guess (4.A) on a report
  /// still in review, or one turned down, merged or archived, is a
  /// suggestion, not a decision, and nothing presents it as one.
  ///
  /// The requestor's own choice is [requestorCategory], kept as filed
  /// whatever this becomes.
  DamageCategory? get officialCategory {
    final decided = category;
    if (decided == null) return null;
    // Confirmed with the official priority, in the one write that sets
    // both: official whoever the record names as its reviewer.
    if (isPriorityConfirmed) return decided;
    if (reviewedBy == null) return null;
    final approved = switch (status.progress) {
      ReportProgress.inProgress || ReportProgress.completed => true,
      ReportProgress.pending || ReportProgress.closedOut => false,
    };
    return approved || !classifiedAutomatically ? decided : null;
  }

  /// The keyword classifier's damage type while no administrator has
  /// decided: the system's suggestion, shown as one.
  DamageCategory? get suggestedCategory =>
      officialCategory == null && classifiedAutomatically ? category : null;

  /// Whether the report is still waiting for an administrator to review
  /// its classification and priority, and can still get that review.
  bool get awaitsAssessment => !isPriorityConfirmed && canBeAssessed;

  /// Whether an administrator may still set this report's classification
  /// and official priority (Objective 4.C): not merged, no work order yet,
  /// and still being reviewed or approved — the manuscript has the priority
  /// set "before work-order assignment" (§1.5).
  bool get canBeAssessed =>
      duplicateOf == null &&
      workOrderId == null &&
      (status == ReportStatus.submitted ||
          status == ReportStatus.underReview ||
          status == ReportStatus.approved);

  /// Approved and not yet tied to a work order, so it belongs in the
  /// assignment queue.
  bool get awaitsAssignment =>
      status == ReportStatus.approved && workOrderId == null;

  /// Whether a work order can actually be raised from this report. The
  /// category routes the job to a trade, and the manuscript has the
  /// administrator confirm or modify the official priority "before
  /// work-order assignment" (§1.5, Objective 4.C) — so without both the
  /// repository refuses, and the queue and the reports table check the
  /// same rule here rather than each keeping their own copy of it.
  bool get isAssignable =>
      awaitsAssignment && category != null && officialPriority != null;

  Map<String, dynamic> toFields() => {
    'reporterId': reporterId,
    'reporterName': reporterName,
    'title': title,
    'description': description,
    'category': category?.id,
    'classifiedAutomatically': classifiedAutomatically,
    'requestorCategory': requestorCategory?.id,
    'facilityId': facilityId,
    'facilityName': facilityName,
    'locationDescription': locationDescription,
    'assetId': assetId,
    'coordinates': coordinates,
    'photoUrls': photoUrls,
    'requestorPriority': requestorPriority.id,
    'severityRating': severityRating,
    'safetyRiskRating': safetyRiskRating,
    'frequencyRating': frequencyRating,
    'locationImportanceRating': locationImportanceRating,
    'priorityScore': priorityScore,
    'recommendedPriority': recommendedPriority?.id,
    'officialPriority': officialPriority?.id,
    'status': status.id,
    'duplicateOf': duplicateOf,
    'dismissedDuplicateIds': dismissedDuplicateIds,
    'workOrderId': workOrderId,
    'reviewedBy': reviewedBy,
    'reviewedAt': reviewedAt,
    'rejectionReason': rejectionReason,
    'dateNeeded': dateNeeded,
    'requestorConfirmation': requestorConfirmation?.id,
    'confirmationNote': confirmationNote,
    'confirmationPhotoUrl': confirmationPhotoUrl,
    'confirmedAt': confirmedAt,
    'confirmedAutomatically': confirmedAutomatically,
    'submittedAt': submittedAt,
    'updatedAt': updatedAt,
    'archivedAt': archivedAt,
    'rescheduledTo': rescheduledTo,
    'rescheduleReason': rescheduleReason,
  };

  DamageReport copyWith({
    String? id,
    String? reporterId,
    String? reporterName,
    String? title,
    String? description,
    DamageCategory? category,
    bool? classifiedAutomatically,
    DamageCategory? requestorCategory,
    String? facilityId,
    String? facilityName,
    String? locationDescription,
    String? assetId,
    GeoCoordinates? coordinates,
    List<String>? photoUrls,
    PriorityLevel? requestorPriority,
    int? severityRating,
    int? safetyRiskRating,
    int? frequencyRating,
    int? locationImportanceRating,
    double? priorityScore,
    PriorityLevel? recommendedPriority,
    PriorityLevel? officialPriority,
    ReportStatus? status,
    String? duplicateOf,
    List<String>? dismissedDuplicateIds,
    String? workOrderId,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? rejectionReason,
    DateTime? dateNeeded,
    RepairConfirmation? requestorConfirmation,
    String? confirmationNote,
    String? confirmationPhotoUrl,
    DateTime? confirmedAt,
    bool? confirmedAutomatically,
    bool clearConfirmation = false,
    DateTime? submittedAt,
    DateTime? updatedAt,
    DateTime? archivedAt,
    DateTime? rescheduledTo,
    String? rescheduleReason,
    String? refNo,
  }) => DamageReport(
    id: id ?? this.id,
    reporterId: reporterId ?? this.reporterId,
    reporterName: reporterName ?? this.reporterName,
    title: title ?? this.title,
    description: description ?? this.description,
    category: category ?? this.category,
    classifiedAutomatically:
        classifiedAutomatically ?? this.classifiedAutomatically,
    requestorCategory: requestorCategory ?? this.requestorCategory,
    facilityId: facilityId ?? this.facilityId,
    facilityName: facilityName ?? this.facilityName,
    locationDescription: locationDescription ?? this.locationDescription,
    assetId: assetId ?? this.assetId,
    coordinates: coordinates ?? this.coordinates,
    photoUrls: photoUrls ?? this.photoUrls,
    requestorPriority: requestorPriority ?? this.requestorPriority,
    severityRating: severityRating ?? this.severityRating,
    safetyRiskRating: safetyRiskRating ?? this.safetyRiskRating,
    frequencyRating: frequencyRating ?? this.frequencyRating,
    locationImportanceRating:
        locationImportanceRating ?? this.locationImportanceRating,
    priorityScore: priorityScore ?? this.priorityScore,
    recommendedPriority: recommendedPriority ?? this.recommendedPriority,
    officialPriority: officialPriority ?? this.officialPriority,
    status: status ?? this.status,
    duplicateOf: duplicateOf ?? this.duplicateOf,
    dismissedDuplicateIds: dismissedDuplicateIds ?? this.dismissedDuplicateIds,
    workOrderId: workOrderId ?? this.workOrderId,
    reviewedBy: reviewedBy ?? this.reviewedBy,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    dateNeeded: dateNeeded ?? this.dateNeeded,
    requestorConfirmation: clearConfirmation
        ? null
        : requestorConfirmation ?? this.requestorConfirmation,
    confirmationNote: clearConfirmation
        ? null
        : confirmationNote ?? this.confirmationNote,
    confirmationPhotoUrl: clearConfirmation
        ? null
        : confirmationPhotoUrl ?? this.confirmationPhotoUrl,
    confirmedAt: clearConfirmation ? null : confirmedAt ?? this.confirmedAt,
    confirmedAutomatically: clearConfirmation
        ? false
        : confirmedAutomatically ?? this.confirmedAutomatically,
    submittedAt: submittedAt ?? this.submittedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    archivedAt: archivedAt ?? this.archivedAt,
    rescheduledTo: rescheduledTo ?? this.rescheduledTo,
    rescheduleReason: rescheduleReason ?? this.rescheduleReason,
    refNo: refNo ?? this.refNo,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DamageReport) return false;
    return other.id == id &&
        other.reporterId == reporterId &&
        other.reporterName == reporterName &&
        other.title == title &&
        other.description == description &&
        other.category == category &&
        other.classifiedAutomatically == classifiedAutomatically &&
        other.requestorCategory == requestorCategory &&
        other.facilityId == facilityId &&
        other.facilityName == facilityName &&
        other.locationDescription == locationDescription &&
        other.assetId == assetId &&
        other.coordinates == coordinates &&
        listEquals(other.photoUrls, photoUrls) &&
        other.requestorPriority == requestorPriority &&
        other.severityRating == severityRating &&
        other.safetyRiskRating == safetyRiskRating &&
        other.frequencyRating == frequencyRating &&
        other.locationImportanceRating == locationImportanceRating &&
        other.priorityScore == priorityScore &&
        other.recommendedPriority == recommendedPriority &&
        other.officialPriority == officialPriority &&
        other.status == status &&
        other.duplicateOf == duplicateOf &&
        listEquals(other.dismissedDuplicateIds, dismissedDuplicateIds) &&
        other.workOrderId == workOrderId &&
        other.reviewedBy == reviewedBy &&
        other.reviewedAt == reviewedAt &&
        other.rejectionReason == rejectionReason &&
        other.dateNeeded == dateNeeded &&
        other.requestorConfirmation == requestorConfirmation &&
        other.confirmationNote == confirmationNote &&
        other.confirmationPhotoUrl == confirmationPhotoUrl &&
        other.confirmedAt == confirmedAt &&
        other.confirmedAutomatically == confirmedAutomatically &&
        other.submittedAt == submittedAt &&
        other.updatedAt == updatedAt &&
        other.archivedAt == archivedAt &&
        other.rescheduledTo == rescheduledTo &&
        other.rescheduleReason == rescheduleReason &&
        other.refNo == refNo;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    reporterId,
    reporterName,
    title,
    description,
    category,
    classifiedAutomatically,
    requestorCategory,
    facilityId,
    facilityName,
    locationDescription,
    assetId,
    coordinates,
    ...photoUrls,
    requestorPriority,
    severityRating,
    safetyRiskRating,
    frequencyRating,
    locationImportanceRating,
    priorityScore,
    recommendedPriority,
    officialPriority,
    status,
    duplicateOf,
    ...dismissedDuplicateIds,
    workOrderId,
    reviewedBy,
    reviewedAt,
    rejectionReason,
    dateNeeded,
    requestorConfirmation,
    confirmationNote,
    confirmationPhotoUrl,
    confirmedAt,
    confirmedAutomatically,
    submittedAt,
    updatedAt,
    archivedAt,
    refNo,
    rescheduledTo,
    rescheduleReason,
  ]);

  @override
  String toString() =>
      'DamageReport(id: $id, title: $title, category: $category, '
      'status: $status, effectivePriority: $effectivePriority)';
}
