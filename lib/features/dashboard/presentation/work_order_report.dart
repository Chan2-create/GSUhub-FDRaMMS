import '../../../core/constants/damage_categories.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/display_id.dart';
import '../../reports/domain/printable_report.dart';
import '../../reports/presentation/report_words.dart';
import '../../work_orders/data/models/work_order.dart';
import 'dashboard_period.dart';

/// The work order report of a period (2026-12-11): what GSU raised and
/// finished in it. Since 2026-12-13 it is read in the report window
/// (View report) and printed from there, any period from a day to a year
/// or custom days; before, Export report printed a week, month or year.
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

  /// "Weekly Work Order Report"; a custom range's, "Work Order Report".
  String get title => reportTitle(period, 'Work Order Report');

  /// "Dec 7 – 13, 2026", "December 2026", "2026"; a day by its date.
  String get periodLabel => reportPeriodLabel(period, generatedAt);

  /// `gsuhub-work-orders-monthly-2026-12-01.pdf`: the kind of period and
  /// the day it starts.
  String get fileName => reportFileName('work-orders', period, generatedAt);

  /// The report as the report window shows it and the PDF prints it: the
  /// figures, the work orders by status and by category, then every work
  /// order of the period, oldest first.
  PrintableReport get printable {
    final average = averageDaysToComplete;
    String day(DateTime? moment) =>
        moment == null ? '' : reportDay.format(moment.toLocal());
    return PrintableReport(
      title: title,
      periodLabel: periodLabel,
      generatedAt: generatedAt,
      fileName: fileName,
      figures: [
        ReportFigure('Raised', '$raised'),
        ReportFigure('Completed', '$completed'),
        ReportFigure('Not yet completed', '$notCompleted'),
        ReportFigure('Overdue', '$overdue'),
        ReportFigure(
          'Average days to complete',
          average == null ? '–' : average.toStringAsFixed(1),
        ),
      ],
      breakdowns: [
        ReportBreakdown('By status', [
          for (final status in WorkOrderStatus.values)
            (status.title, '${byStatus[status] ?? 0}'),
        ]),
        ReportBreakdown('By category', [
          for (final entry in byCategory.entries)
            (entry.key.label, '${entry.value}'),
        ]),
      ],
      tables: [
        ReportTable(
          title: 'Work orders',
          columns: const [
            ReportColumn('WO No.', width: 52),
            ReportColumn('Title', flex: 2.4),
            ReportColumn('Category', flex: 1.1),
            ReportColumn('Priority', width: 48),
            ReportColumn('Location', flex: 1.4),
            ReportColumn('Assigned to', flex: 1.4),
            ReportColumn('Status', width: 58),
            ReportColumn('Raised', width: 58),
            ReportColumn('Target', width: 58),
            ReportColumn('Completed', width: 58),
          ],
          rows: [
            for (final w in workOrders)
              [
                DisplayId.workOrder(w.id),
                w.title,
                w.category.label,
                w.priority.title,
                w.facilityName ?? '',
                assignees(w),
                w.status.title,
                day(w.createdAt),
                day(w.scheduledFor),
                day(w.completedAt),
              ],
          ],
          empty: 'No work order was raised or completed in this period.',
        ),
      ],
    );
  }

  /// Who a work order is assigned to, by name; "Unassigned" without one.
  String assignees(WorkOrder workOrder) =>
      workOrder.assignedPersonnelIds.isEmpty
      ? 'Unassigned'
      : workOrder.assignedPersonnelIds
            .map((id) => personnelNames[id] ?? id)
            .join(', ');

  static Map<K, int> _countBy<K>(
    List<WorkOrder> rows,
    K Function(WorkOrder) key,
  ) {
    final counts = <K, int>{};
    for (final row in rows) {
      counts.update(key(row), (n) => n + 1, ifAbsent: () => 1);
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final entry in sorted) entry.key: entry.value};
  }
}
