import 'package:flutter/foundation.dart';

/// What a colour on the dashboard stands for; [DashboardColors.tone]
/// gives the colour itself.
enum Tone {
  accent,
  overdue,
  stuck,
  available,
  neutral,
  chart1,
  chart2,
  chart3,
  chart4,
  chart5,
}

/// Where a damage report stands.
enum ReportStatus {
  pending(Tone.neutral),
  assigned(Tone.accent),
  inProgress(Tone.accent),
  onHold(Tone.stuck),
  completed(Tone.available);

  const ReportStatus(this.tone);

  final Tone tone;
}

/// Why a report needs the GSU's attention.
enum AttentionReason {
  overdue(Tone.overdue),
  stuck(Tone.stuck),
  unassigned(Tone.neutral);

  const AttentionReason(this.tone);

  final Tone tone;
}

/// Whether a member of the maintenance team can take work.
enum Availability {
  available(Tone.available),
  busy(Tone.stuck),
  offDuty(Tone.neutral);

  const Availability(this.tone);

  final Tone tone;
}

/// A facility damage report.
@immutable
class Report {
  const Report({
    required this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.filedAt,
    required this.status,
    this.assignee,
    this.attention,
  });

  /// Its reference number, such as DR-2026-0042.
  final String id;
  final String title;
  final String category;
  final String location;
  final DateTime filedAt;
  final ReportStatus status;

  /// Who it is assigned to; null while unassigned.
  final String? assignee;

  /// Why it needs attention; null when it needs none.
  final AttentionReason? attention;

  /// Whole days since it was filed.
  int ageInDays(DateTime now) => now.difference(filedAt).inDays;
}

/// A member of the maintenance team.
@immutable
class TeamMember {
  const TeamMember({
    required this.name,
    required this.role,
    required this.openTasks,
    required this.availability,
  });

  final String name;
  final String role;
  final int openTasks;
  final Availability availability;

  /// The first letters of the first and last names.
  String get initials => initialsOf(name);
}

/// Something that happened to a report.
@immutable
class ActivityEvent {
  const ActivityEvent({
    required this.at,
    required this.actor,
    required this.action,
    required this.reportId,
  });

  final DateTime at;
  final String actor;

  /// What the actor did, as a phrase: "completed", "was assigned".
  final String action;
  final String reportId;
}

/// One slice of a breakdown in Insights.
@immutable
class StatusCount {
  const StatusCount({
    required this.label,
    required this.count,
    required this.tone,
  });

  final String label;
  final int count;
  final Tone tone;
}

/// One of the breakdowns Insights can show.
@immutable
class InsightBreakdown {
  const InsightBreakdown({
    required this.tab,
    required this.emptyToggleLabel,
    required this.counts,
  });

  /// Its tab's label.
  final String tab;

  /// The label of the switch that shows its empty rows.
  final String emptyToggleLabel;
  final List<StatusCount> counts;

  int get total => counts.fold(0, (sum, c) => sum + c.count);
}

/// Initials of a name: "Ramon Diaz" → "RD"; none for no one.
String initialsOf(String? name) {
  if (name == null) return '';
  final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '';
  final last = parts.length > 1 ? parts.last[0] : '';
  return '${parts.first[0]}$last'.toUpperCase();
}
