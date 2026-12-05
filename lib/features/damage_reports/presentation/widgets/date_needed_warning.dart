import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/result.dart';
import '../../../../core/widgets/feedback_states.dart';
import '../report_providers.dart';

/// A warning, not a block (2026-12-05): the date GSU is choosing is later
/// than the requestor said they need the repair by. GSU decides; the
/// requestor's date is a request.
class DateNeededWarning extends StatelessWidget {
  const DateNeededWarning({
    required this.dateNeeded,
    required this.chosen,
    super.key,
  });

  final DateTime? dateNeeded;
  final DateTime? chosen;

  static bool isLate(DateTime? needed, DateTime? chosen) =>
      needed != null &&
      chosen != null &&
      DateUtils.dateOnly(chosen.toLocal()).isAfter(DateUtils.dateOnly(needed));

  @override
  Widget build(BuildContext context) {
    final needed = dateNeeded;
    if (!isLate(needed, chosen)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: InlineNotice(
        key: const ValueKey('date-needed-warning'),
        tone: NoticeTone.warning,
        icon: Icons.event_busy_rounded,
        message:
            'Later than the requestor needs it: they asked for it by '
            '${DateFormat('EEE, MMM d, y').format(needed!)}.',
      ),
    );
  }
}

/// [DateNeededWarning] for a work order: the earliest date needed among
/// its reports.
class WorkOrderDateNeededWarning extends ConsumerWidget {
  const WorkOrderDateNeededWarning({
    required this.reportIds,
    required this.chosen,
    super.key,
  });

  final List<String> reportIds;
  final DateTime? chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    DateTime? earliest;
    for (final id in reportIds) {
      if (ref.watch(reportByIdProvider(id))
          case AsyncData(value: Success(:final value))
          when value.dateNeeded != null) {
        final needed = value.dateNeeded!;
        if (earliest == null || needed.isBefore(earliest)) earliest = needed;
      }
    }
    return DateNeededWarning(dateNeeded: earliest, chosen: chosen);
  }
}
