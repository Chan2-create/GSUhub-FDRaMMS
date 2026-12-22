import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/damage_categories.dart';
import 'package:gsuhub/core/data/geo_coordinates.dart';
import 'package:gsuhub/core/data/row_record.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/features/audit/data/models/audit_log_entry.dart';
import 'package:gsuhub/features/classification/data/models/classification_rules_config.dart';
import 'package:gsuhub/features/damage_reports/data/models/damage_report.dart';
import 'package:gsuhub/features/damage_reports/data/models/report_work_details.dart';
import 'package:gsuhub/features/damage_reports/data/models/status_change.dart';
import 'package:gsuhub/features/facilities/data/models/facility.dart';
import 'package:gsuhub/features/feedback/data/models/service_feedback.dart';
import 'package:gsuhub/features/notifications/data/models/app_notification.dart';
import 'package:gsuhub/features/user_management/data/models/app_user.dart';
import 'package:gsuhub/features/work_orders/data/models/work_order.dart';

/// Rows as the Supabase API returns them: snake_case columns, timestamps
/// as ISO strings with an offset, coordinates as two numbers.
void main() {
  const stamp = '2026-10-16T08:30:00.123456+00:00';
  final when = DateTime.utc(2026, 10, 16, 8, 30, 0, 123, 456);

  test('columns become fields, and timestamps UTC DateTimes', () {
    final fields = RowRecord.fields({
      'id': 'x',
      'full_name': 'Ana',
      'active_task_count': 2,
      'created_at': stamp,
      'timestamp': stamp,
      'due_date': null,
    });
    expect(fields['fullName'], 'Ana');
    expect(fields['activeTaskCount'], 2);
    expect(fields['createdAt'], when);
    expect((fields['createdAt'] as DateTime).isUtc, isTrue);
    expect(fields['timestamp'], when);
    expect(fields['dueDate'], isNull);
  });

  test('a time Realtime sends without a zone is read as UTC', () {
    final fields = RowRecord.fields({
      'id': 'x',
      'updated_at': '2026-10-16T08:30:00.123456',
    });
    expect(fields['updatedAt'], DateTime.utc(2026, 10, 16, 8, 30, 0, 123, 456));
  });

  test('a damage report row, coordinates and all, reads as the report', () {
    final report = DamageReport.fromRecord(
      RowRecord.fromRow({
        'id': 'r-1',
        'reporter_id': 'u-1',
        'reporter_name': 'Maria Santos',
        'title': 'Flickering lights',
        'description': 'Room 101.',
        'category': 'electrical',
        'classified_automatically': true,
        'requestor_category': null,
        'facility_id': 'f-1',
        'facility_name': 'Engineering Building',
        'location_description': null,
        'asset_id': null,
        'latitude': 7.1,
        'longitude': 126,
        'photo_urls': ['https://photos.test/1.jpg'],
        'requestor_priority': 'high',
        'severity_rating': 3,
        'safety_risk_rating': null,
        'frequency_rating': null,
        'location_importance_rating': null,
        'priority_score': 3,
        'recommended_priority': null,
        'official_priority': null,
        'status': 'submitted',
        'duplicate_of': null,
        'dismissed_duplicate_ids': <String>[],
        'work_order_id': null,
        'reviewed_by': null,
        'reviewed_at': null,
        'rejection_reason': null,
        'submitted_at': stamp,
        'updated_at': stamp,
      }),
    );
    expect(report.id, 'r-1');
    expect(report.status, ReportStatus.submitted);
    expect(report.category, DamageCategory.electrical);
    expect(
      report.coordinates,
      const GeoCoordinates(latitude: 7.1, longitude: 126),
    );
    expect(report.photoUrls, ['https://photos.test/1.jpg']);
    expect(report.priorityScore, 3);
    expect(report.submittedAt, when);
  });

  test('a scheduled report and its history read, the date as a DateTime '
      '(2026-11-26: as text it failed every list the report was in)', () {
    final report = DamageReport.fromRecord(
      RowRecord.fromRow({
        'id': 'r-2',
        'reporter_id': 'u-1',
        'reporter_name': 'Maria Santos',
        'title': 'Flickering lights',
        'description': 'Room 101.',
        'category': 'electrical',
        'classified_automatically': true,
        'facility_id': 'f-1',
        'facility_name': 'Engineering Building',
        'latitude': null,
        'longitude': null,
        'photo_urls': ['https://photos.test/1.jpg'],
        'requestor_priority': 'high',
        'priority_score': 3,
        'official_priority': 'high',
        'status': 'approved',
        'dismissed_duplicate_ids': <String>[],
        'submitted_at': stamp,
        'updated_at': stamp,
        'rescheduled_to': '2026-12-02T00:00:00+00:00',
        'reschedule_reason': 'No electrician free this week.',
      }),
    );
    expect(report.rescheduledTo, DateTime.utc(2026, 12, 2));
    expect(report.rescheduleReason, 'No electrician free this week.');

    final change = StatusChange.fromRecord(
      RowRecord.fromRow({
        'id': 'h-2',
        'report_id': 'r-2',
        'status': 'approved',
        'changed_at': stamp,
        'changed_by': 'u-admin',
        'note': 'No electrician free this week.',
        'rescheduled_to': '2026-12-02T08:00:00+08:00',
      }),
    );
    expect(change.rescheduledTo, DateTime.utc(2026, 12, 2));
    expect(change.isReschedule, isTrue);
  });

  test('a timeline row says who made it, and a material step reads as a step '
      'under the report\'s own status (2026-12-22)', () {
    final waiting = StatusChange.fromRecord(
      RowRecord.fromRow({
        'id': 'h-3',
        'report_id': 'r-1',
        'status': 'assigned',
        'step': 'waitingForMaterials',
        'changed_at': stamp,
        'changed_by': 'u-tech',
        'changed_by_role': 'maintenancePersonnel',
        'changed_by_name': 'Marcus Wright',
        'note':
            'Waiting for materials: the technician asked GSU for what '
            'the work needs.',
      }),
    );
    expect(waiting.event, TimelineEvent.waitingForMaterials);
    expect(waiting.status, ReportStatus.assigned);
    expect(waiting.changedByRole, UserRole.maintenancePersonnel);
    expect(waiting.changedByName, 'Marcus Wright');
    // Written back as it was stored: the step in its own column.
    expect(waiting.toFields()['status'], 'assigned');
    expect(waiting.toFields()['step'], 'waitingForMaterials');

    // A step this app does not know yet, and a role it does not know,
    // read as an older app reads them: the status, and nobody named.
    final later = StatusChange.fromRecord(
      RowRecord.fromRow({
        'id': 'h-4',
        'report_id': 'r-1',
        'status': 'inProgress',
        'step': 'somethingNew',
        'changed_at': stamp,
        'changed_by': 'u-x',
        'changed_by_role': 'auditor',
      }),
    );
    expect(later.event, isNull);
    expect(later.status, ReportStatus.inProgress);
    expect(later.changedByRole, isNull);
  });

  test('what the requestor is told of the work reads from the function\'s '
      'answer (2026-12-22)', () {
    final details = ReportWorkDetails.fromJson({
      'plannedFor': '2026-12-28T01:00:00+00:00',
      'workDone': {
        'description': 'Replaced the ballast.',
        'photoUrls': ['https://photos.test/after.jpg'],
        'submittedAt': stamp,
        'technicianName': 'Marcus Wright',
      },
    });
    expect(details.plannedFor, DateTime.utc(2026, 12, 28, 1));
    expect(details.workDone?.description, 'Replaced the ballast.');
    expect(details.workDone?.photoUrls, ['https://photos.test/after.jpg']);
    expect(details.workDone?.technicianName, 'Marcus Wright');
    expect(details.workDone?.submittedAt.isUtc, isTrue);
    expect(ReportWorkDetails.fromJson(const {}), ReportWorkDetails.none);
  });

  test('every timestamptz column in the migrations is read as a time', () {
    // Table columns and added columns, indented in the migrations;
    // function parameters start with "_" and are not columns.
    final column = RegExp(
      r'(?:^[ \t]+|add column[ \t]+)([a-z][a-z_]*)[ \t]+timestamptz',
      caseSensitive: false,
      multiLine: true,
    );
    final columns = {
      for (final file in Directory('supabase/migrations').listSync())
        if (file is File && file.path.endsWith('.sql'))
          for (final match in column.allMatches(file.readAsStringSync()))
            match.group(1)!,
    };
    expect(columns, containsAll(['created_at', 'rescheduled_to']));
    expect(
      columns.where((name) => !RowRecord.isTimeColumn(name)),
      isEmpty,
      reason: 'add these to RowRecord.isTimeColumn',
    );
  });

  test('every date column in the migrations is read as a day (2026-12-08)', () {
    // As above; plpgsql variables (`picked date := ...`) and return types
    // are not columns.
    final column = RegExp(
      r'(?:^[ \t]+|add column[ \t]+)([a-z][a-z_]*)[ \t]+date\b(?![ \t]*:=)',
      caseSensitive: false,
      multiLine: true,
    );
    final columns = {
      for (final file in Directory('supabase/migrations').listSync())
        if (file is File && file.path.endsWith('.sql'))
          for (final match in column.allMatches(file.readAsStringSync()))
            if (match.group(1)!.toLowerCase() != 'returns') match.group(1)!,
    };
    expect(columns, containsAll(['date_needed', 'day']));
    expect(
      columns.where((name) => !RowRecord.isDateColumn(name)),
      isEmpty,
      reason: 'add these to RowRecord.isDateColumn',
    );
  });

  test('a date needed is read as that calendar day (2026-12-08)', () {
    final fields = RowRecord.fields({
      'id': 'r',
      'date_needed': '2026-12-14',
      'day': '2026-12-25',
    });
    expect(fields['dateNeeded'], DateTime.utc(2026, 12, 14));
    expect(fields['day'], DateTime.utc(2026, 12, 25));
    expect(
      RowRecord.fields({'id': 'r', 'date_needed': null})['dateNeeded'],
      isNull,
    );
  });

  test('a report with a date needed reads (2026-12-08: as text it failed '
      'every list the report was in)', () {
    final report = DamageReport.fromRecord(
      RowRecord.fromRow({
        'id': 'r-3',
        'reporter_id': 'u-1',
        'reporter_name': 'Maria Santos',
        'title': 'Flickering lights',
        'description': 'Room 101.',
        'requestor_category': 'electrical',
        'facility_id': 'f-1',
        'latitude': 6.932216,
        'longitude': 126.253297,
        'photo_urls': ['https://photos.test/1.jpg'],
        'requestor_priority': 'medium',
        'status': 'submitted',
        'dismissed_duplicate_ids': <String>[],
        'submitted_at': stamp,
        'updated_at': stamp,
        'date_needed': '2026-12-14',
      }),
    );
    // The day as filed, whatever the device's time zone.
    expect(report.dateNeeded, DateTime.utc(2026, 12, 14));
  });

  test('a report with no geo-tag has no coordinates', () {
    final fields = RowRecord.fields({
      'id': 'r',
      'latitude': null,
      'longitude': null,
    });
    expect(fields.containsKey('coordinates'), isTrue);
    expect(fields['coordinates'], isNull);
    expect(fields.containsKey('latitude'), isFalse);
  });

  test('a users row reads as the account', () {
    final user = AppUser.fromRecord(
      RowRecord.fromRow({
        'id': 'u-1',
        'full_name': 'Marcus Wright',
        'email': 'tech@test.ph',
        'role': 'maintenancePersonnel',
        'account_status': 'active',
        'department': null,
        'contact_number': null,
        'specialization': 'electrical',
        'availability': 'available',
        'active_task_count': 1,
        'fcm_token': null,
        'created_at': stamp,
        'updated_at': stamp,
      }),
    );
    expect(user.role, UserRole.maintenancePersonnel);
    expect(user.accountStatus, AccountStatus.active);
    expect(user.specialization, DamageCategory.electrical);
    expect(user.activeTaskCount, 1);
  });

  test('work orders, rooms, timelines, ratings, notices and audit entries read too', () {
    final workOrder = WorkOrder.fromRecord(
      RowRecord.fromRow({
        'id': 'w-1',
        'report_ids': ['r-1'],
        'title': 'Flickering lights',
        'description': 'Room 101.',
        'category': 'electrical',
        'priority': 'high',
        'status': 'inProgress',
        'assigned_personnel_ids': ['u-1'],
        'facility_id': 'f-1',
        'facility_name': 'Engineering Building',
        'admin_notes': null,
        'scheduled_for': stamp,
        'started_at': stamp,
        'completed_at': null,
        'created_by': 'u-admin',
        'created_at': stamp,
        'updated_at': stamp,
      }),
    );
    expect(workOrder.status, WorkOrderStatus.inProgress);
    expect(workOrder.scheduledFor, when);

    final facility = Facility.fromRecord(
      RowRecord.fromRow({
        'id': 'f-1',
        'name': 'Engineering Building',
        'building_name': 'Engineering Building',
        'room_identifier': 'Room 101',
        'location_description': null,
        'latitude': 7.1,
        'longitude': 126.5,
        'qr_code': 'FAC-F-1',
        'is_active': true,
        'created_at': stamp,
        'updated_at': stamp,
      }),
    );
    expect(facility.roomIdentifier, 'Room 101');
    expect(facility.qrCode, 'FAC-F-1');

    final change = StatusChange.fromRecord(
      RowRecord.fromRow({
        'id': 'h-1',
        'report_id': 'r-1',
        'status': 'assigned',
        'changed_at': stamp,
        'changed_by': 'u-admin',
        'note': null,
        'personnel_name': 'Marcus Wright',
        'personnel_specialization': 'electrical',
      }),
    );
    expect(change.status, ReportStatus.assigned);
    expect(change.personnelName, 'Marcus Wright');

    final feedback = ServiceFeedback.fromRecord(
      RowRecord.fromRow({
        'id': 'r-1',
        'work_order_id': 'w-1',
        'report_id': 'r-1',
        'submitted_by': 'u-1',
        'response_time_rating': 4,
        'service_quality_rating': 5,
        'overall_satisfaction_rating': 3,
        'comments': null,
        'submitted_at': stamp,
      }),
    );
    expect(feedback.serviceQualityRating, 5);

    final notification = AppNotification.fromRecord(
      RowRecord.fromRow({
        'id': 'n-1',
        'recipient_id': 'u-1',
        'type': 'statusUpdate',
        'title': 'Report approved',
        'body': 'Approved.',
        'related_entity_type': 'damage_reports',
        'related_entity_id': 'r-1',
        'is_read': true,
        'read_at': stamp,
        'created_at': stamp,
      }),
    );
    expect(notification.isRead, isTrue);
    expect(notification.readAt, when);

    final entry = AuditLogEntry.fromRecord(
      RowRecord.fromRow({
        'id': 'au-1',
        'actor_id': 'u-admin',
        'actor_name': 'Ramon Dela Cruz',
        'action': 'assigned',
        'entity_type': 'damage_reports',
        'entity_id': 'r-1',
        'description': 'Assigned to Marcus Wright',
        'changes': {'from': 'approved', 'to': 'assigned'},
        'timestamp': stamp,
      }),
    );
    expect(entry.timestamp, when);
    expect(entry.changes, {'from': 'approved', 'to': 'assigned'});
  });

  test('a settings row reads as its document, stamped with who saved it', () {
    final config = ClassificationRulesConfig.fromRecord(
      RowRecord.fromConfigRow({
        'id': 'classification_rules',
        'data': {
          'keywordsByCategory': {
            'plumbing': ['leak', 'pipe'],
          },
          'caseSensitive': false,
        },
        'updated_by': 'u-admin',
        'updated_at': stamp,
      }),
    );
    expect(config.keywordsByCategory[DamageCategory.plumbing], [
      'leak',
      'pipe',
    ]);
    expect(config.updatedBy, 'u-admin');
    expect(config.updatedAt, when);
  });
}
