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
/// it. Every tool is listed, those not used with 0, so the report also
/// shows what sat on the shelf; then each checkout, oldest first.
abstract final class ToolUsageReport {
  static const String name = 'Tool Usage Report';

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
    final byId = {for (final tool in tools) tool.id: tool};
    String technician(String id) => technicianNames[id] ?? 'A technician';
    String code(String toolId) => byId[toolId]?.toolCode ?? '—';
    bool cameBackPoor(ToolLoan loan) =>
        loan.conditionOnReturn == ItemCondition.poor;

    final usage = <String, _Use>{
      for (final tool in tools) tool.id: _Use(tool.name, tool.toolCode),
    };
    for (final loan in inPeriod) {
      final use = usage.putIfAbsent(
        loan.toolId,
        () => _Use(loan.toolName, code(loan.toolId)),
      );
      use.times++;
      use.technicians.add(technician(loan.borrowedBy));
      use.out += (loan.returnedAt ?? now).difference(loan.borrowedAt);
      if (!loan.isReturned) use.notReturned++;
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
        ReportFigure('Tools used', '$used of ${rows.length}'),
        ReportFigure(
          'Technicians',
          '${{for (final loan in inPeriod) loan.borrowedBy}.length}',
        ),
        ReportFigure(
          'Not yet returned',
          '${inPeriod.where((loan) => !loan.isReturned).length}',
        ),
        ReportFigure(
          'Came back in poor condition',
          '${inPeriod.where(cameBackPoor).length}',
        ),
      ],
      tables: [
        ReportTable(
          title: 'Times each tool was used',
          columns: const [
            ReportColumn('Tool', flex: 2),
            ReportColumn('Code', width: 72),
            ReportColumn('Times used', width: 64, numeric: true),
            ReportColumn('Used by', flex: 2.4),
            ReportColumn('Time out', width: 70, numeric: true),
            ReportColumn('Not yet returned', width: 84, numeric: true),
          ],
          rows: [
            for (final use in rows)
              [
                use.name,
                use.code,
                '${use.times}',
                use.technicians.join(', '),
                use.times == 0 ? '' : reportDuration(use.out),
                use.notReturned == 0 ? '' : '${use.notReturned}',
              ],
          ],
          empty: 'There are no tools yet.',
          note:
              'A use is a checkout GSU confirmed in the period. Time out runs '
              'from the checkout to the return, or to now for a tool still '
              'out.',
        ),
        ReportTable(
          title: 'Checkouts',
          columns: const [
            ReportColumn('Checked out', width: 96),
            ReportColumn('Tool', flex: 2),
            ReportColumn('Code', width: 72),
            ReportColumn('Technician', flex: 1.6),
            ReportColumn('Work order', width: 72),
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
                switch (loan.workOrderId) {
                  final id? => DisplayId.workOrder(id),
                  null => '',
                },
                switch (loan.returnedAt) {
                  final at? => reportMoment.format(at.toLocal()),
                  null => 'Not yet',
                },
                loan.conditionOnReturn?.label ?? '',
              ],
          ],
          empty: 'No tool was checked out in this period.',
        ),
      ],
    );
  }
}

class _Use {
  _Use(this.name, this.code);

  final String name;
  final String code;
  int times = 0;
  int notReturned = 0;
  Duration out = Duration.zero;
  final Set<String> technicians = {};
}
