import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/di/service_providers.dart';
import '../../../../core/enums/work_order_status.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/result.dart';
import '../../../accomplishment/data/models/accomplishment_report.dart';
import '../../../audit/data/models/audit_log_entry.dart';
import '../../../damage_reports/data/models/damage_report.dart';
import '../../../feedback/data/models/service_feedback.dart';
import '../../../inventory/data/models/material_balance.dart';
import '../../data/models/work_order.dart';
import 'work_order_form_data.dart';
import 'work_order_form_pdf.dart';

/// Gathers what GSUhub holds about a report into its Work Order Form
/// (2026-12-09).
final workOrderFormLoaderProvider = Provider<WorkOrderFormLoader>(
  WorkOrderFormLoader.new,
);

class WorkOrderFormLoader {
  const WorkOrderFormLoader(this._ref);

  final Ref _ref;

  /// How long a list's first value is waited for before the form goes on
  /// without it.
  static const Duration _wait = Duration(seconds: 10);

  /// The form for [report]. Fails only when its work order cannot be read;
  /// anything else missing leaves its boxes blank.
  Future<Result<WorkOrderFormData>> load(DamageReport report) async {
    final users = _ref.read(userRepositoryProvider);
    final department = (await users.getById(report.reporterId))
        .fold((user) => user.department, (_) => null);

    final workOrderId = report.workOrderId;
    if (workOrderId == null) {
      return Result.success(
        WorkOrderFormData.of(report: report, department: department),
      );
    }

    final read = await _ref
        .read(workOrderRepositoryProvider)
        .getById(workOrderId);
    final WorkOrder workOrder;
    switch (read) {
      case Success(:final value):
        workOrder = value;
      case Error(:final failure):
        return Result.failure(failure);
    }

    final accomplishments = await _first(
      _ref
          .read(accomplishmentReportRepositoryProvider)
          .watchByWorkOrder(workOrderId),
      const <AccomplishmentReport>[],
    );
    final materials =
        (await _ref
                .read(materialAllocationRepositoryProvider)
                .reconciliation(workOrderId))
            .fold((list) => list, (_) => const <MaterialBalance>[]);
    final feedback =
        (await _ref
                .read(feedbackRepositoryProvider)
                .getByWorkOrder(workOrderId))
            .fold((rating) => rating, (_) => null as ServiceFeedback?);

    final latest = [...accomplishments]
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    final signedOff = workOrder.status == WorkOrderStatus.completed;
    final reviewer = signedOff ? latest.firstOrNull?.reviewedBy : null;

    final names = <String, String>{};
    for (final id in {...workOrder.assignedPersonnelIds, ?reviewer}) {
      if ((await users.getById(id)) case Success(:final value)) {
        names[id] = value.fullName;
      }
    }

    return Result.success(
      WorkOrderFormData.of(
        report: report,
        workOrder: workOrder,
        accomplishments: accomplishments,
        materials: materials,
        feedback: feedback,
        department: department,
        names: names,
        approvalNote: signedOff && latest.isNotEmpty
            ? await _approvalNote(latest.first.id)
            : null,
      ),
    );
  }

  /// The remark left when the accomplishment report was approved, kept in
  /// the audit trail; null without one.
  Future<String?> _approvalNote(String accomplishmentId) async {
    final entries = await _ref
        .read(auditLogRepositoryProvider)
        .getForEntity(
          entityType: 'accomplishment_reports',
          entityId: accomplishmentId,
        );
    final list = entries.fold((list) => list, (_) => const <AuditLogEntry>[]);
    final approvals =
        list.where((entry) => entry.changes?['approved'] == true).toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final note = approvals.firstOrNull?.changes?['note'];
    return note is String ? note : null;
  }

  Future<List<T>> _first<T>(
    Stream<Result<List<T>>> stream,
    List<T> fallback,
  ) async {
    try {
      final result = await stream.first.timeout(_wait);
      final list = result.fold((list) => list, (_) => fallback);
      return list;
    } on Object {
      return fallback;
    }
  }
}

/// The file the form is saved as: `work-order-form-DR-0105.pdf`.
String workOrderFormFileName(DamageReport report) =>
    'work-order-form-${DisplayId.report(report.id)}.pdf';

/// Export work order (2026-12-09): [report] on GSU's Work Order Form as a
/// PDF. A report that is not Completed or Closed asks first, since its
/// form holds only what has been done so far.
Future<void> exportWorkOrderForm(
  BuildContext context,
  WidgetRef ref,
  DamageReport report,
) async {
  if (!workOrderFormIsComplete(report)) {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: AppColors.warning),
        title: const Text('This report is not completed yet'),
        content: Text(
          '${DisplayId.report(report.id)} is ${report.status.title}. Its '
          'Work Order Form will only have what has been done so far; the '
          'rest of the form stays blank. Export it anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('export-work-order-anyway'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Export anyway'),
          ),
        ],
      ),
    );
    if (proceed != true || !context.mounted) return;
  }

  final messenger = ScaffoldMessenger.of(context);
  void say(String text, {bool error = false}) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.error : null,
      ),
    );

  final loaded = await ref.read(workOrderFormLoaderProvider).load(report);
  final WorkOrderFormData data;
  switch (loaded) {
    case Success(:final value):
      data = value;
    case Error(:final failure):
      say(failure.message, error: true);
      return;
  }
  final name = workOrderFormFileName(report);
  final saved = await ref
      .read(fileDownloadServiceProvider)
      .saveBytes(
        fileName: name,
        bytes: await WorkOrderFormPdf.build(data),
        mimeType: 'application/pdf',
      );
  switch (saved) {
    case Success():
      say(
        'Saved the Work Order Form of ${DisplayId.report(report.id)} to $name.',
      );
    case Error(:final failure):
      say(failure.message, error: true);
  }
}
