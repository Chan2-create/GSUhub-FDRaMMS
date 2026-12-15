import '../../../core/enums/item_condition.dart';
import '../../../core/utils/display_id.dart';
import '../../dashboard/presentation/dashboard_period.dart';
import '../../tools/data/models/tool.dart';
import '../../tools/data/models/tool_loan.dart';
import '../domain/printable_report.dart';
import 'report_words.dart';

/// The tool usage report of a period (2026-12-13, the GSU Administrator's
/// feedback: "Monthly tool usage": pick the month, View, and see how many
/// times each tool was used).
///
/// A use is a checkout GSU confirmed in the period: a loan that began in
/// it. Every tool is listed, those not borrowed with 0, so the report also
/// shows what sat on the shelf, with when each last went out; then the
/// tools not yet returned, whenever they went out (the administrator,
/// 2026-12-14), longest out first; then each checkout, oldest first.
///
/// A period that has ended is reported as it stood when it ended.
abstract final class ToolUsageReport {
  static const String name = 'Tool Usage Report';

  /// [loans]: those that began in the period, those still out at its end,
  /// and the ones before them, which say when a tool last went out.
  static PrintableReport of({
    required DashboardPeriod period,
    required List<ToolLoan> loans,
    required List<Tool> tools,
    required DateTime now,
    Map<String, String> technicianNames = const {},
  }) {
    final inPeriod =
        loans.where((loan) => period.includes(loan.borrowedAt, now)).toList()
          ..sort((a, b) => a.borrowedAt.compareTo(b.borrowedAt));
    final end = period.endOf(now);
    final ended = end.isBefore(now);
    final asOf = ended ? end : now;
    bool isOut(ToolLoan loan) =>
        loan.returnedAt == null || (ended && !loan.returnedAt!.isBefore(end));
    final out = [
      for (final loan in loans)
        if (loan.borrowedAt.isBefore(end) && isOut(loan)) loan,
    ]..sort((a, b) => a.borrowedAt.compareTo(b.borrowedAt));
    final lastOut = <String, DateTime>{};
    for (final loan in loans) {
      final last = lastOut[loan.toolId];
      if (loan.borrowedAt.isBefore(end) &&
          (last == null || loan.borrowedAt.isAfter(last))) {
        lastOut[loan.toolId] = loan.borrowedAt;
      }
    }
    final byId = {for (final tool in tools) tool.id: tool};
    String technician(String id) => technicianNames[id] ?? 'A technician';
    String code(String toolId) => byId[toolId]?.toolCode ?? '—';
    String workOrder(ToolLoan loan) => switch (loan.workOrderId) {
      final id? => DisplayId.workOrder(id),
      null => '',
    };

    final usage = <String, _Use>{
      for (final tool in tools)
        tool.id: _Use(tool.id, tool.name, tool.toolCode),
    };
    for (final loan in inPeriod) {
      final use = usage.putIfAbsent(
        loan.toolId,
        () => _Use(loan.toolId, loan.toolName, code(loan.toolId)),
      );
      use.times++;
      use.technicians.add(technician(loan.borrowedBy));
      use.out += (isOut(loan) ? asOf : loan.returnedAt!).difference(
        loan.borrowedAt,
      );
    }
    final rows = usage.values.toList()
      ..sort((a, b) {
        final byTimes = b.times.compareTo(a.times);
        return byTimes != 0 ? byTimes : a.name.compareTo(b.name);
      });

    final used = rows.where((use) => use.times > 0).length;
    return PrintableReport(
      title: reportTitle(period, name),
      periodLabel: reportPeriodLabel(period, now),
      generatedAt: now,
      fileName: reportFileName('tool-usage', period, now),
      figures: [
        ReportFigure('Times borrowed', '${inPeriod.length}'),
        ReportFigure('Tools borrowed', '$used of ${rows.length}'),
        ReportFigure(
          'Technicians',
          '${{for (final loan in inPeriod) loan.borrowedBy}.length}',
        ),
        ReportFigure('Not yet returned', '${out.length}'),
        ReportFigure(
          'Came back broken',
          '${inPeriod.where((loan) => !isOut(loan) && loan.conditionOnReturn == ItemCondition.broken).length}',
        ),
      ],
      tables: [
        ReportTable(
          title: 'Times each tool was borrowed',
          columns: const [
            ReportColumn('Tool', flex: 2),
            ReportColumn('Code', width: 72),
            ReportColumn('Times borrowed', width: 78, numeric: true),
            ReportColumn('Last time out', width: 84),
            ReportColumn('Borrowed by', flex: 2.4),
            ReportColumn('Total time out', width: 74, numeric: true),
          ],
          rows: [
            for (final use in rows)
              [
                use.name,
                use.code,
                '${use.times}',
                switch (lastOut[use.id]) {
                  final at? => reportDay.format(at.toLocal()),
                  null => 'Never',
                },
                use.technicians.join(', '),
                use.times == 0 ? '' : reportDuration(use.out),
              ],
          ],
          empty: 'There are no tools yet.',
          note:
              'Times borrowed counts the checkouts GSU confirmed in the '
              'period; the total time out runs from each to its return, or '
              'to ${ended ? 'the end of the period' : 'now'} for a tool '
              'still out. Last time out may be before the period.',
        ),
        ReportTable(
          title: 'Not yet returned',
          columns: const [
            ReportColumn('Tool', flex: 2),
            ReportColumn('Code', width: 72),
            ReportColumn('With', flex: 1.6),
            ReportColumn('Work order', width: 102),
            ReportColumn('Out since', width: 96),
            ReportColumn('Time out', width: 66, numeric: true),
            ReportColumn('Due back', width: 84),
          ],
          rows: [
            for (final loan in out)
              [
                loan.toolName,
                code(loan.toolId),
                technician(loan.borrowedBy),
                workOrder(loan),
                reportMoment.format(loan.borrowedAt.toLocal()),
                reportDuration(asOf.difference(loan.borrowedAt)),
                switch (loan.expectedReturnAt) {
                  final at? => reportDay.format(at.toLocal()),
                  null => '',
                },
              ],
          ],
          empty: ended
              ? 'Every tool had been returned when the period ended.'
              : 'Every tool has been returned.',
        ),
        ReportTable(
          title: 'Checkouts',
          columns: const [
            ReportColumn('Checked out', width: 96),
            ReportColumn('Tool', flex: 2),
            ReportColumn('Code', width: 72),
            ReportColumn('Technician', flex: 1.6),
            ReportColumn('Work order', width: 102),
            ReportColumn('Returned', width: 96),
            ReportColumn('Condition back', width: 76),
          ],
          rows: [
            for (final loan in inPeriod)
              [
                reportMoment.format(loan.borrowedAt.toLocal()),
                loan.toolName,
                code(loan.toolId),
                technician(loan.borrowedBy),
                workOrder(loan),
                isOut(loan)
                    ? 'Not yet'
                    : reportMoment.format(loan.returnedAt!.toLocal()),
                isOut(loan) ? '' : loan.conditionOnReturn?.label ?? '',
              ],
          ],
          empty: 'No tool was checked out in this period.',
        ),
      ],
    );
  }
}

class _Use {
  _Use(this.id, this.name, this.code);

  final String id;
  final String name;
  final String code;
  int times = 0;
  Duration out = Duration.zero;
  final Set<String> technicians = {};
}
