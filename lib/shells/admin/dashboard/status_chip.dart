import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/theme/dashboard_tokens.dart';

/// "UNDER REVIEW" → "Under review": the status's name in sentence case.
/// The data's own label stays as it is; only how it is drawn changes.
String statusName(ReportStatus status) {
  final label = status.label;
  return label[0] + label.substring(1).toLowerCase();
}

/// What a status says, as a tone: amber while it waits on an
/// administrator's next move (to review, to assign, to sign off), navy
/// while someone is on it — the review included — green when done, a
/// neutral when it is over, red when refused. The console's one colour
/// table (2026-12-05): each tone means the same on every page.
DashTone statusTone(ReportStatus status) => switch (status) {
  ReportStatus.submitted ||
  ReportStatus.approved ||
  ReportStatus.onHold ||
  ReportStatus.forReview => DashTone.waiting,
  ReportStatus.underReview ||
  ReportStatus.assigned ||
  ReportStatus.inProgress => DashTone.active,
  ReportStatus.completed => DashTone.done,
  ReportStatus.closed ||
  ReportStatus.merged ||
  ReportStatus.archived => DashTone.ended,
  ReportStatus.rejected => DashTone.danger,
};

/// The console dashboard's one status chip (2026-12-04): a 24px pill, a
/// dot, the status in sentence case. The words say the status; the tone
/// only groups it. Other screens keep the shared `StatusChip`.
class DashboardStatusChip extends StatelessWidget {
  const DashboardStatusChip(this.status, {super.key});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) =>
      ToneChip(label: statusName(status), tone: statusTone(status));
}

/// A pill in one of the five tones, with its dot: a status, or a queue
/// item's "3 days late".
class ToneChip extends StatelessWidget {
  const ToneChip({required this.label, required this.tone, super.key});

  final String label;
  final DashTone tone;

  @override
  Widget build(BuildContext context) => Container(
    height: DashMetrics.chipHeight,
    padding: const EdgeInsets.symmetric(horizontal: DashMetrics.chipPadding),
    decoration: BoxDecoration(
      color: DashColors.toneFill(tone),
      borderRadius: BorderRadius.circular(DashMetrics.chipHeight / 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: DashMetrics.statusDot - 2,
          height: DashMetrics.statusDot - 2,
          decoration: BoxDecoration(
            color: DashColors.toneDot(tone),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: DashText.meta.copyWith(color: DashColors.toneInk(tone)),
          ),
        ),
      ],
    ),
  );
}

/// The console dashboard's one priority mark (2026-12-04): a dot in the
/// level's colour and its name, the same colours as the priority chart.
///
/// A level an administrator confirmed has a solid dot; one the reporter
/// asked for and nobody confirmed yet has the same hue, lighter, ringed,
/// and says "unconfirmed", so it is never told by the colour alone.
class PriorityIndicator extends StatelessWidget {
  const PriorityIndicator({
    required this.level,
    this.confirmed = true,
    super.key,
  });

  final PriorityLevel level;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final hue = DashColors.priority(level);
    return Semantics(
      label:
          'Priority ${level.title.toLowerCase()}'
          '${confirmed ? '' : ', not yet confirmed'}',
      excludeSemantics: true,
      child: Tooltip(
        message: confirmed
            ? '${level.title} priority, confirmed'
            : '${level.title} priority, as the reporter asked; not yet '
                  'confirmed by an administrator',
        waitDuration: const Duration(milliseconds: 500),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: DashMetrics.statusDot,
              height: DashMetrics.statusDot,
              decoration: BoxDecoration(
                color: confirmed ? hue : DashColors.priorityTint(level),
                shape: BoxShape.circle,
                border: confirmed ? null : Border.all(color: hue, width: 1.5),
              ),
            ),
            const SizedBox(width: DashMetrics.controlGap),
            Text(
              level.title,
              maxLines: 1,
              softWrap: false,
              style: DashText.body.copyWith(fontWeight: FontWeight.w500),
            ),
            if (!confirmed) ...[
              const SizedBox(width: DashMetrics.headerGap + 2),
              Flexible(
                child: Text(
                  'unconfirmed',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
