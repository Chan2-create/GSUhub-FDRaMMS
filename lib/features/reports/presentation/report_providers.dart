import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/service_groups.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../damage_reports/presentation/report_providers.dart';
import '../../dashboard/presentation/dashboard_period.dart';
import '../../dashboard/presentation/work_order_report.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../tools/data/models/tool_loan.dart';
import '../../tools/presentation/tool_providers.dart';
import '../../user_management/data/models/app_user.dart';
import '../../user_management/presentation/personnel_providers.dart';
import '../../work_orders/presentation/work_order_providers.dart';
import '../domain/printable_report.dart';
import 'materials_usage_report.dart';
import 'tool_usage_report.dart';

/// A report the report window offers: its name and glyph on the window's
/// tabs, and the report of a period.
class ReportKind {
  const ReportKind({
    required this.label,
    required this.icon,
    required this.of,
    this.ranges = DashboardRange.values,
    this.groups = const [],
  });

  /// "Tool usage".
  final String label;

  /// One of [ShellIcons].
  final String icon;

  /// The periods it can be read for; Monthly is always one of them.
  final List<DashboardRange> ranges;

  /// The services it can be narrowed to, All before them; none for a
  /// report that is not about services.
  final List<ServiceGroup> groups;

  /// The report of a period, narrowed to one of [groups] or not.
  final FutureProvider<Result<PrintableReport>> Function(
    DashboardPeriod period,
    ServiceGroup? group,
  )
  of;
}

/// The work orders open at any time in the period, of every service or
/// one (the GSU Administrator, 2026-12-14): the dashboard's Export Report.
final workOrderReportKind = ReportKind(
  label: 'Work orders',
  icon: ShellIcons.filePdf,
  groups: ServiceGroup.values,
  of: (period, group) =>
      workOrderReportProvider((period: period, group: group)),
);

/// Inventory's two (2026-12-13): materials, then tools.
final materialsUsageReportKind = ReportKind(
  label: 'Materials usage',
  icon: ShellIcons.inventory,
  of: (period, _) => materialsUsageReportProvider(period),
);

/// A day, a week, a month or chosen days; no Quarterly or Yearly (Chris,
/// 2026-12-13).
final toolUsageReportKind = ReportKind(
  label: 'Tool usage',
  icon: ShellIcons.tool,
  of: (period, _) => toolUsageReportProvider(period),
  ranges: const [
    DashboardRange.daily,
    DashboardRange.weekly,
    DashboardRange.monthly,
    DashboardRange.custom,
  ],
);

/// Gives up on a feed that never answers, so the window can say so and
/// offer Try again instead of loading forever.
const Duration _patience = Duration(seconds: 20);

final workOrderReportProvider = FutureProvider.autoDispose
    .family<
      Result<PrintableReport>,
      ({DashboardPeriod period, ServiceGroup? group})
    >((ref, asked) async {
      final workOrders = ref.watch(workOrdersStreamProvider.future);
      final personnel = ref.watch(personnelStreamProvider.future);
      final reports = ref.watch(reportsStreamProvider.future);
      final now = dashboardNow();
      final list = await workOrders.timeout(_patience);
      // Without the names the report still shows, with ids for assignees.
      final names = _names(await personnel.timeout(_patience));
      final requestors = (await reports.timeout(_patience)).fold(
        (reports) => {
          for (final report in reports) report.id: report.reporterName,
        },
        (_) => const <String, String>{},
      );
      return list.map(
        (list) => WorkOrderReport.of(
          period: asked.period,
          group: asked.group,
          workOrders: list,
          now: now,
          personnelNames: names,
          requestorNames: requestors,
        ).printable,
      );
    });

final toolUsageReportProvider = FutureProvider.autoDispose
    .family<Result<PrintableReport>, DashboardPeriod>((ref, period) async {
      final now = dashboardNow();
      final tools = ref.watch(allToolsProvider.future);
      final personnel = ref.watch(personnelStreamProvider.future);
      final end = period.endOf(now);
      final repository = ref.read(toolRepositoryProvider);
      // Those of the period, those still out at its end whenever they
      // began, and the latest before it, for when each tool last went out.
      final queries = Future.wait([
        repository.getLoansBetween(period.startOf(now), end),
        repository.getLoansOutAt(end),
        repository.getLoansBefore(end),
      ]);
      final toolList = await tools.timeout(_patience);
      final loanLists = await queries.timeout(_patience);
      final names = _names(await personnel.timeout(_patience));
      final byId = <String, ToolLoan>{};
      for (final list in loanLists) {
        if (list case Error(:final failure)) return Result.failure(failure);
        for (final loan in list.fold((l) => l, (_) => const <ToolLoan>[])) {
          byId[loan.id] = loan;
        }
      }
      return switch (toolList) {
        Success(value: final tools) => Result.success(
          ToolUsageReport.of(
            period: period,
            loans: byId.values.toList(),
            tools: tools,
            now: now,
            technicianNames: names,
          ),
        ),
        Error(:final failure) => Result.failure(failure),
      };
    });

final materialsUsageReportProvider = FutureProvider.autoDispose
    .family<Result<PrintableReport>, DashboardPeriod>((ref, period) async {
      final now = dashboardNow();
      final start = period.startOf(now);
      final end = period.endOf(now);
      final items = ref.watch(inventoryItemsProvider.future);
      final movements = ref
          .read(inventoryRepositoryProvider)
          .getTransactionsBetween(start, end);
      final requests = ref
          .read(materialRequestRepositoryProvider)
          .getBetween(start, end);
      final itemList = await items.timeout(_patience);
      final movementList = await movements.timeout(_patience);
      final requestList = await requests.timeout(_patience);
      return switch ((itemList, movementList, requestList)) {
        (
          Success(value: final items),
          Success(value: final movements),
          Success(value: final requests),
        ) =>
          Result.success(
            MaterialsUsageReport.of(
              period: period,
              movements: movements,
              items: items,
              requests: requests,
              now: now,
            ),
          ),
        (Error(:final failure), _, _) ||
        (_, Error(:final failure), _) ||
        (_, _, Error(:final failure)) => Result.failure(failure),
      };
    });

/// Technicians' names by id; none when they could not be read, and the
/// report says "A technician" in their place.
Map<String, String> _names(Result<List<AppUser>> people) => {
  for (final AppUser person in people.fold(
    (list) => list,
    (_) => const <AppUser>[],
  ))
    person.id: person.fullName,
};
