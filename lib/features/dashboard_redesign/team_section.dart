import 'package:flutter/material.dart';

import 'app_table.dart';
import 'app_theme.dart';
import 'dashboard_strings.dart';
import 'dashboard_widgets.dart';
import 'models.dart';

/// The maintenance team: who they are, what they do, how much is on their
/// plate, and whether they can take more.
class TeamSection extends StatelessWidget {
  const TeamSection({required this.members, this.onOpen, super.key});

  final List<TeamMember> members;

  /// Opens a member; null leaves the rows still.
  final ValueChanged<TeamMember>? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return DashboardSection(
      title: DashboardStrings.teamTitle,
      child: AppTable(
        emptyText: DashboardStrings.teamEmpty,
        columns: const [
          AppTableColumn(label: DashboardStrings.columnMember, flex: 4),
          AppTableColumn(label: DashboardStrings.columnRole, flex: 3),
          AppTableColumn(
            label: DashboardStrings.columnOpen,
            width: 40,
            align: CellAlign.end,
          ),
          AppTableColumn(label: DashboardStrings.columnAvailability, width: 80),
        ],
        rows: [
          for (final member in members)
            AppTableRow(
              onTap: open == null ? null : () => open(member),
              cells: [
                PersonCell(
                  name: member.name,
                  initials: member.initials,
                  emptyLabel: DashboardStrings.unassigned,
                ),
                CellText(member.role, muted: true),
                CellText('${member.openTasks}', numeric: true, maxLines: 1),
                StatusText(
                  label: DashboardStrings.availability(member.availability),
                  tone: member.availability.tone,
                ),
              ],
              compactTitle: PersonCell(
                name: member.name,
                initials: member.initials,
                emptyLabel: DashboardStrings.unassigned,
              ),
              compactMeta: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: DashboardMetrics.avatar + 8,
                ),
                child: _MemberMeta(member: member),
              ),
            ),
        ],
      ),
    );
  }
}

/// A member's second line on a narrow screen: availability, load, role.
class _MemberMeta extends StatelessWidget {
  const _MemberMeta({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) => CompactMeta(
    status: StatusText(
      label: DashboardStrings.availability(member.availability),
      tone: member.availability.tone,
    ),
    parts: [DashboardStrings.openTasks(member.openTasks), member.role],
  );
}
