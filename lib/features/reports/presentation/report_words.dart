import 'package:intl/intl.dart';

import '../../dashboard/presentation/dashboard_period.dart';

/// "Monthly Tool Usage Report"; a custom range's is "Tool Usage Report".
String reportTitle(DashboardPeriod period, String name) =>
    period.range == DashboardRange.custom
    ? name
    : '${period.range.label} $name';

/// The period as a printed report names it: the day itself, not "Today",
/// so the paper still says which day it was.
String reportPeriodLabel(DashboardPeriod period, DateTime now) =>
    period.range == DashboardRange.daily
    ? DateFormat('EEE, MMM d, y').format(period.startOf(now))
    : period.describe(now);

/// `gsuhub-tool-usage-monthly-2026-12-01.pdf`: what, the kind of period,
/// and the day it starts.
String reportFileName(String slug, DashboardPeriod period, DateTime now) =>
    'gsuhub-$slug-${period.range.name}-'
    '${DateFormat('yyyy-MM-dd').format(period.startOf(now))}.pdf';

/// "45 min", "6.5 h", "3.2 days".
String reportDuration(Duration duration) {
  final minutes = duration.inMinutes;
  if (minutes < 60) return '$minutes min';
  final hours = minutes / 60;
  if (hours < 48) return '${_one(hours)} h';
  return '${_one(hours / 24)} days';
}

String _one(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

final DateFormat reportDay = DateFormat('MMM d, y');
final DateFormat reportMoment = DateFormat('MMM d, y h:mm a');
