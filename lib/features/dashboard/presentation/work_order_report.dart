import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/errors/failures.dart';
import '../../../core/utils/result.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import 'dashboard_period.dart';
import 'work_order_report_pdf.dart';

/// The periods the dashboard's Export report offers (2026-12-11, the GSU
/// Administrator's request): a week, a month, a year.
const List<DashboardRange> workOrderReportRanges = [
  DashboardRange.weekly,
  DashboardRange.monthly,
  DashboardRange.yearly,
];

/// The period a report of [range] covers: the one the dashboard shows when
/// it shows that kind, so a month stepped back to is the month reported;
/// otherwise the current week, month or year.
DashboardPeriod workOrderReportPeriod(
  DashboardRange range,
  DashboardPeriod shown,
) => shown.range == range ? shown : DashboardPeriod(range);

/// The work order report of a period (2026-12-11): what GSU raised and
/// finished in it, as the PDF shows it.
///
/// A work order belongs to the period when it was raised in it or
/// completed in it, so a month's report also shows the jobs finished that
/// month that were raised before it.
class WorkOrderReport {
  WorkOrderReport._({
    required this.period,
    required this.generatedAt,
    required this.workOrders,
    required this.raised,
    required this.completed,
    required this.notCompleted,
    required this.overdue,
    required this.averageDaysToComplete,
    required this.byStatus,
    required this.byCategory,
    required this.personnelNames,
  });

  /// The report of [period] at [now], from every work order there is.
  factory WorkOrderReport.of({
    required DashboardPeriod period,
    required List<WorkOrder> workOrders,
    required DateTime now,
    Map<String, String> personnelNames = const {},
  }) {
    bool inPeriod(DateTime? moment) =>
        moment != null && period.includes(moment, now);

    final rows =
        workOrders
            .where((w) => inPeriod(w.createdAt) || inPeriod(w.completedAt))
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final finished = rows
        .where(
          (w) =>
              w.status == WorkOrderStatus.completed && inPeriod(w.completedAt),
        )
        .toList();
    final days = [
      for (final w in finished)
        w.completedAt!.difference(w.createdAt).inMinutes /
            Duration.minutesPerDay,
    ];

    // Overdue as the period ended, or as of now while it runs.
    final end = period.endOf(now);
    final asOf = end.isBefore(now) ? end : now;

    return WorkOrderReport._(
      period: period,
      generatedAt: now,
      workOrders: rows,
      raised: rows.where((w) => inPeriod(w.createdAt)).length,
      completed: finished.length,
      notCompleted: rows
          .where((w) => w.status != WorkOrderStatus.completed)
          .length,
      overdue: rows.where((w) => w.isOverdueAt(asOf)).length,
      averageDaysToComplete: days.isEmpty
          ? null
          : days.reduce((a, b) => a + b) / days.length,
      byStatus: {
        for (final status in WorkOrderStatus.values)
          status: rows.where((w) => w.status == status).length,
      },
      byCategory: _countBy(rows, (w) => w.category),
      personnelNames: personnelNames,
    );
  }

  final DashboardPeriod period;
  final DateTime generatedAt;

  /// The period's work orders, oldest first.
  final List<WorkOrder> workOrders;

  /// Raised in the period.
  final int raised;

  /// Completed in the period, and still completed.
  final int completed;

  /// Of the period's work orders, those not completed now.
  final int notCompleted;

  /// Past their target date and unfinished as the period ended (or now,
  /// while it runs).
  final int overdue;

  /// From raised to completed, for those completed in the period; null
  /// when none were.
  final double? averageDaysToComplete;

  /// The period's work orders by their status now, every status listed.
  final Map<WorkOrderStatus, int> byStatus;

  /// The period's work orders by category, most first.
  final Map<DamageCategory, int> byCategory;

  final Map<String, String> personnelNames;

  /// "Weekly Work Order Report".
  String get title => '${period.range.label} Work Order Report';

  /// "Dec 7 – 13, 2026", "December 2026", "2026".
  String get periodLabel => period.describe(generatedAt);

  /// `gsuhub-work-orders-monthly-2026-12-01.pdf`: the kind of period and
  /// the day it starts.
  String get fileName =>
      'gsuhub-work-orders-${period.range.name}-'
      '${DateFormat('yyyy-MM-dd').format(period.startOf(generatedAt))}.pdf';

  /// Who a work order is assigned to, by name; "Unassigned" without one.
  String assignees(WorkOrder workOrder) =>
      workOrder.assignedPersonnelIds.isEmpty
      ? 'Unassigned'
      : workOrder.assignedPersonnelIds
            .map((id) => personnelNames[id] ?? id)
            .join(', ');

  static Map<K, int> _countBy<K>(List<WorkOrder> rows, K Function(WorkOrder) key) {
    final counts = <K, int>{};
    for (final row in rows) {
      counts.update(key(row), (n) => n + 1, ifAbsent: () => 1);
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final entry in sorted) entry.key: entry.value};
  }
}

/// Makes the report and shows it as a PDF in a new tab.
class WorkOrderReportController {
  const WorkOrderReportController(this._ref);

  final Ref _ref;

  /// The report of [period], opened in a new tab; downloaded when the
  /// browser blocks the tab. Says what happened in a snack bar.
  Future<void> open(BuildContext context, DashboardPeriod period) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text, {bool error = false}) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.error : null,
        ),
      );

    final List<WorkOrder> workOrders;
    switch (await _latest(workOrdersStreamProvider)) {
      case Success(:final value):
        workOrders = value;
      case Error(:final failure):
        say(failure.message, error: true);
        return;
    }
    // Without the names the report still opens, with ids for assignees.
    final personnel = await _latest(personnelStreamProvider);

    final report = WorkOrderReport.of(
      period: period,
      workOrders: workOrders,
      now: dashboardNow(),
      personnelNames: {
        for (final AppUser person in personnel.fold(
          (list) => list,
          (_) => const <AppUser>[],
        ))
          person.id: person.fullName,
      },
    );

    final opened = await _ref
        .read(fileDownloadServiceProvider)
        .openBytes(
          fileName: report.fileName,
          bytes: await WorkOrderReportPdf.build(report),
          mimeType: 'application/pdf',
        );
    switch (opened) {
      case Success(value: true):
        say('Opened the ${report.title.toLowerCase()} in a new tab.');
      case Success(value: false):
        say(
          'The browser blocked the new tab, so the report was saved as '
          '${report.fileName}.',
        );
      case Error(:final failure):
        say(failure.message, error: true);
    }
  }

  /// The feed's current value, waiting for its first one if nothing on
  /// screen has needed it yet; listened to while waiting, since Riverpod
  /// pauses a stream nobody listens to.
  Future<Result<T>> _latest<T>(StreamProvider<Result<T>> provider) async {
    if (_ref.read(provider) case AsyncData(:final value)) return value;
    final subscription = _ref.listen(provider, (_, _) {});
    try {
      return await _ref
          .read(provider.future)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      return const Result.failure(
        UnknownFailure('The work orders took too long to load. Try again.'),
      );
    } on Object {
      return const Result.failure(
        UnknownFailure('The work orders could not be loaded for the report.'),
      );
    } finally {
      subscription.close();
    }
  }
}

final workOrderReportControllerProvider = Provider(
  WorkOrderReportController.new,
);
