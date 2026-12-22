import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/constants/damage_categories.dart';
import '../../../core/enums/priority_level.dart';
import '../../../core/enums/report_status.dart';
import '../../../core/navigation/unsaved_work.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/priority_chip.dart';
import '../../damage_reports/data/models/damage_report.dart';
import '../../damage_reports/data/models/report_assessment.dart';
import '../../damage_reports/presentation/report_review_controller.dart';
import '../../damage_reports/presentation/widgets/report_detail_parts.dart';
import '../data/models/classification_rules_config.dart';
import '../data/models/prioritization_config.dart';
import '../domain/keyword_classifier.dart';
import '../domain/priority_scorer.dart';
import 'assessment_draft.dart';
import 'classification_providers.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Where an administrator confirms a report's damage type, rates the four
/// priority criteria, and sets the official priority (Objectives 4.A–4.C).
///
/// No Figma frame exists for it; it is built from the console's own
/// components, like the rest of the report page. Shown only while the
/// report can still be assessed ([DamageReport.canBeAssessed]).
///
/// Step 2 of the review (2026-12-10): while Under Review, Confirm and
/// approve saves what changed, if anything, and approves the report, in
/// one press. Nothing changed is not a reason to wait: it approves with
/// what is shown. Once approved, the Classification card beside it has the
/// type and the priority, so the panel folds to one line and Show the
/// ratings opens what was approved (2026-12-16); to change it, the
/// administrator steps back to step 2.
class ReportAssessmentPanel extends ConsumerStatefulWidget {
  const ReportAssessmentPanel({
    required this.report,
    super.key,
    this.onApproved,
  });

  final DamageReport report;

  /// Called once the report is approved, to bring the assignment into
  /// view.
  final VoidCallback? onApproved;

  static const Key confirmKey = ValueKey('confirm-and-approve');
  static const Key ratingsKey = ValueKey('show-ratings');

  @override
  ConsumerState<ReportAssessmentPanel> createState() =>
      _ReportAssessmentPanelState();

  static String _savedAssessmentOf(DamageReport report) => [
    report.id,
    report.category?.id,
    report.classifiedAutomatically,
    report.severityRating,
    report.safetyRiskRating,
    report.frequencyRating,
    report.locationImportanceRating,
    report.officialPriority?.id,
  ].join('|');
}

class _ReportAssessmentPanelState extends ConsumerState<ReportAssessmentPanel> {
  /// Asks the form on the page, while it is still there, whether a review
  /// saved elsewhere throws away what was picked here.
  final _edits = _EditsCheck();

  /// It did: the fresh form says so, rather than swapping the ratings
  /// without a word (2026-12-22). The version check already kept the
  /// database safe; this keeps the administrator told.
  bool _replaced = false;

  @override
  void didUpdateWidget(covariant ReportAssessmentPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (ReportAssessmentPanel._savedAssessmentOf(widget.report) ==
        ReportAssessmentPanel._savedAssessmentOf(oldWidget.report)) {
      return;
    }
    _replaced = _edits.lostTo?.call(widget.report) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final form = AsyncValueView<ClassificationRulesConfig>(
      value: ref.watch(keywordRulesProvider),
      onRetry: () => ref.invalidate(keywordRulesProvider),
      data: (rules) => AsyncValueView<PrioritizationConfig>(
        value: ref.watch(prioritizationConfigProvider),
        onRetry: () => ref.invalidate(prioritizationConfigProvider),
        data: (config) => _AssessmentForm(
          // A fresh form whenever the saved assessment changes — after this
          // administrator saves, or another one does — but not when only
          // the status moves, which would throw away unsaved ratings.
          key: ValueKey(ReportAssessmentPanel._savedAssessmentOf(report)),
          report: report,
          rules: rules,
          config: config,
          onApproved: widget.onApproved,
          edits: _edits,
          replaced: _replaced,
        ),
      ),
    );
    if (report.status == ReportStatus.approved) {
      return _ApprovedAssessment(form: form);
    }
    return DetailCard(
      title: 'Classification and priority',
      icon: Icons.fact_check_outlined,
      dividerUnderHeader: true,
      subtitle:
          'Confirm the damage type and set the official priority before the '
          'work is assigned.',
      child: form,
    );
  }
}

/// The form's answer to "does this saved review replace your edits?",
/// set by whichever form is on the page.
class _EditsCheck {
  bool Function(DamageReport saved)? lostTo;
}

/// The review once it is approved: one line, and the ratings behind a
/// button (2026-12-16). The type and the priority are in the
/// Classification card, so the whole form again, locked, only repeated
/// them.
class _ApprovedAssessment extends StatefulWidget {
  const _ApprovedAssessment({required this.form});

  final Widget form;

  @override
  State<_ApprovedAssessment> createState() => _ApprovedAssessmentState();
}

class _ApprovedAssessmentState extends State<_ApprovedAssessment> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => DetailCard(
    title: 'Classification and priority',
    icon: Icons.fact_check_outlined,
    trailing: TextButton.icon(
      key: ReportAssessmentPanel.ratingsKey,
      onPressed: () => setState(() => _open = !_open),
      icon: Icon(
        _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
        size: 18,
      ),
      label: Text(_open ? 'Hide the ratings' : 'Show the ratings'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailNotice(
          key: const ValueKey('assessment-approved'),
          icon: Icons.check_circle_outline,
          child: Text(
            'Approved. The type and priority are in the Classification '
            'card. To change them, press Back to step 2 at the top of the '
            'page.',
            style: DetailText.note.copyWith(color: AppColors.textPrimary),
          ),
        ),
        if (_open) ...[const SizedBox(height: 20), widget.form],
      ],
    ),
  );
}

class _AssessmentForm extends ConsumerStatefulWidget {
  const _AssessmentForm({
    required this.report,
    required this.rules,
    required this.config,
    required this.edits,
    super.key,
    this.onApproved,
    this.replaced = false,
  });

  final DamageReport report;
  final ClassificationRulesConfig rules;
  final PrioritizationConfig config;
  final VoidCallback? onApproved;

  /// Where this form answers whether a review saved elsewhere replaces
  /// its edits.
  final _EditsCheck edits;

  /// Another administrator's review replaced what was picked before this
  /// form: it says so at the top.
  final bool replaced;

  @override
  ConsumerState<_AssessmentForm> createState() => _AssessmentFormState();
}

class _AssessmentFormState extends ConsumerState<_AssessmentForm>
    with GuardsUnsavedWork {
  late ClassificationResult _keywords = _classify();
  late AssessmentDraft _draft = AssessmentDraft.of(
    widget.report,
    suggestion: _keywords.category,
  );
  final _reason = TextEditingController();
  bool _saving = false;

  /// This form saved a review: the fresh one that follows is its own
  /// save, not someone else's.
  bool _savedHere = false;

  late bool _showReplaced = widget.replaced;

  /// Ratings, a category or a level picked and not saved, or a reason
  /// typed (2026-11-25).
  @override
  bool get hasUnsavedWork =>
      _reason.text.trim().isNotEmpty ||
      !_draft.sameAs(
        AssessmentDraft.of(widget.report, suggestion: _keywords.category),
      );

  /// Whether [saved] — a review that arrived from elsewhere — replaces
  /// what was picked here and not saved.
  bool _lostTo(DamageReport saved) =>
      !_saving &&
      !_savedHere &&
      hasUnsavedWork &&
      !_draft.sameAs(AssessmentDraft.of(saved, suggestion: _keywords.category));

  @override
  void initState() {
    super.initState();
    widget.edits.lostTo = _lostTo;
  }

  @override
  void dispose() {
    // The next form has set its own by now.
    if (widget.edits.lostTo == _lostTo) widget.edits.lostTo = null;
    _reason.dispose();
    super.dispose();
  }

  ClassificationResult _classify() => KeywordClassifier(widget.rules).classify(
    KeywordClassifier.textOf(
      title: widget.report.title,
      description: widget.report.description,
    ),
  );

  @override
  void didUpdateWidget(covariant _AssessmentForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keywords saved on the Settings page meanwhile: the evidence shown
    // follows them. What the administrator has picked stays as picked.
    if (widget.rules != oldWidget.rules) _keywords = _classify();
  }

  PriorityScorer get _scorer => PriorityScorer(widget.config);

  /// The Frequency rating the count of similar reports suggests, once it
  /// is known.
  int? _frequencyHint(AsyncValue<Result<int>>? count) => switch (count) {
    AsyncData(value: Success(value: final reports)) =>
      _scorer.frequencyRatingFor(reports),
    _ => null,
  };

  /// Saves [assessment] unless it is what is saved already ([saved]), then
  /// approves the report: step 2 in one press (2026-12-10).
  Future<void> _confirmAndApprove(
    ReportAssessment assessment, {
    required bool saved,
  }) async {
    // One press at a time, whatever the button looked like when pressed.
    if (_saving) return;
    // Taken before the wait: by the time the database has answered, the
    // page shows the saved report, and this form has been replaced by a
    // fresh one. The answer is still owed to the administrator.
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(reportReviewControllerProvider);
    final reportId = widget.report.id;
    final onApproved = widget.onApproved;
    setState(() => _saving = true);
    var result = const Result<void>.success(null);
    if (!saved) {
      result = await controller.recordAssessment(
        reportId,
        // The reason as it stands now, not as when the form was drawn.
        assessment.withReason(_reason.text),
        // The version on the page: a review of a report someone has
        // changed since is refused, not saved over their change.
        basedOnUpdate: widget.report.updatedAt,
      );
      if (result.isSuccess) _savedHere = true;
    }
    if (result.isSuccess) result = await controller.approve(reportId);
    if (mounted) setState(() => _saving = false);

    result.fold(
      (_) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Report approved. Assign personnel or schedule the work.',
            ),
          ),
        );
        onApproved?.call();
      },
      (failure) => messenger.showSnackBar(
        SnackBar(
          content: Text(failure.message),
          backgroundColor: AppColors.error,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    // Approved: what was approved, unchangeable here; Back to step 2 at
    // the top of the page changes it (2026-12-10).
    final locked = report.status == ReportStatus.approved;
    final editable = !_saving && !locked;
    final category = _draft.category;
    final facilityId = report.facilityId;

    final countQuery = category == null || facilityId == null
        ? null
        : (
            facilityId: facilityId,
            category: category,
            windowDays: widget.config.frequencyWindowDays,
          );
    final count = countQuery == null
        ? null
        : ref.watch(similarReportCountProvider(countQuery));
    final hint = _frequencyHint(count);

    final ratings = _draft.ratingsWith(hint);
    final score = _scorer.score(ratings);
    final recommended = score == null ? null : _scorer.levelFor(score);
    final official = _draft.officialFor(recommended);
    final assessment = _draft.toAssessment(
      report: report,
      scorer: _scorer,
      suggestion: _keywords.category,
      frequencyHint: hint,
    );
    final saved =
        assessment != null &&
        report.officialPriority == assessment.officialPriority &&
        report.category == assessment.category &&
        report.severityRating == assessment.severityRating &&
        report.safetyRiskRating == assessment.safetyRiskRating &&
        report.frequencyRating == assessment.frequencyRating &&
        report.locationImportanceRating == assessment.locationImportanceRating;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_showReplaced) ...[
          _ReplacedNote(onClose: () => setState(() => _showReplaced = false)),
          const SizedBox(height: 16),
        ],
        const _Heading('Damage type'),
        const SizedBox(height: 8),
        _ReporterType(chosen: report.requestorCategory),
        const SizedBox(height: 8),
        SizedBox(
          width: 360 * _px,
          child: DropdownButtonFormField<DamageCategory>(
            initialValue: category,
            isExpanded: true,
            hint: const Text('Choose the damage type'),
            items: [
              for (final option in DamageCategory.values)
                DropdownMenuItem(value: option, child: Text(option.label)),
            ],
            onChanged: !editable
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _draft = _draft.withCategory(value));
                    }
                  },
          ),
        ),
        const SizedBox(height: 8),
        _TypeChangeNote(
          chosen: report.requestorCategory,
          current: category,
          fromKeywords: _keywords.category,
        ),
        const SizedBox(height: 4),
        _KeywordEvidence(result: _keywords),
        const _Divider(),
        const _Heading('Priority criteria'),
        const SizedBox(height: 4),
        Text(
          'Rate each from ${widget.config.minRating} (Low) to '
          '${widget.config.maxRating} (Very High), as in Table 3.4.',
          style: DetailText.note,
        ),
        const SizedBox(height: 12),
        for (final criterion in PrioritizationCriterion.values)
          _CriterionRow(
            criterion: criterion,
            weight: widget.config.activeWeights[criterion]!,
            minRating: widget.config.minRating,
            maxRating: widget.config.maxRating,
            value: ratings[criterion],
            enabled: editable,
            onChanged: (rating) =>
                setState(() => _draft = _draft.withRating(criterion, rating)),
            footnote: criterion == PrioritizationCriterion.frequency
                ? _FrequencyNote(
                    category: category,
                    hasFacility: facilityId != null,
                    count: count,
                    hint: hint,
                    usingHint:
                        hint != null &&
                        !_draft.ratings.containsKey(
                          PrioritizationCriterion.frequency,
                        ),
                    windowDays: widget.config.frequencyWindowDays,
                  )
                : null,
          ),
        const _Divider(),
        _ScoreLine(
          score: score,
          recommended: recommended,
          config: widget.config,
        ),
        const _Divider(),
        const _Heading('Official priority'),
        const SizedBox(height: 8),
        SegmentedButton<PriorityLevel>(
          key: const ValueKey('official-priority'),
          segments: [
            for (final level in PriorityLevel.values)
              ButtonSegment(value: level, label: Text(level.title)),
          ],
          selected: {?official},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: !editable
              ? null
              : (selection) {
                  if (selection.isNotEmpty) {
                    setState(
                      () => _draft = _draft.withOfficial(selection.single),
                    );
                  }
                },
        ),
        const SizedBox(height: 8),
        Text(
          "The requestor's own urgency: ${report.requestorPriority.title}. "
          'It is supplementary and does not set the official level (§1.2); '
          'it stays on the report as their choice.',
          style: DetailText.note,
        ),
        if (!locked &&
            official != null &&
            recommended != null &&
            official != recommended)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Differs from the recommended ${recommended.title}: saving '
              'records it as your change.',
              style: DetailText.note.copyWith(color: AppColors.textPrimary),
            ),
          ),
        // Approved: the card above the form says so, and how to change it.
        if (!locked) ...[
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640 * _px),
            child: TextField(
              key: const ValueKey('assessment-reason'),
              controller: _reason,
              enabled: !_saving,
              minLines: 1,
              maxLines: 3,
              maxLength: ReportAssessment.reasonLimit,
              decoration: const InputDecoration(
                labelText: 'Reason for this decision (optional)',
                helperText:
                    "Kept in the report's history with your name and the time.",
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Wraps: on a 320px phone the button alone is as wide as the
          // card, and its hint goes under it.
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton(
                key: ReportAssessmentPanel.confirmKey,
                // Pressable with nothing changed (2026-12-10): there may be
                // nothing left to change.
                onPressed: assessment == null || _saving
                    ? null
                    : () => _confirmAndApprove(
                        assessment,
                        saved: saved && _reason.text.trim().isEmpty,
                      ),
                child: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.textOnDark,
                        ),
                      )
                    : const Text('Confirm and approve'),
              ),
              Text(switch ((assessment, saved)) {
                (null, _) when category == null => 'Choose the damage type.',
                (null, _) => 'Rate all four criteria.',
                (_, true) =>
                  'Nothing to change? Press it anyway: it approves the '
                      'report with the type and priority shown.',
                _ => 'Saves your changes and approves the report.',
              }, style: DetailText.note),
            ],
          ),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text.toUpperCase(),
      style: DetailText.label.copyWith(color: AppColors.primary),
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24 * _px),
    child: Divider(height: 1, thickness: 1, color: DashColors.divider),
  );
}

/// "Reporter's choice: Electrical": the type the person who filed the
/// report picked on the phone (2026-11-26), kept as filed whatever is
/// confirmed.
class _ReporterType extends StatelessWidget {
  const _ReporterType({required this.chosen});

  final DamageCategory? chosen;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text("Reporter's choice:", style: DetailText.note),
      Container(
        key: const ValueKey('reporter-type'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: DashColors.filterSelected,
          borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
        ),
        child: Text(
          chosen?.label ?? 'None chosen',
          style: DetailText.note.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

/// Whether the type in the box keeps the reporter's choice or changes it,
/// and where it came from when they chose none.
/// Another administrator saved a review while this one had changes not
/// saved: the form now shows theirs, and says so (2026-12-22).
class _ReplacedNote extends StatelessWidget {
  const _ReplacedNote({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      key: const ValueKey('review-replaced-note'),
      decoration: BoxDecoration(
        color: AppColors.accountPending.withValues(alpha: 0.08),
        border: Border.all(
          color: AppColors.accountPending.withValues(alpha: 0.4),
        ),
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.accountPending,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Another administrator saved a review of this report just '
                'now. The form shows their review; the changes you had not '
                'saved were not kept.',
                style: DetailText.note.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TypeChangeNote extends StatelessWidget {
  const _TypeChangeNote({
    required this.chosen,
    required this.current,
    required this.fromKeywords,
  });

  final DamageCategory? chosen;
  final DamageCategory? current;
  final DamageCategory? fromKeywords;

  @override
  Widget build(BuildContext context) {
    final picked = current;
    final reporter = chosen;
    final changed = reporter != null && picked != null && picked != reporter;
    final text = switch ((reporter, picked)) {
      (null, null) =>
        'The reporter chose no type and no keyword matched: choose it.',
      (null, final type?) when type == fromKeywords =>
        'The reporter chose no type: filled in from the rule-based '
            'classification. Confirm it, or choose another.',
      (null, _) => 'The reporter chose no type.',
      (final type?, _) when !changed =>
        "Filled in with the reporter's choice, ${type.label}. Confirm it, "
            'or choose another type.',
      (final type?, final now) =>
        "Changed from the reporter's ${type.label} to ${now!.label}. Saving "
            "records the change in the report's history; the reporter's "
            'choice stays on the report.',
    };
    return Text(
      text,
      key: const ValueKey('type-change-note'),
      style: DetailText.note.copyWith(
        color: changed ? AppColors.accountPending : null,
        fontWeight: changed ? FontWeight.w600 : null,
      ),
    );
  }
}

/// Why the panel suggests the type it does: which keywords were found.
class _KeywordEvidence extends StatelessWidget {
  const _KeywordEvidence({required this.result});

  final ClassificationResult result;

  @override
  Widget build(BuildContext context) {
    String quoted(Iterable<String> keywords) =>
        keywords.map((keyword) => '“$keyword”').join(', ');

    final text = switch (result) {
      ClassificationResult(category: final category?) =>
        'Keywords found: ${quoted(result.keywordsFor(category))} → '
            '${category.label}.',
      ClassificationResult(isTie: true) =>
        'Keywords for more than one type: '
            '${[for (final match in result.matches) '“${match.keyword}” (${match.category.label})'].join(', ')}. '
            'Choose the type.',
      _ =>
        'No keyword in the title or description matched, so the type is '
            'yours to choose.',
    };
    return Text(text, style: DetailText.note);
  }
}

/// One criterion: its name, weight and meaning, and four buttons for its
/// 1–4 rating.
class _CriterionRow extends StatelessWidget {
  const _CriterionRow({
    required this.criterion,
    required this.weight,
    required this.minRating,
    required this.maxRating,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.footnote,
  });

  final PrioritizationCriterion criterion;
  final double weight;
  final int minRating;
  final int maxRating;
  final int? value;
  final bool enabled;
  final ValueChanged<int> onChanged;
  final Widget? footnote;

  /// The criterion's name, and what it measures — manuscript §3.4's own
  /// definitions.
  static (String, String) describe(PrioritizationCriterion criterion) =>
      switch (criterion) {
        PrioritizationCriterion.severity => (
          'Severity',
          'The extent of the facility damage.',
        ),
        PrioritizationCriterion.safetyRisk => (
          'Safety risk',
          'The potential danger posed to users.',
        ),
        PrioritizationCriterion.frequency => (
          'Frequency',
          'How often the same issue is reported.',
        ),
        PrioritizationCriterion.locationImportance => (
          'Location importance',
          'The operational importance of the affected facility or area.',
        ),
      };

  @override
  Widget build(BuildContext context) {
    final (name, meaning) = describe(criterion);
    final rating = value;
    // On a phone the four rating buttons go under the criterion: beside
    // it they ran off a 320px screen.
    final compact = Breakpoints.isCompact(context);

    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: name,
                style: DetailText.value.copyWith(fontWeight: FontWeight.w600),
              ),
              TextSpan(
                text: '  × ${weight.toStringAsFixed(2)}',
                style: DetailText.meta,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(meaning, style: DetailText.note),
        ?footnote,
      ],
    );
    final rate = Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Semantics(
          label: '$name rating',
          child: SegmentedButton<int>(
            key: ValueKey('rating-${criterion.id}'),
            segments: [
              for (var r = minRating; r <= maxRating; r++)
                ButtonSegment(
                  value: r,
                  label: Text('$r'),
                  tooltip: ratingLabel(r),
                ),
            ],
            selected: {?rating},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: enabled
                ? (selection) {
                    if (selection.isNotEmpty) onChanged(selection.single);
                  }
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          rating == null ? 'Not rated' : ratingLabel(rating),
          style: rating == null
              ? DetailText.meta
              : DetailText.meta.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16 * _px),
      decoration: BoxDecoration(
        color: rating == null ? AppColors.surfaceMuted : DashColors.surface,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
        border: Border.all(
          color: rating == null
              ? DashColors.divider
              : AppColors.primary.withValues(alpha: 0.3),
        ),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [what, const SizedBox(height: 12), rate],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: what),
                const SizedBox(width: 20),
                rate,
              ],
            ),
    );
  }
}

/// Under Frequency: how many similar reports there are, and the rating
/// that suggests.
class _FrequencyNote extends StatelessWidget {
  const _FrequencyNote({
    required this.category,
    required this.hasFacility,
    required this.count,
    required this.hint,
    required this.usingHint,
    required this.windowDays,
  });

  final DamageCategory? category;
  final bool hasFacility;
  final AsyncValue<Result<int>>? count;
  final int? hint;
  final bool usingHint;
  final int windowDays;

  @override
  Widget build(BuildContext context) {
    final type = category;
    final text = switch (count) {
      _ when !hasFacility =>
        'This report names no facility, so similar reports cannot be counted.',
      _ when type == null => 'Choose the damage type to count similar reports.',
      AsyncData(value: Success(value: final reports)) =>
        '$reports ${reports == 1 ? 'report' : 'reports'} of '
            '${type.label} at this facility in the last $windowDays days '
            '(this one included) — suggests $hint, ${ratingLabel(hint!)}'
            '${usingHint ? ', filled in for you' : ''}.',
      AsyncData(value: Error(:final failure)) =>
        'Similar reports could not be counted: ${failure.message}',
      AsyncError() => 'Similar reports could not be counted.',
      _ => 'Counting similar reports…',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: DetailText.note.copyWith(color: AppColors.primary),
      ),
    );
  }
}

/// The weighted score and the level it recommends, with the formula that
/// gave it — so an administrator, or a panel, can check the arithmetic.
class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.score,
    required this.recommended,
    required this.config,
  });

  final double? score;
  final PriorityLevel? recommended;
  final PrioritizationConfig config;

  @override
  Widget build(BuildContext context) {
    final weights = config.activeWeights;
    final formula = [
      for (final criterion in PrioritizationCriterion.values)
        '${weights[criterion]!.toStringAsFixed(2)} × '
            '${_CriterionRow.describe(criterion).$1}',
    ].join(' + ');
    final bands = [
      for (final level in PriorityLevel.values.reversed)
        '${level.title} from ${config.thresholds[level]!.toStringAsFixed(2)}',
    ].join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20 * _px),
      decoration: BoxDecoration(
        color: DashColors.filterSelected,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading('Priority score'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(score?.toStringAsFixed(2) ?? '—', style: DetailText.stat),
              if (recommended case final level?)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Recommended',
                      style: DetailText.note.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    PriorityChip(level: level),
                  ],
                )
              else
                Text(
                  'Rate all four criteria to compute the score.',
                  style: DetailText.note,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Score = $formula'
            '${config.activeWeightsAreNormalized ? '' : ', divided by the sum of the weights'}'
            ' (manuscript §3.4). Bands: $bands (Table 3.5). The score is a '
            'recommendation; the official priority is yours to set.',
            style: DetailText.note,
          ),
        ],
      ),
    );
  }
}
