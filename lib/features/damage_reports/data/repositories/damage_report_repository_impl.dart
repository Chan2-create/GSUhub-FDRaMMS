import 'package:supabase/supabase.dart' show CountOption;

import '../../../../core/constants/damage_categories.dart';
import '../../../../core/data/supabase_repository.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/enums/report_status.dart';
import '../../../../core/utils/result.dart';
import '../../../audit/data/models/audit_actor.dart';
import '../models/damage_report.dart';
import '../models/report_assessment.dart';
import '../models/report_submission.dart';
import '../models/report_work_details.dart';
import '../models/status_change.dart';
import 'damage_report_repository.dart';

/// Supabase-backed [DamageReportRepository] (Objective 1). Persistence
/// only: the classification, scoring and duplicate rules (Objective 4)
/// live in `features/classification/domain`, and this stores what they
/// decide.
///
/// Every move goes through a report function
/// (supabase/migrations/*_report_functions.sql), which checks the stored
/// report, writes the timeline entry and the requestor's notice, and
/// audits the change, all in one transaction.
class DamageReportRepositoryImpl extends SupabaseRepository
    implements DamageReportRepository {
  const DamageReportRepositoryImpl({
    required super.client,
    required super.guard,
    super.live,
  });

  static const String _table = 'damage_reports';

  static const int statusHistoryLimit = 50;

  @override
  Future<Result<DamageReport>> getById(String id) =>
      getOne(table: _table, id: id, convert: DamageReport.fromRecord);

  @override
  Stream<Result<DamageReport>> watchById(String id) =>
      watchOne(table: _table, id: id, convert: DamageReport.fromRecord);

  @override
  Stream<Result<List<StatusChange>>> watchStatusHistory(String reportId) =>
      watchMany(
        stream: liveRows(
          'report_status_history',
          (rows) => rows
              .eq('report_id', reportId)
              .order('changed_at', ascending: true)
              // Far beyond any real report's history; a bound all the same.
              .limit(statusHistoryLimit),
        ),
        convert: StatusChange.fromRecord,
      );

  /// One answer of `report_work_details`, read again on a change to the
  /// report or its timeline. The work order and the accomplishment report
  /// are out of the requestor's sight, so their changes are never heard;
  /// every one the page shows (assigned, rescheduled, sent in) writes the
  /// report's timeline too.
  @override
  Stream<Result<ReportWorkDetails>> watchWorkDetails(String reportId) =>
      guard.stream(
        live
            .watchRows(
              tables: const {_table, 'report_status_history'},
              fetch: () async {
                final answer = await client.rpc<dynamic>(
                  'report_work_details',
                  params: {'report_id': reportId},
                );
                return [if (answer is Map<String, dynamic>) answer];
              },
            )
            .map(
              (rows) => rows.isEmpty
                  ? ReportWorkDetails.none
                  : ReportWorkDetails.fromJson(rows.first),
            ),
      );

  @override
  Stream<Result<List<DamageReport>>> watchByReporter(String reporterId) =>
      watchMany(
        stream: liveRows(
          _table,
          (rows) => rows
              .eq('reporter_id', reporterId)
              .order('submitted_at')
              .limit(DamageReportRepository.reporterQueryLimit),
        ),
        convert: DamageReport.fromRecord,
      );

  @override
  Stream<Result<List<DamageReport>>> watchAll({
    ReportStatus? status,
    PriorityLevel? priority,
    String? categoryId,
    bool excludeDuplicates = true,
  }) =>
      // One read for every filter: the dashboard, the table and the
      // assignment queue narrow the same list, each its own way.
      watchMany(
        stream: liveRows(_table, (rows) => rows.order('submitted_at')),
        convert: DamageReport.fromRecord,
      ).map(
        (result) => result.map(
          (reports) => [
            for (final report in reports)
              if ((!excludeDuplicates || report.duplicateOf == null) &&
                  (status == null || report.status == status) &&
                  (priority == null || report.officialPriority == priority) &&
                  (categoryId == null || report.category?.id == categoryId))
                report,
          ],
        ),
      );

  @override
  Future<Result<String>> create(DamageReport report) =>
      SupabaseRepository.unsupported('DamageReportRepository.create');

  @override
  String newReportId() => SupabaseRepository.newId();

  @override
  Future<Result<void>> submit({
    required String reportId,
    required ReportSubmission submission,
  }) =>
      // Safe to retry: filing again under the same id is a no-op.
      rpc('submit_report', {
        'id': reportId,
        'title': submission.title,
        'description': submission.description,
        'requestor_priority': submission.requestorPriority.id,
        'requestor_category': submission.requestorCategory?.id,
        // The keyword classifier's match, made on the filing phone (4.A).
        'category': submission.classifiedCategory?.id,
        'facility_id': submission.facilityId,
        'facility_name': submission.facilityName,
        'location_description': submission.locationDescription,
        'asset_id': submission.assetId,
        'latitude': submission.coordinates?.latitude,
        'longitude': submission.coordinates?.longitude,
        'photo_urls': submission.photoUrls,
        'date_needed': switch (submission.dateNeeded) {
          final day? =>
            '${day.year.toString().padLeft(4, '0')}-'
                '${day.month.toString().padLeft(2, '0')}-'
                '${day.day.toString().padLeft(2, '0')}',
          null => null,
        },
      });

  @override
  Future<Result<void>> confirmRepair({
    required String reportId,
    required bool fixed,
    required AuditActor actor,
    String? reason,
    String? photoUrl,
  }) => rpc('confirm_repair', {
    'report_id': reportId,
    'fixed': fixed,
    'reason': reason?.trim(),
    'photo_url': photoUrl,
  });

  @override
  Future<Result<void>> reopenForRework({
    required String reportId,
    required AuditActor actor,
    String? note,
  }) => rpc('reopen_for_rework', {'report_id': reportId, 'note': note?.trim()});

  @override
  Future<Result<void>> update(DamageReport report) =>
      SupabaseRepository.unsupported('DamageReportRepository.update');

  @override
  Future<Result<void>> recordAssessment({
    required String reportId,
    required ReportAssessment assessment,
    required AuditActor actor,
    DateTime? basedOnUpdate,
  }) => rpc('record_assessment', {
    'report_id': reportId,
    'category': assessment.category.id,
    'classified_automatically': assessment.classifiedAutomatically,
    'severity_rating': assessment.severityRating,
    'safety_risk_rating': assessment.safetyRiskRating,
    'frequency_rating': assessment.frequencyRating,
    'location_importance_rating': assessment.locationImportanceRating,
    'priority_score': assessment.priorityScore,
    'recommended_priority': assessment.recommendedPriority.id,
    'official_priority': assessment.officialPriority.id,
    'reason': assessment.reason,
    'expected_updated_at': SupabaseRepository.time(basedOnUpdate),
  });

  @override
  Future<Result<int>> countSimilarReports({
    required String facilityId,
    required DamageCategory category,
    required DateTime since,
  }) => guard.call(() async {
    // A count, not a read of the reports: the hint needs a number.
    final response = await client
        .from(_table)
        .select('id')
        .eq('facility_id', facilityId)
        .eq('category', category.id)
        .gte('submitted_at', SupabaseRepository.time(since)!)
        .count(CountOption.exact);
    return response.count;
  });

  @override
  Future<Result<void>> transitionStatus({
    required String reportId,
    required ReportStatus to,
    required AuditActor actor,
    String? reason,
  }) => rpc('transition_report', {
    'report_id': reportId,
    'to_status': to.id,
    'reason': reason,
  });

  @override
  Future<Result<void>> reschedule({
    required String reportId,
    required String reason,
    required DateTime rescheduledTo,
    required AuditActor actor,
  }) => rpc('reschedule_report', {
    'report_id': reportId,
    'reason': reason.trim(),
    'rescheduled_to': SupabaseRepository.time(rescheduledTo),
  });

  @override
  Future<Result<void>> setArchived({
    required String reportId,
    required bool archived,
    required AuditActor actor,
  }) => rpc('set_report_archived', {'id': reportId, 'archived': archived});

  @override
  Future<Result<void>> mergeDuplicates({
    required String parentReportId,
    required List<String> duplicateReportIds,
    required AuditActor actor,
  }) => rpc('merge_duplicates', {
    'parent_id': parentReportId,
    'duplicate_ids': duplicateReportIds,
  });

  @override
  Future<Result<void>> keepSeparate({
    required String reportId,
    required String otherReportId,
    required AuditActor actor,
  }) => rpc('keep_separate', {
    'report_id': reportId,
    'other_report_id': otherReportId,
  });
}
