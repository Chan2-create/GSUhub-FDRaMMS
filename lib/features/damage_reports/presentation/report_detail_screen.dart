import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/constants/table_names.dart';
import '../../../core/enums/audit_action.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/display_id.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/back_link.dart';
import '../../../core/widgets/confirm_delete_dialog.dart';
import '../../../core/widgets/photo_thumbnail.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../../core/widgets/status_chip.dart';
import '../../audit/data/models/audit_log_entry.dart';
import '../../audit/presentation/audit_words.dart';
import '../../classification/domain/duplicate_detector.dart';
import '../../classification/presentation/possible_duplicates_card.dart';
import '../../classification/presentation/report_assessment_panel.dart';
import '../../feedback/presentation/rating_controller.dart';
import '../../feedback/presentation/widgets/rating_summary.dart';
import '../../work_orders/presentation/widgets/repair_progress_cards.dart';
import '../../work_orders/presentation/work_order_detail_controller.dart';
import '../../work_orders/presentation/work_order_form/work_order_form_export.dart';
import '../data/models/damage_report.dart';
import 'my_reports/widgets/report_pills.dart' show roomOf;
import 'report_providers.dart';
import 'report_review_controller.dart';
import 'widgets/reject_dialog.dart';
import 'widgets/report_archive.dart';
import 'widgets/report_assignment_section.dart';
import 'widgets/report_detail_parts.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// The space between the page's cards.
const double _gap = 20 * _px;

/// One damage report in full.
///
/// No Figma frame exists for this view — the design file has the table but
/// not the record behind it — so it is composed from the components 2.A
/// established rather than invented from scratch.
///
/// Read-only apart from the review decisions: the status moves (2.B), and
/// the damage type, priority criteria and official priority, with any
/// possible duplicates (Objectives 4.A–4.C).
///
/// **2026-11-26** (the adviser's consultation): a report is handled from
/// start to finish here. Pending → Start review (Under Review) → confirm
/// the type and official priority → Approve or Reject → assign personnel
/// of its trade, or reschedule, on this page → Assigned → In Progress →
/// Completed. Task Assignment and Work Orders stay, for reassigning and
/// following the work later, and are no longer a required step.
///
/// **2026-12-05** (the command-center redesign): the Dashboard's cards,
/// and larger type than the console's tables — this page is read, not
/// scanned. The report leads in one card: its id, status and priority,
/// its title, where and who, and where the review stands with what can be
/// done next. Presentation only.
class ReportDetailScreen extends ConsumerWidget {
  const ReportDetailScreen({required this.reportId, super.key, this.section});

  final String reportId;

  /// "assignment" opens the page scrolled to its assignment section
  /// (2026-12-01): the reports table's "Assign or schedule".
  final String? section;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DetailFormTheme(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: AsyncValueView<DamageReport>(
        value: ref.watch(reportByIdProvider(reportId)),
        onRetry: () => ref.invalidate(reportByIdProvider(reportId)),
        data: (report) => _Detail(report: report, section: section),
      ),
    ),
  );
}

/// Scrolls its child into view once, when first laid out.
class _ScrollIntoView extends StatefulWidget {
  const _ScrollIntoView({required this.child});

  final Widget child;

  @override
  State<_ScrollIntoView> createState() => _ScrollIntoViewState();
}

class _ScrollIntoViewState extends State<_ScrollIntoView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Detail extends StatefulWidget {
  const _Detail({required this.report, this.section});

  final DamageReport report;
  final String? section;

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  /// The review panel and the assignment section, which the hero's
  /// buttons scroll to (2026-12-10).
  final _reviewAnchor = GlobalKey(debugLabel: 'review');
  final _assignmentAnchor = GlobalKey(debugLabel: 'assignment');

  DamageReport get report => widget.report;
  String? get section => widget.section;

  /// Scrolls to [anchor] once it is laid out: right after an approval the
  /// assignment section is not built yet.
  void _goTo(GlobalKey anchor) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = anchor.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, y · h:mm a');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BackLink(
          label: 'Work Order Reports',
          path: RoutePaths.adminReports,
        ),
        const SizedBox(height: 12),
        _Hero(
          report: report,
          dateFormat: dateFormat,
          onReview: () => _goTo(_reviewAnchor),
          onAssign: () => _goTo(_assignmentAnchor),
        ),
        // Approved: the assignment comes next, right here.
        if (report.awaitsAssignment) ...[
          const SizedBox(height: _gap),
          KeyedSubtree(
            key: _assignmentAnchor,
            child: section == 'assignment'
                ? _ScrollIntoView(
                    child: ReportAssignmentSection(report: report),
                  )
                : ReportAssignmentSection(report: report),
          ),
        ] else if (report.workOrderId case final workOrderId?) ...[
          const SizedBox(height: _gap),
          _AssignedNotice(report: report, workOrderId: workOrderId),
          // What the technician found, and any hold (2026-12-05).
          ReportWorkOrderDiagnosisCard(workOrderId: workOrderId),
        ],
        // Is it fixed? The requestor's answer, and rework (2026-12-05).
        if (RequestorConfirmationCard.appliesTo(report)) ...[
          const SizedBox(height: _gap),
          RequestorConfirmationCard(report: report),
        ],
        // The requestor's rating, once given (2026-12-22): the history
        // said only "Rated the service".
        _RatingCard(reportId: report.id),
        const SizedBox(height: _gap),
        LayoutBuilder(
          builder: (context, constraints) {
            final main = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DetailCard(
                  title: 'Description',
                  icon: Icons.notes_outlined,
                  child: Text(report.description, style: DetailText.body),
                ),
                const SizedBox(height: _gap),
                _PhotoEvidence(report: report),
                // The manuscript has the administrator weigh the score
                // "together with the report description, photo evidence,
                // facility or location details" (§3.4), so the review sits
                // below them.
                // The type and priority are confirmed once the review has
                // started (2026-11-26); until then the page says how.
                if (report.canBeAssessed &&
                    report.status != ReportStatus.submitted) ...[
                  const SizedBox(height: _gap),
                  ReportAssessmentPanel(
                    key: _reviewAnchor,
                    report: report,
                    onApproved: () => _goTo(_assignmentAnchor),
                  ),
                ] else if (report.canBeAssessed) ...[
                  const SizedBox(height: _gap),
                  const _StartReviewNote(),
                ],
                const SizedBox(height: _gap),
                _HistoryCard(reportId: report.id, report: report),
              ],
            );
            final side = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Narrow and folded (2026-11-26): a count that opens to
                // the list, and nothing at all when there is none. It
                // leaves its own gap below when it shows.
                if (report.duplicateOf != null ||
                    DuplicateDetector.isFlaggable(report))
                  PossibleDuplicatesCard(report: report, gapBelow: _gap),
                _ClassificationCard(report: report),
                const SizedBox(height: _gap),
                _LocationCard(report: report),
                const SizedBox(height: _gap),
                _ReporterCard(report: report, dateFormat: dateFormat),
              ],
            );

            if (constraints.maxWidth >= 1000) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: main),
                  const SizedBox(width: _gap),
                  Expanded(child: side),
                ],
              );
            }
            // Stacked on a narrower window. The columns are not wrapped in
            // Expanded here: the page scrolls, so a Column has no height
            // to share out.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                main,
                const SizedBox(height: _gap),
                side,
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The report at a glance, in one card: its id, status and priority, its
/// title, where and who, and — under a rule — where the review stands
/// and the moves it allows from here.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.report,
    required this.dateFormat,
    required this.onReview,
    required this.onAssign,
  });

  final DamageReport report;
  final DateFormat dateFormat;

  /// Scrolls to the review panel, and to the assignment section.
  final VoidCallback onReview;
  final VoidCallback onAssign;

  @override
  Widget build(BuildContext context) {
    final steps = _ReviewSteps.currentOf(report) != null;
    final actions = _ReviewActions.anyFor(report);
    final facility = report.facilityName;
    // The room only: the form saves "Science Building, BIOLOGY LAB", and
    // the building is already first (2026-12-19).
    final place = roomOf(report);
    final pad = Breakpoints.isCompact(context) ? 20 * _px : 28 * _px;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
        border: Border.all(color: DashColors.outline),
        boxShadow: DashShadows.rest,
      ),
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 10,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _IdPill(DisplayId.report(report.id)),
                    StatusChip.report(report.status),
                    PriorityChip(
                      level: report.effectivePriority,
                      confirmed: report.isPriorityConfirmed,
                    ),
                  ],
                ),
                _ExportWorkOrder(report: report),
              ],
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(report.title, style: DetailText.title),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 28,
              runSpacing: 10,
              children: [
                _Meta(
                  icon: Icons.apartment_outlined,
                  text: [facility ?? 'No facility named', ?place].join(' · '),
                ),
                _Meta(
                  icon: Icons.person_outline,
                  text: 'Reported by ${report.reporterName}',
                ),
                _Meta(
                  icon: Icons.schedule_outlined,
                  text:
                      'Submitted '
                      '${dateFormat.format(report.submittedAt.toLocal())}',
                ),
              ],
            ),
            if (steps || actions) ...[
              Padding(
                padding: EdgeInsets.symmetric(vertical: pad - 4),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: DashColors.divider,
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final review = _ReviewSteps(report: report);
                  final moves = _ReviewActions(
                    report: report,
                    onReview: onReview,
                    onAssign: onAssign,
                  );
                  if (steps && actions && constraints.maxWidth >= 1000) {
                    return Row(
                      children: [
                        Expanded(flex: 3, child: review),
                        const SizedBox(width: 32),
                        Flexible(
                          flex: 2,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: moves,
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (steps) review,
                      if (steps && actions) const SizedBox(height: 24),
                      if (actions) moves,
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Export work order (2026-12-09): the report on GSU's Work Order Form,
/// on every status; one not yet completed asks first.
class _ExportWorkOrder extends ConsumerStatefulWidget {
  const _ExportWorkOrder({required this.report});

  final DamageReport report;

  @override
  ConsumerState<_ExportWorkOrder> createState() => _ExportWorkOrderState();
}

class _ExportWorkOrderState extends ConsumerState<_ExportWorkOrder> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    await exportWorkOrderForm(context, ref, widget.report);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: "This report on GSU's Work Order Form, as a PDF",
    waitDuration: const Duration(milliseconds: 500),
    child: OutlinedButton.icon(
      key: const ValueKey('export-work-order'),
      onPressed: _busy ? null : _export,
      icon: _busy
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.picture_as_pdf_outlined, size: 18),
      label: const Text('Export work order'),
    ),
  );
}

/// The report's id, in a quiet pill: #DR-K3MPQ9.
class _IdPill extends StatelessWidget {
  const _IdPill(this.id);

  final String id;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: DashColors.track,
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
    ),
    child: Text(
      id,
      style: DetailText.mono.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

/// One fact under the title: a glyph and its words.
class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: Icon(icon, size: 18 * _px, color: AppColors.textSecondary),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          text,
          style: DetailText.note.copyWith(color: AppColors.textPrimary),
        ),
      ),
    ],
  );
}

/// What can be done at each of the three steps (2026-12-10): Start
/// review; then Back, Check type and priority (approving is the review
/// panel's Confirm and approve) and Reject; then Back and Assign or
/// schedule. Archive at every step.
///
/// Only the moves the lifecycle allows from here are offered, so the
/// buttons match what the repository would accept. The repository still
/// checks — this is the convenience, not the guard.
class _ReviewActions extends ConsumerStatefulWidget {
  const _ReviewActions({
    required this.report,
    required this.onReview,
    required this.onAssign,
  });

  final DamageReport report;
  final VoidCallback onReview;
  final VoidCallback onAssign;

  static const Key backKey = ValueKey('review-step-back');

  /// Whether any move is offered for [report]. Always, since 2026-12-09:
  /// Archive is offered at every status, and says why when a report is not
  /// finished yet.
  static bool anyFor(DamageReport report) => true;

  @override
  ConsumerState<_ReviewActions> createState() => _ReviewActionsState();
}

class _ReviewActionsState extends ConsumerState<_ReviewActions> {
  /// The move being made, while the database is being asked: its button
  /// shows it, and none of them can be pressed again until it answers.
  ReportStatus? _moving;

  bool get _busy => _moving != null;

  /// Makes a move and says how it went: [done] once the database has
  /// confirmed it, or why not, with a way to try again. By then the page
  /// already shows what the database holds.
  Future<void> _run(
    ReportStatus to,
    Future<Result<void>> Function() action, {
    required String done,
  }) async {
    // One move at a time, whatever the buttons looked like when pressed.
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _moving = to);
    final result = await action();
    if (mounted) setState(() => _moving = null);

    result.fold(
      (_) => messenger.showSnackBar(SnackBar(content: Text(done))),
      (failure) => messenger.showSnackBar(
        SnackBar(
          content: Text(failure.message),
          backgroundColor: AppColors.error,
          action: SnackBarAction(
            label: 'Try again',
            textColor: AppColors.textOnDark,
            onPressed: () {
              if (mounted) unawaited(_run(to, action, done: done));
            },
          ),
        ),
      ),
    );
  }

  /// [label], or a spinner while that move is being made.
  Widget _label(ReportStatus to, String label) => _moving == to
      ? const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label);

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final controller = ref.read(reportReviewControllerProvider);
    final status = report.status;

    final actions = <Widget>[
      // Step 2 or 3: one step back, if the administrator changed their mind.
      if (status == ReportStatus.underReview || report.awaitsAssignment)
        OutlinedButton.icon(
          key: _ReviewActions.backKey,
          onPressed: _busy ? null : _stepBack,
          icon: const Icon(Icons.chevron_left_rounded, size: 20),
          label: Text(
            status == ReportStatus.underReview
                ? 'Back to step 1'
                : 'Back to step 2',
          ),
        ),
      if (status == ReportStatus.submitted)
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run(
                  ReportStatus.underReview,
                  () => controller.startReview(report.id),
                  done:
                      'Review started: the report is Under Review. Check '
                      'its type and priority below, then Confirm and '
                      'approve.',
                ),
          child: _label(ReportStatus.underReview, 'Start review'),
        ),
      // Approving is the review panel's Confirm and approve, with the type
      // and priority it shows; this takes the administrator there.
      if (status == ReportStatus.underReview)
        FilledButton.icon(
          key: const ValueKey('go-to-review'),
          onPressed: widget.onReview,
          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
          label: const Text('Check type and priority'),
        ),
      if (report.awaitsAssignment)
        FilledButton.icon(
          key: const ValueKey('go-to-assignment'),
          onPressed: widget.onAssign,
          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
          label: const Text('Assign or schedule'),
        ),
      if (status.canTransitionTo(ReportStatus.rejected))
        OutlinedButton(
          onPressed: _busy ? null : _promptReject,
          child: _label(ReportStatus.rejected, 'Reject'),
        ),
      // Reports are archived, never deleted (2026-11-08). Offered at every
      // status (2026-12-09): one not yet finished says why it can't be
      // archived yet, and what to do first.
      OutlinedButton.icon(
        onPressed: _busy
            ? null
            : () => confirmReportArchive(context, report, onReportPage: true),
        icon: Icon(
          report.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
          size: 18,
        ),
        label: Text(report.isArchived ? 'Unarchive' : 'Archive'),
      ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    return Wrap(spacing: 12, runSpacing: 12, children: actions);
  }

  /// Step 2 back to Pending, or step 3 back to Under Review, once asked.
  Future<void> _stepBack() async {
    final report = widget.report;
    final controller = ref.read(reportReviewControllerProvider);
    final undoApproval = report.status == ReportStatus.approved;
    await showConfirmDeleteDialog(
      context: context,
      destructive: false,
      title: undoApproval ? 'Undo the approval?' : 'Move back to Pending?',
      message: undoApproval
          ? 'The report goes back to Under Review so you can change its type '
                'or priority, then Confirm and approve again. What you saved '
                'stays. The reporter is told it is being reviewed again.'
          : 'The report goes back to Pending, as if the review had not '
                'started. What you saved in the review stays. The reporter is '
                'not notified.',
      confirmLabel: undoApproval ? 'Undo approval' : 'Move back',
      busyLabel: 'Moving back…',
      doneMessage: undoApproval
          ? 'Approval undone: the report is Under Review again.'
          : 'The report is Pending again.',
      onConfirm: () => undoApproval
          ? controller.undoApproval(report.id)
          : controller.backToPending(report.id),
    );
  }

  Future<void> _promptReject() async {
    final reason = await showRejectDialog(context);
    if (reason == null || !mounted) return;
    await _run(
      ReportStatus.rejected,
      () => ref
          .read(reportReviewControllerProvider)
          .reject(widget.report.id, reason),
      done: 'Report rejected.',
    );
  }
}

/// Where the report is on the way from Pending to Assigned (2026-11-26),
/// so the next step on this page is plain: three numbered steps joined by
/// a line, done ones ticked in green, the current one in navy. Four until
/// 2026-12-10, when confirming the type and priority and approving became
/// one step.
class _ReviewSteps extends StatelessWidget {
  const _ReviewSteps({required this.report});

  final DamageReport report;

  static const _steps = [
    'Start review',
    'Confirm and approve',
    'Assign or schedule',
  ];

  /// The step to do now, 0–2; 3 once assigned; null for a report that
  /// left this way (rejected, merged, archived).
  static int? currentOf(DamageReport report) {
    final status = report.status;
    if (report.workOrderId != null ||
        status.index >= ReportStatus.assigned.index &&
            status.index <= ReportStatus.closed.index) {
      return _steps.length;
    }
    return switch (status) {
      ReportStatus.submitted => 0,
      ReportStatus.underReview => 1,
      ReportStatus.approved => 2,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final current = currentOf(report);
    if (current == null) return const SizedBox.shrink();
    return Semantics(
      label: current >= _steps.length
          ? 'Review done: the report is assigned'
          : 'Step ${current + 1} of ${_steps.length}: ${_steps[current]}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _StepState stateOf(int index) => index < current
                ? _StepState.done
                : index == current
                ? _StepState.current
                : _StepState.next;

            // A column of steps on a narrow window: four side by side
            // left each name a word wide.
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, step) in _steps.indexed)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: index == _steps.length - 1 ? 0 : 14,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StepMark(number: index + 1, state: stateOf(index)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StepName(
                              number: index + 1,
                              label: step,
                              state: stateOf(index),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, step) in _steps.indexed)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StepMark(number: index + 1, state: stateOf(index)),
                            if (index < _steps.length - 1)
                              Expanded(
                                child: Container(
                                  height: 2,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: index < current
                                        ? DashColors.toneDot(DashTone.done)
                                        : DashColors.divider,
                                    borderRadius: BorderRadius.circular(1),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _StepName(
                            number: index + 1,
                            label: step,
                            state: stateOf(index),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

enum _StepState { done, current, next }

/// A step's circle: a tick once done, its number otherwise.
class _StepMark extends StatelessWidget {
  const _StepMark({required this.number, required this.state});

  final int number;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    const size = 32 * _px;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          _StepState.done => DashColors.toneFill(DashTone.done),
          _StepState.current => AppColors.primaryFill,
          _StepState.next => DashColors.surface,
        },
        border: state == _StepState.next
            ? Border.all(color: DashColors.outline, width: 1.5)
            : null,
        boxShadow: state == _StepState.current
            ? [
                BoxShadow(
                  color: AppColors.primaryFill.withValues(alpha: 0.22),
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      child: state == _StepState.done
          ? Icon(
              Icons.check_rounded,
              size: 18 * _px,
              color: DashColors.toneInk(DashTone.done),
            )
          : Text(
              '$number',
              style: DetailText.note.copyWith(
                fontWeight: FontWeight.w700,
                height: 1,
                color: state == _StepState.current
                    ? AppColors.textOnDark
                    : AppColors.textSecondary,
              ),
            ),
    );
  }
}

/// "STEP 2", the step's name, and whether it is done or now: one text, so
/// the name is never mistaken for the button of the same words.
class _StepName extends StatelessWidget {
  const _StepName({
    required this.number,
    required this.label,
    required this.state,
  });

  final int number;
  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: 'STEP $number\n',
          style: DetailText.label.copyWith(
            fontSize: 12 * _px,
            color: state == _StepState.current
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
        ),
        TextSpan(
          text: label,
          style: DetailText.value.copyWith(
            fontSize: 16 * _px,
            fontWeight: state == _StepState.current
                ? FontWeight.w700
                : FontWeight.w500,
            color: state == _StepState.next
                ? AppColors.textSecondary
                : AppColors.textPrimary,
          ),
        ),
        if (state != _StepState.next)
          TextSpan(
            text: state == _StepState.done ? '\nDone' : '\nNow',
            style: DetailText.meta.copyWith(
              fontWeight: FontWeight.w600,
              color: state == _StepState.done
                  ? DashColors.toneInk(DashTone.done)
                  : AppColors.primary,
            ),
          ),
      ],
    ),
  );
}

/// In place of the review panel on a report not yet under review.
class _StartReviewNote extends StatelessWidget {
  const _StartReviewNote();

  @override
  Widget build(BuildContext context) => const DetailCard(
    title: 'Classification and priority review',
    icon: Icons.fact_check_outlined,
    child: DetailNotice(
      icon: Icons.info_outline,
      child: Text(
        'Press Start review to check the classification and confirm or '
        'change the official priority here.',
      ),
    ),
  );
}

/// [workOrderId]'s number once its row is read, WOF-GEN-2026-1001; null
/// until then. Named before that read, a work order just raised showed a
/// made-up number (#WO-KHY34J) until 2026-12-19.
String? _workOrderNumber(WidgetRef ref, String workOrderId) =>
    switch (ref.watch(workOrderDetailProvider(workOrderId))) {
      AsyncData(value: Success()) => DisplayId.workOrder(workOrderId),
      _ => null,
    };

/// Once assigned: who has the work, and the way to its work order, where
/// it is followed and reassigned.
class _AssignedNotice extends ConsumerWidget {
  const _AssignedNotice({required this.report, required this.workOrderId});

  final DamageReport report;
  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DetailCard(
    title: 'Assigned',
    icon: Icons.assignment_turned_in_outlined,
    subtitle: switch (_workOrderNumber(ref, workOrderId)) {
      final number? =>
        'Work order $number was raised for this report. Follow it, or '
            'reassign it, from the work order.',
      null =>
        'A work order was raised for this report. Follow it, or reassign '
            'it, from the work order.',
    },
    trailing: OutlinedButton.icon(
      onPressed: () =>
          context.go(RoutePaths.adminWorkOrderDetailFor(workOrderId)),
      icon: const Icon(Icons.open_in_new, size: 18 * _px),
      label: const Text('Open work order'),
    ),
    contentPadding: EdgeInsets.zero,
    child: const SizedBox(height: 24 * _px),
  );
}

/// The report's classification and priority, each said three ways and
/// kept apart (2026-11-16): what the **requestor** chose when filing,
/// which never changes; what the **system** suggests or recommends; and
/// what the **administrator** made official, or that it is still awaiting
/// their review. The summary beside the review panel, and all there is
/// once the report is past review.
class _ClassificationCard extends StatelessWidget {
  const _ClassificationCard({required this.report});

  final DamageReport report;

  static final DateFormat _when = DateFormat('MMM d, y · h:mm a');

  /// "Not reviewed yet" while the report can still get one; what became
  /// of it once it cannot. Short since 2026-12-19: the note at the top of
  /// the card already says it awaits review, and with both fields the card
  /// said "Awaiting administrative review" three times.
  String get _noOfficialValue => report.canBeAssessed
      ? 'Not reviewed yet'
      : 'None: the report ended without one';

  @override
  Widget build(BuildContext context) {
    final official = report.officialCategory;
    final chosen = report.requestorCategory;
    final suggested = report.suggestedCategory;
    final officialPriority = report.officialPriority;
    final recommended = report.recommendedPriority;
    final score = report.priorityScore;
    final reviewedAt = report.reviewedAt;

    return DetailCard(
      title: 'Classification',
      icon: Icons.category_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (report.awaitsAssessment) ...[
            const _AwaitingReviewNote(),
            const SizedBox(height: 16),
          ],
          _Group(
            label: "Requestor's submission",
            icon: Icons.person_outline,
            children: [
              _Field(
                label: 'Initial classification',
                value: chosen?.label ?? 'Not chosen',
              ),
              const SizedBox(height: 14),
              _Field(
                label: 'Initial priority',
                child: _SourcedPriority(
                  level: report.requestorPriority,
                  confirmed: false,
                  source: 'Requestor-selected',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Group(
            label: "Administrator's review",
            icon: Icons.verified_outlined,
            emphasis: true,
            children: [
              _Field(
                label: 'Official classification',
                value: official?.label ?? _noOfficialValue,
              ),
              if (_classificationNote(official, chosen, suggested)
                  case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(note, style: DetailText.note),
                ),
              const SizedBox(height: 14),
              _Field(
                label: 'Official priority',
                value: officialPriority == null ? _noOfficialValue : null,
                child: officialPriority == null
                    ? null
                    : _SourcedPriority(
                        level: officialPriority,
                        confirmed: true,
                        source: 'Administrator-confirmed',
                      ),
              ),
              if (_priorityNote(officialPriority) case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(note, style: DetailText.note),
                ),
              if (officialPriority != null && reviewedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Reviewed ${_when.format(reviewedAt.toLocal())}. Who, and '
                    'any reason given, are in the history.',
                    style: DetailText.meta,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _Group(
            label: 'System recommendation',
            icon: Icons.calculate_outlined,
            children: [
              _Field(
                label: 'Recommended priority',
                value: recommended == null
                    ? 'Computed when the four criteria are rated in the review'
                    : null,
                child: recommended == null
                    ? null
                    : _SourcedPriority(
                        level: recommended,
                        confirmed: true,
                        source: score == null
                            ? 'System-recommended'
                            : 'System-recommended · score '
                                  '${score.toStringAsFixed(2)}',
                      ),
              ),
            ],
          ),
          if (report.rejectionReason != null) ...[
            const SizedBox(height: 12),
            DetailNotice(
              icon: Icons.block_outlined,
              tone: DashTone.danger,
              child: _Field(
                label: 'Rejection reason',
                value: report.rejectionReason!,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// How the official damage type came about, or what stands in for it
  /// until there is one.
  String? _classificationNote(
    DamageCategory? official,
    DamageCategory? chosen,
    DamageCategory? suggested,
  ) {
    if (official == null) {
      if (suggested != null) {
        return 'The keywords suggest ${suggested.label}: a suggestion until '
            'an administrator confirms it.';
      }
      return report.canBeAssessed && report.category == null
          ? 'No keyword matched, so an administrator classifies it.'
          : null;
    }
    if (chosen == null) return 'The reporter did not choose a type.';
    return official == chosen
        ? "Confirms the reporter's choice."
        : "Changed by the administrator from the reporter's ${chosen.label}, "
              'which is kept above.';
  }

  /// How the official priority stands against what the requestor chose.
  String? _priorityNote(PriorityLevel? official) {
    if (official == null) {
      return report.canBeAssessed
          ? "Until then the report is listed under the requestor's own "
                'urgency, marked as unconfirmed.'
          : null;
    }
    final initial = report.requestorPriority;
    if (official == initial) return "Confirms the requestor's choice.";
    return '${official.index > initial.index ? 'Raised' : 'Lowered'} from the '
        "requestor's ${initial.title}, which is kept above.";
  }
}

/// One of the classification's three sources, in its own panel: a
/// heading with a glyph, and its fields. The administrator's, the one
/// that counts, edged in navy.
class _Group extends StatelessWidget {
  const _Group({
    required this.label,
    required this.icon,
    required this.children,
    this.emphasis = false,
  });

  final String label;
  final IconData icon;
  final List<Widget> children;
  final bool emphasis;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16 * _px),
    decoration: BoxDecoration(
      color: emphasis ? DashColors.surface : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
      border: Border.all(
        color: emphasis
            ? AppColors.primary.withValues(alpha: 0.35)
            : DashColors.divider,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                icon,
                size: 18 * _px,
                color: emphasis ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: DetailText.value.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

/// A priority and where it came from: requestor-selected,
/// system-recommended or administrator-confirmed.
class _SourcedPriority extends StatelessWidget {
  const _SourcedPriority({
    required this.level,
    required this.confirmed,
    required this.source,
  });

  final PriorityLevel level;
  final bool confirmed;
  final String source;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      PriorityChip(level: level, confirmed: confirmed),
      Text(source, style: DetailText.note),
    ],
  );
}

/// Says, at the top of the card, that nothing on it is official yet.
class _AwaitingReviewNote extends StatelessWidget {
  const _AwaitingReviewNote();

  @override
  Widget build(BuildContext context) => const DetailNotice(
    icon: Icons.hourglass_top_outlined,
    tone: DashTone.waiting,
    child: Text(
      'Awaiting administrative review. The values below are the '
      "requestor's own until an administrator confirms or changes "
      'them.',
    ),
  );
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final coordinates = report.coordinates;

    return DetailCard(
      title: 'Location',
      icon: Icons.place_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Field(
            label: 'Facility',
            icon: Icons.apartment_outlined,
            value: report.facilityName ?? '—',
          ),
          const _FieldDivider(),
          // The room only: the form saves "Building, Room", and the
          // building is the field above (2026-12-20).
          _Field(
            label: 'Description',
            icon: Icons.meeting_room_outlined,
            value: roomOf(report) ?? '—',
          ),
          const _FieldDivider(),
          _Field(
            label: 'Geo-tag',
            icon: Icons.my_location_outlined,
            value: coordinates == null
                ? 'Not captured'
                : '${coordinates.latitude.toStringAsFixed(5)}, '
                      '${coordinates.longitude.toStringAsFixed(5)}',
          ),
        ],
      ),
    );
  }
}

class _ReporterCard extends ConsumerWidget {
  const _ReporterCard({required this.report, required this.dateFormat});

  final DamageReport report;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DetailCard(
    title: 'Submission',
    icon: Icons.inbox_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Field(
          label: 'Reported by',
          icon: Icons.person_outline,
          value: report.reporterName,
        ),
        const _FieldDivider(),
        _Field(
          label: 'Submitted',
          icon: Icons.event_outlined,
          value: dateFormat.format(report.submittedAt.toLocal()),
        ),
        if (report.dateNeeded case final needed?) ...[
          const _FieldDivider(),
          _Field(
            label: 'Date needed',
            icon: Icons.event_available_outlined,
            value: DateFormat('EEE, MMM d, y').format(needed),
          ),
        ],
        const _FieldDivider(),
        _Field(
          label: 'Last updated',
          icon: Icons.update_outlined,
          value: dateFormat.format(report.updatedAt.toLocal()),
        ),
        // Once its number is read, never a made-up one (2026-12-19).
        if (report.workOrderId case final workOrderId?)
          if (_workOrderNumber(ref, workOrderId) case final number?) ...[
            const _FieldDivider(),
            _Field(
              label: 'Work order',
              icon: Icons.build_outlined,
              value: number,
            ),
          ],
      ],
    ),
  );
}

class _PhotoEvidence extends StatelessWidget {
  const _PhotoEvidence({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context) {
    final count = report.photoUrls.length;
    return DetailCard(
      title: 'Photo evidence',
      icon: Icons.photo_library_outlined,
      subtitle: count == 0
          ? null
          : '$count ${count == 1 ? 'photo' : 'photos'} attached by the '
                'reporter.',
      child: count == 0
          ? Text(
              'No photos were attached to this report.',
              style: DetailText.note,
            )
          : Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final (i, url) in report.photoUrls.indexed)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DashMetrics.controlRadius + 2,
                    ),
                    child: PhotoThumbnail(
                      url: url,
                      width: 200 * _px,
                      height: 150 * _px,
                      semanticLabel: 'Photo ${i + 1} of the damage',
                    ),
                  ),
              ],
            ),
    );
  }
}

/// The requestor's rating of the service, with its stars and words, once
/// they have given it; nothing until then.
class _RatingCard extends ConsumerWidget {
  const _RatingCard({required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = switch (ref.watch(reportFeedbackProvider(reportId)).value) {
      Success(:final value) => value,
      _ => null,
    };
    if (rating == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: _gap),
      child: DetailCard(
        title: "Requestor's rating",
        icon: Icons.star_outline_rounded,
        subtitle:
            'Given ${DateFormat('MMM d, y · h:mm a').format(rating.submittedAt.toLocal())}.',
        child: RatingSummary(rating: rating),
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.reportId, required this.report});

  final String reportId;
  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateFormat = DateFormat('MMM d, y · h:mm a');

    return DetailCard(
      title: 'Status history',
      icon: Icons.history,
      subtitle: 'Every move and review, oldest first.',
      child: AsyncValueView<List<AuditLogEntry>>(
        value: ref.watch(reportHistoryProvider(reportId)),
        onRetry: () => ref.invalidate(reportHistoryProvider(reportId)),
        loadingHeight: 80,
        data: (all) {
          // The timeline starts from the record itself: the submission,
          // with the reporter's name and the time it was filed. The
          // database logs the submission too ("Submitted "Broken ceiling
          // fan""), which showed it twice until 2026-12-19, so that entry
          // is left out here. The Audit Log still lists it.
          final entries = [
            for (final entry in all)
              if (!isReportSubmissionEntry(entry, reportId)) entry,
          ];
          final count = entries.length + 1;
          final rows = <Widget>[
            _HistoryRow(
              title: 'Submitted by ${report.reporterName}',
              timestamp: dateFormat.format(report.submittedAt.toLocal()),
              first: true,
              last: count == 1,
            ),
            for (final (index, entry) in entries.reversed.indexed)
              _HistoryRow(
                title: auditDescription(entry),
                subtitle: entry.actorName,
                details: reviewDetailsOf(entry),
                timestamp: dateFormat.format(entry.timestamp.toLocal()),
                last: index == entries.length - 1,
              ),
          ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: rows,
          );
        },
      ),
    );
  }
}

/// The audit entry the database writes when [reportId] is filed: the
/// history's first row already says so.
@visibleForTesting
bool isReportSubmissionEntry(AuditLogEntry entry, String reportId) =>
    entry.action == AuditAction.created &&
    entry.entityType == TableNames.damageReports &&
    entry.entityId == reportId;

/// What a review changed, as the history spells it out under the entry:
/// the classification and the official priority from what they were to
/// what they became, and what the requestor had chosen. Empty for an
/// entry that is not a review.
@visibleForTesting
List<String> reviewDetailsOf(AuditLogEntry entry) {
  final changes = entry.changes;
  if (changes == null || changes['officialPriority'] is! Map) return const [];

  String category(Object? id) {
    if (id is! String) return 'unclassified';
    for (final type in DamageCategory.values) {
      if (type.id == id) return type.label;
    }
    return id;
  }

  String priority(Object? id) {
    if (id is! String) return 'none';
    for (final level in PriorityLevel.values) {
      if (level.id == id) return level.title;
    }
    return id;
  }

  String change(String what, Object? pair, String Function(Object?) label) {
    final from = pair is Map ? pair['from'] : null;
    final to = pair is Map ? pair['to'] : null;
    return from == null || from == to
        ? '$what: ${label(to)}'
        : '$what: ${label(from)} → ${label(to)}';
  }

  final requestor = changes['requestor'];
  final typePair = changes['category'];
  final confirmedType = typePair is Map ? typePair['to'] : null;
  final reporterType = requestor is Map ? requestor['category'] : null;
  return [
    // Against what the reporter chose on the phone (2026-11-26).
    if (requestor is Map)
      reporterType == null
          ? 'Damage type: ${category(confirmedType)} (the reporter chose none)'
          : reporterType == confirmedType
          ? "Damage type: the reporter's ${category(reporterType)}, kept"
          : "Damage type: changed from the reporter's "
                '${category(reporterType)} to ${category(confirmedType)}'
    else
      change('Classification', typePair, category),
    change('Official priority', changes['officialPriority'], priority),
    if (requestor is Map)
      "The reporter's urgency: ${priority(requestor['priority'])}",
  ];
}

/// One entry on the history's timeline: a dot on a line that runs down to
/// the next, what happened, what a review changed, who, and when.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.title,
    required this.timestamp,
    this.subtitle,
    this.details = const [],
    this.first = false,
    this.last = false,
  });

  final String title;
  final String? subtitle;

  /// Further lines under the entry: what a review changed.
  final List<String> details;
  final String timestamp;

  /// The submission, where the line starts.
  final bool first;

  /// The latest entry, where the line ends: its dot filled.
  final bool last;

  @override
  Widget build(BuildContext context) {
    // On a phone the time goes under the entry: beside it, a long stamp
    // ("Nov 12, 2026 · 10:42 PM") left the entry no room at all.
    final compact = Breakpoints.isCompact(context);
    final stamp = Text(timestamp, style: DetailText.meta);
    const dot = 14 * _px;
    final subtitle = this.subtitle;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24 * _px,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: last ? AppColors.primaryFill : DashColors.surface,
                    border: Border.all(
                      color: last ? AppColors.primaryFill : DashColors.rule,
                      width: 2,
                    ),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: DashColors.divider,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 22 * _px),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: DetailText.value.copyWith(
                      fontWeight: last ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final line in details)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(line, style: DetailText.note),
                      ),
                  ],
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            Icons.person_outline,
                            size: 16 * _px,
                            color: DashColors.toneInk(DashTone.ended),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(child: Text(subtitle, style: DetailText.meta)),
                      ],
                    ),
                  ],
                  if (compact) ...[const SizedBox(height: 2), stamp],
                ],
              ),
            ),
          ),
          if (!compact) ...[const SizedBox(width: 16), stamp],
        ],
      ),
    );
  }
}

/// A field: its name in small capitals over its value, with a glyph
/// beside both when given.
class _Field extends StatelessWidget {
  const _Field({required this.label, this.value, this.child, this.icon});

  final String label;
  final String? value;
  final Widget? child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: DetailText.label),
        const SizedBox(height: 6),
        child ?? Text(value ?? '—', style: DetailText.value),
      ],
    );
    if (icon == null) return field;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 32 * _px,
            height: 32 * _px,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
            ),
            child: Icon(icon, size: 17 * _px, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: field),
      ],
    );
  }
}

/// The hairline between a card's fields.
class _FieldDivider extends StatelessWidget {
  const _FieldDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14 * _px),
    child: Divider(height: 1, thickness: 1, color: DashColors.divider),
  );
}
