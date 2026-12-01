import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../../core/utils/result.dart';
import '../../classification/data/models/stuck_report_limits.dart';
import '../../settings/presentation/holiday_providers.dart';
import '../../work_orders/data/models/work_order.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import '../data/models/damage_report.dart';
import '../domain/stuck_reports.dart';
import 'report_providers.dart';

/// The stuck-report limits saved in Settings, live (2026-12-01).
final stuckLimitsStreamProvider = StreamProvider<Result<StuckReportLimits>>(
  (ref) => ref.watch(configRepositoryProvider).watchStuckReportLimits(),
);

/// The limits in force: the saved ones, or the defaults while they load
/// or before the migration that stores them has run.
final stuckLimitsProvider = Provider<StuckReportLimits>(
  (ref) => switch (ref.watch(stuckLimitsStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => StuckReportLimits.defaults,
  },
);

/// Every stuck report, by id, and why (2026-12-01): the Damage Reports
/// table's "Stuck" badge, its Stuck filter and the dashboard's count.
final stuckReportsProvider = Provider<Map<String, StuckReport>>((ref) {
  final reports = switch (ref.watch(reportsStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => const <DamageReport>[],
  };
  final workOrders = {
    for (final workOrder in switch (ref.watch(workOrdersStreamProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <WorkOrder>[],
    })
      workOrder.id: workOrder,
  };
  final holidays = switch (ref.watch(holidaysProvider)) {
    AsyncData(value: Success(:final value)) => {
      for (final holiday in value) holiday.day,
    },
    _ => const <DateTime>{},
  };
  final limits = ref.watch(stuckLimitsProvider);
  final now = clock.now();
  return {
    for (final report in reports)
      report.id: ?stuckReportOf(
        report,
        workOrder: workOrders[report.workOrderId],
        limits: limits,
        holidays: holidays,
        now: now,
      ),
  };
});
