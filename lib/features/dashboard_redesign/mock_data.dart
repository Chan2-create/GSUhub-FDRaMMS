import 'models.dart';

/// The dashboard redesign's sample data: a plausible morning at the DOrSU
/// General Services Unit. Frontend only: nothing here is read from the
/// database.
abstract final class MockData {
  /// The moment the sample describes.
  static final DateTime now = DateTime(2026, 12, 12, 9, 30);

  static final List<Report> needsAttention = [
    Report(
      id: 'DR-2026-0412',
      title: 'Ceiling leak above the second-floor stairwell',
      category: 'Plumbing',
      location: 'Main Building, Stairwell B',
      filedAt: DateTime(2026, 11, 28, 8, 15),
      status: ReportStatus.inProgress,
      assignee: 'Ramon Diaz',
      attention: AttentionReason.overdue,
    ),
    Report(
      id: 'DR-2026-0418',
      title: 'Tripping breaker in Computer Laboratory 2',
      category: 'Electrical',
      location: 'ICT Building, Room 204',
      filedAt: DateTime(2026, 12, 1, 13, 40),
      status: ReportStatus.inProgress,
      assignee: 'Liza Mercado',
      attention: AttentionReason.overdue,
    ),
    Report(
      id: 'DR-2026-0425',
      title: 'Broken door closer at the library entrance',
      category: 'Carpentry',
      location: 'Library, Main entrance',
      filedAt: DateTime(2026, 12, 3, 9, 5),
      status: ReportStatus.onHold,
      assignee: 'Jun Abellana',
      attention: AttentionReason.stuck,
    ),
    Report(
      id: 'DR-2026-0431',
      title: 'Air conditioner not cooling in the faculty lounge',
      category: 'Air conditioning',
      location: 'Admin Building, Room 108',
      filedAt: DateTime(2026, 12, 4, 10, 22),
      status: ReportStatus.assigned,
      assignee: 'Ana Villanueva',
      attention: AttentionReason.overdue,
    ),
    Report(
      id: 'DR-2026-0437',
      title: "Clogged drain in the women's restroom",
      category: 'Plumbing',
      location: 'Science Building, Ground floor',
      filedAt: DateTime(2026, 12, 6, 15, 48),
      status: ReportStatus.onHold,
      assignee: 'Ramon Diaz',
      attention: AttentionReason.stuck,
    ),
    Report(
      id: 'DR-2026-0446',
      title: 'Flickering lights along the covered walk',
      category: 'Electrical',
      location: 'Covered walk, Gate 1 to Main Building',
      filedAt: DateTime(2026, 12, 10, 7, 50),
      status: ReportStatus.pending,
      attention: AttentionReason.unassigned,
    ),
    Report(
      id: 'DR-2026-0449',
      title: 'Loose railing on the third-floor balcony',
      category: 'Carpentry',
      location: 'Education Building, 3F balcony',
      filedAt: DateTime(2026, 12, 11, 16, 20),
      status: ReportStatus.pending,
      attention: AttentionReason.unassigned,
    ),
  ];

  /// Newest first.
  static final List<Report> recentlyFiled = [
    Report(
      id: 'DR-2026-0452',
      title: 'Cracked window pane in Room 301',
      category: 'Carpentry',
      location: 'Engineering Building, Room 301',
      filedAt: DateTime(2026, 12, 12, 8, 41),
      status: ReportStatus.pending,
    ),
    Report(
      id: 'DR-2026-0451',
      title: 'Water dispenser leaking onto the floor',
      category: 'Plumbing',
      location: 'Canteen',
      filedAt: DateTime(2026, 12, 12, 7, 55),
      status: ReportStatus.pending,
    ),
    needsAttention[6],
    Report(
      id: 'DR-2026-0448',
      title: 'Outlet sparks when the projector is plugged in',
      category: 'Electrical',
      location: 'ICT Building, Room 106',
      filedAt: DateTime(2026, 12, 11, 10, 5),
      status: ReportStatus.inProgress,
      assignee: 'Liza Mercado',
    ),
    Report(
      id: 'DR-2026-0447',
      title: 'Faded lane markings in the parking area',
      category: 'Painting',
      location: 'Parking area, North',
      filedAt: DateTime(2026, 12, 10, 14, 30),
      status: ReportStatus.inProgress,
      assignee: 'Mark Lopez',
    ),
    needsAttention[5],
    Report(
      id: 'DR-2026-0444',
      title: "Busted faucet in the men's restroom",
      category: 'Plumbing',
      location: 'Gymnasium, Ground floor',
      filedAt: DateTime(2026, 12, 9, 11, 12),
      status: ReportStatus.completed,
      assignee: 'Ramon Diaz',
    ),
  ];

  static const List<TeamMember> team = [
    TeamMember(
      name: 'Ramon Diaz',
      role: 'Plumber',
      openTasks: 5,
      availability: Availability.busy,
    ),
    TeamMember(
      name: 'Liza Mercado',
      role: 'Electrician',
      openTasks: 3,
      availability: Availability.available,
    ),
    TeamMember(
      name: 'Ana Villanueva',
      role: 'Air-conditioning technician',
      openTasks: 4,
      availability: Availability.busy,
    ),
    TeamMember(
      name: 'Jun Abellana',
      role: 'Carpenter',
      openTasks: 2,
      availability: Availability.available,
    ),
    TeamMember(
      name: 'Mark Lopez',
      role: 'Painter and general maintenance',
      openTasks: 1,
      availability: Availability.available,
    ),
    TeamMember(
      name: 'Celia Ramos',
      role: 'Electrical supervisor',
      openTasks: 0,
      availability: Availability.offDuty,
    ),
  ];

  /// Newest first.
  static final List<ActivityEvent> activity = [
    ActivityEvent(
      at: DateTime(2026, 12, 12, 9, 12),
      actor: 'Liza Mercado',
      action: 'started work on',
      reportId: 'DR-2026-0448',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 12, 8, 41),
      actor: 'Elena Cruz',
      action: 'filed',
      reportId: 'DR-2026-0452',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 12, 8, 5),
      actor: 'Ramon Diaz',
      action: 'put on hold, waiting for parts,',
      reportId: 'DR-2026-0437',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 11, 17, 30),
      actor: 'Ramon Diaz',
      action: 'completed',
      reportId: 'DR-2026-0444',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 11, 15, 2),
      actor: 'GSU Office',
      action: 'assigned Liza Mercado to',
      reportId: 'DR-2026-0448',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 11, 10, 5),
      actor: 'Joel Santos',
      action: 'filed',
      reportId: 'DR-2026-0448',
    ),
    ActivityEvent(
      at: DateTime(2026, 12, 10, 14, 30),
      actor: 'Mark Lopez',
      action: 'started work on',
      reportId: 'DR-2026-0447',
    ),
  ];

  /// Reports left out of Insights: rejected or duplicates.
  static const int excludedFromInsights = 3;

  static const List<InsightBreakdown> insights = [
    InsightBreakdown(
      tab: 'Status',
      emptyToggleLabel: 'Show empty statuses',
      counts: [
        StatusCount(label: 'Pending', count: 9, tone: Tone.neutral),
        StatusCount(label: 'Assigned', count: 6, tone: Tone.chart3),
        StatusCount(label: 'In progress', count: 11, tone: Tone.accent),
        StatusCount(label: 'On hold', count: 3, tone: Tone.stuck),
        StatusCount(label: 'Overdue', count: 0, tone: Tone.overdue),
        StatusCount(label: 'Completed', count: 19, tone: Tone.available),
        StatusCount(label: 'Returned for details', count: 0, tone: Tone.chart5),
      ],
    ),
    InsightBreakdown(
      tab: 'Category',
      emptyToggleLabel: 'Show empty categories',
      counts: [
        StatusCount(label: 'Electrical', count: 14, tone: Tone.chart1),
        StatusCount(label: 'Plumbing', count: 12, tone: Tone.chart2),
        StatusCount(label: 'Carpentry', count: 9, tone: Tone.chart3),
        StatusCount(label: 'Air conditioning', count: 8, tone: Tone.chart4),
        StatusCount(label: 'Painting', count: 5, tone: Tone.chart5),
        StatusCount(label: 'Grounds', count: 0, tone: Tone.neutral),
      ],
    ),
    InsightBreakdown(
      tab: 'Building',
      emptyToggleLabel: 'Show empty buildings',
      counts: [
        StatusCount(label: 'Main Building', count: 13, tone: Tone.chart1),
        StatusCount(label: 'ICT Building', count: 10, tone: Tone.chart2),
        StatusCount(label: 'Science Building', count: 8, tone: Tone.chart3),
        StatusCount(label: 'Education Building', count: 7, tone: Tone.chart4),
        StatusCount(label: 'Other buildings', count: 10, tone: Tone.chart5),
        StatusCount(label: 'Gymnasium', count: 0, tone: Tone.neutral),
      ],
    ),
  ];
}
