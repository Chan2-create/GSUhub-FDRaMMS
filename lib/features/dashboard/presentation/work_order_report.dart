import '../../../core/constants/damage_categories.dart';
import '../../../core/constants/service_groups.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/utils/display_id.dart';
import '../../reports/domain/printable_report.dart';
import '../../reports/presentation/report_words.dart';
import '../../work_orders/data/models/work_order.dart';
import 'dashboard_period.dart';

/// The work order report of a period (2026-12-11): what GSU raised and
/// finished in it. Since 2026-12-13 it is read in the report window (the
/// dashboard's Export Report) and exported from there, any period from a
/// day to a year or custom days.
///
/// A work order belongs to the period when it was open at any time in it:
/// raised in it, or carried over, raised before and not yet finished when
/// the period began (the GSU Administrator, 2026-12-14: a November job
/// still pending was missing from December). So the raised and the carried
/// over together are the completed and the not yet completed together.
///
/// A period that has ended is reported as it stood when it ended, so a
/// month's report reads the same whenever it is printed.
///
/// [group] narrows it to one of GSU's services: "how many aircon repairs
/// did you do this month?"
class WorkOrderReport {
  WorkOrderReport._({
    required this.period,
    required this.generatedAt,
    required this.group,
    required this.workOrders,
    required this.statuses,
    required this.raised,
    required this.completed,
    required this.overdue,
    required this.averageDaysToComplete,
    required this.personnelNames,
    required this.requestorNames,
  });

  /// The report of [period] at [now], from every work order there is.
  /// [requestorNames]: who filed each damage report, by the report's id.
  factory WorkOrderReport.of({
    required DashboardPeriod period,
    required List<WorkOrder> workOrders,
    required DateTime now,
    ServiceGroup? group,
    Map<String, String> personnelNames = const {},
    Map<String, String> requestorNames = const {},
  }) {
    final start = period.startOf(now);
    final end = period.endOf(now);
    // As the period ended, or as of now while it runs.
    final ended = end.isBefore(now);
    final asOf = ended ? end : now;

    bool inPeriod(DateTime? moment) =>
        moment != null && period.includes(moment, now);

    /// Open at any time in the period. One completed with no recorded time
    /// counts only where it was raised.
    bool belongs(WorkOrder w) {
      if (inPeriod(w.createdAt)) return true;
      if (!w.createdAt.isBefore(start)) return false;
      if (w.status != WorkOrderStatus.completed) return true;
      return w.completedAt != null && !w.completedAt!.isBefore(start);
    }

    /// Where [w] stood at [asOf], as far as its record tells: finished
    /// since, it was in progress or not yet started.
    WorkOrderStatus statusOf(WorkOrder w) {
      if (!ended) return w.status;
      bool by(DateTime? moment) => moment != null && moment.isBefore(end);
      if (w.status == WorkOrderStatus.completed) {
        if (w.completedAt == null || by(w.completedAt)) return w.status;
        return by(w.startedAt)
            ? WorkOrderStatus.inProgress
            : WorkOrderStatus.pending;
      }
      return w.startedAt != null && !by(w.startedAt)
          ? WorkOrderStatus.pending
          : w.status;
    }

    final rows =
        workOrders
            .where(
              (w) =>
                  belongs(w) &&
                  (group == null || group.categories.contains(w.category)),
            )
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final statuses = {for (final w in rows) w.id: statusOf(w)};

    final days = [
      for (final w in rows)
        if (statuses[w.id] == WorkOrderStatus.completed &&
            w.completedAt != null)
          w.completedAt!.difference(w.createdAt).inMinutes /
              Duration.minutesPerDay,
    ];

    return WorkOrderReport._(
      period: period,
      generatedAt: now,
      group: group,
      workOrders: rows,
      statuses: statuses,
      raised: rows.where((w) => inPeriod(w.createdAt)).length,
      completed: statuses.values
          .where((status) => status == WorkOrderStatus.completed)
          .length,
      overdue: rows.where((w) => w.isOverdueAt(asOf)).length,
      averageDaysToComplete: days.isEmpty
          ? null
          : days.reduce((a, b) => a + b) / days.length,
      personnelNames: personnelNames,
      requestorNames: requestorNames,
    );
  }

  final DashboardPeriod period;
  final DateTime generatedAt;

  /// The service it is narrowed to; null for all of them.
  final ServiceGroup? group;

  /// The period's work orders, oldest first.
  final List<WorkOrder> workOrders;

  /// Each one's status by its id: as the period ended, or now while it
  /// runs.
  final Map<String, WorkOrderStatus> statuses;

  /// Raised in the period.
  final int raised;

  /// Raised before the period and not yet finished when it began.
  int get carriedOver => workOrders.length - raised;

  /// Completed by the end of the period.
  final int completed;

  /// The rest of them.
  int get notCompleted => workOrders.length - completed;

  /// Past their target date and unfinished as the period ended (or now,
  /// while it runs).
  final int overdue;

  /// From raised to completed, for those completed in the period; null
  /// when none were.
  final double? averageDaysToComplete;

  final Map<String, String> personnelNames;
  final Map<String, String> requestorNames;

  /// The categories the report covers, in GSU's order of services.
  List<DamageCategory> get categories =>
      group?.categories ??
      [for (final group in ServiceGroup.values) ...group.categories];

  /// How many of the report's work orders stood at [status], in
  /// [category] when one is given.
  int count(WorkOrderStatus status, [DamageCategory? category]) => workOrders
      .where(
        (w) =>
            statuses[w.id] == status &&
            (category == null || w.category == category),
      )
      .length;

  /// How many of the report's work orders are in [category].
  int countIn(DamageCategory category) =>
      workOrders.where((w) => w.category == category).length;

  /// "Weekly Work Order Report"; a custom range's, "Work Order Report".
  String get title => reportTitle(period, 'Work Order Report');

  /// "Dec 7 – 13, 2026", "December 2026", "2026"; a day by its date; with
  /// the service after it when narrowed to one.
  String get periodLabel =>
      [reportPeriodLabel(period, generatedAt), ?group?.label].join(' · ');

  /// `gsuhub-work-orders-monthly-2026-12-01.pdf`: the service when there is
  /// one, the kind of period and the day it starts.
  String get fileName => reportFileName(
    ['work-orders', ?group?.slug].join('-'),
    period,
    generatedAt,
  );

  /// The report as the report window shows it and the PDF prints it: the
  /// figures, the work orders by status and by service, each category's
  /// own counts, then every work order, oldest first.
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
        ReportFigure('Carried over from earlier', '$carriedOver'),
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
            (status.title, '${count(status)}'),
        ]),
        if (group == null)
          ReportBreakdown('By service', [
            for (final group in ServiceGroup.values)
              (
                group.label,
                '${[for (final c in group.categories) countIn(c)].reduce((a, b) => a + b)}',
              ),
          ]),
      ],
      tables: [
        // One category has nothing to be compared with: its counts are
        // the ones above.
        if (categories.length > 1)
          ReportTable(
            title: 'By category',
            counted: false,
            columns: [
              const ReportColumn('Category', flex: 2),
              const ReportColumn('Work orders', width: 70, numeric: true),
              for (final status in WorkOrderStatus.values)
                ReportColumn(status.title, width: 66, numeric: true),
            ],
            rows: [
              for (final category in categories)
                [
                  category.label,
                  '${countIn(category)}',
                  for (final status in WorkOrderStatus.values)
                    '${count(status, category)}',
                ],
            ],
            empty: '',
          ),
        ReportTable(
          title: 'Work orders',
          columns: const [
            ReportColumn('WO No.', width: 102),
            ReportColumn('Title', flex: 2.2),
            ReportColumn('Category', flex: 1.1),
            ReportColumn('Priority', width: 44),
            ReportColumn('Location', flex: 1.3),
            ReportColumn('Requested by', flex: 1.3),
            ReportColumn('Assigned to', flex: 1.3),
            ReportColumn('Status', width: 56),
            // Wide enough for "Nov 24," on one line.
            ReportColumn('Raised', width: 60),
            ReportColumn('Target', width: 60),
            ReportColumn('Completed', width: 60),
          ],
          rows: [
            for (final w in workOrders)
              [
                DisplayId.workOrder(w.id),
                w.title,
                w.category.label,
                w.priority.title,
                w.facilityName ?? '',
                requestors(w),
                assignees(w),
                statuses[w.id]!.title,
                day(w.createdAt),
                day(w.scheduledFor),
                statuses[w.id] == WorkOrderStatus.completed
                    ? day(w.completedAt)
                    : '',
              ],
          ],
          empty: 'No work order was open in this period.',
          note:
              'Carried over: raised before the period and not yet finished '
              'when it began.'
              '${generatedAt.isAfter(period.endOf(generatedAt)) ? ' Each is shown as it stood when the period ended.' : ''}',
        ),
      ],
    );
  }

  /// Who filed the damage reports behind a work order, each once; empty
  /// when that is not known.
  String requestors(WorkOrder workOrder) =>
      {for (final id in workOrder.reportIds) ?requestorNames[id]}.join(', ');

  /// Who a work order is assigned to, by name; "Unassigned" without one.
  String assignees(WorkOrder workOrder) =>
      workOrder.assignedPersonnelIds.isEmpty
      ? 'Unassigned'
      : workOrder.assignedPersonnelIds
            .map((id) => personnelNames[id] ?? id)
            .join(', ');
}
