import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/constants/damage_categories.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/navigation/unsaved_work.dart';
import '../../../../core/services/photo_picker_service.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/filter_select.dart';
import '../../../../core/widgets/form_box_line.dart';
import '../../../../core/widgets/press_scale.dart';
import '../../../../shells/requestor/requestor_header.dart';
import '../../../audit/presentation/current_actor_provider.dart';
import '../../../facilities/data/models/facility.dart';
import '../../../facilities/presentation/facility_directory.dart';
import '../../../settings/presentation/holiday_providers.dart';
import '../widgets/gold_edge_card.dart';
import 'report_form_controller.dart';
import 'report_form_state.dart';
import 'widgets/camera_step.dart';
import 'widgets/common_problem_chips.dart';
import 'widgets/form_parts.dart';
import 'widgets/location_card.dart';

/// Report Damage — the faculty and staff app's damage report form
/// (Figma `165:137`, Objective 3.C; manuscript §1.5, §3.4), in three
/// steps since 2026-12-08, after GCash's QR reader:
///
/// 1. **Photo** — the live camera ([CameraStep]): shutter in the middle,
///    the gallery on the left, and a check on the right once there is a
///    photo. Its Photo | Scan room QR switch (2026-12-10) reads the room's
///    QR sticker, which fills in step 3.
/// 2. **Problem** (Details until 2026-12-13) — laid out like the top of
///    GSU's Work Order Form, FM-DOrSU-GENSRVC-04, in the app's own look:
///    the Work Order Request card (requested by, date requested), the
///    Problem in a few words (the common ones to tap, 2026-12-16) and in
///    full, the date needed, then damage type and urgency, which the paper
///    does not ask, under "Helps GSU sort it"; and under Next, what
///    happens after Submit.
/// 3. **Classroom / Office** (Location until 2026-12-13) — building and
///    room (marked "from QR scan" when a scan chose them, with a Scan
///    button for when it was forgotten), the optional geo-tag and its map
///    pin, and Submit.
///
/// One page at one address: the steps share one form, Back steps back,
/// and a report begun still asks before it is left. Where the design is
/// silent the additions are plain Material and flagged in the 3.C report:
/// the camera step, the step bar, the pin picker screen, validation
/// messages, upload progress and the confirmation.
class SubmitReportScreen extends ConsumerStatefulWidget {
  const SubmitReportScreen({super.key});

  @override
  ConsumerState<SubmitReportScreen> createState() => _SubmitReportScreenState();
}

/// The report's three steps, in order (2026-12-08), named since 2026-12-13
/// after the Work Order Form's boxes they fill.
enum ReportStep {
  photo('Photo'),
  details('Problem'),
  place('Classroom / Office');

  const ReportStep(this.label);

  final String label;

  /// "Step 2 of 3".
  String get count => 'Step ${index + 1} of ${values.length}';
}

class _SubmitReportScreenState extends ConsumerState<SubmitReportScreen>
    with GuardsUnsavedWork {
  ReportStep _step = ReportStep.photo;
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _scroll.dispose();
    super.dispose();
  }

  ReportFormController get _form =>
      ref.read(reportFormControllerProvider.notifier);

  /// A report begun and not sent (2026-11-25): anything typed, chosen or
  /// photographed. The location is not counted: it fills itself in.
  @override
  bool get hasUnsavedWork => _begun(ref.read(reportFormControllerProvider));

  static bool _begun(ReportFormState form) =>
      form.phase is! SubmissionDone &&
      (form.title.trim().isNotEmpty ||
          form.description.trim().isNotEmpty ||
          form.damageType != null ||
          form.urgency != null ||
          form.dateNeeded != null ||
          form.building != null ||
          form.facility != null ||
          form.photos.isNotEmpty);

  /// Back on a report begun: asked first, so it is not lost by a slip of
  /// the thumb (2026-11-25).
  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    if (await confirmLeavingUnsavedWork(context)) navigator.pop();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _addPhotos(PhotoSource source) async {
    final message = await _form.addPhotos(source);
    if (mounted && message != null) _say(message);
  }

  void _addTaken(PickedPhoto photo) {
    final message = _form.addPicked([photo]);
    if (message != null) _say(message);
  }

  /// "Room 204 · CAS Building": a scanned room as the camera names it.
  static String placeOf(Facility room) =>
      '${FacilityDirectory.roomLabelOf(room)} · ${room.buildingName}';

  /// A code the camera step read: the room it named, or why not.
  Future<Result<String>> _applyScan(String code) async =>
      (await _form.applyQrCode(code)).map(placeOf);

  void _goTo(ReportStep step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Next: on to the following step when this one is complete, else its
  /// missing fields are marked.
  void _next() {
    final (fields, following) = switch (_step) {
      ReportStep.photo => (ReportFormState.photoFields, ReportStep.details),
      ReportStep.details => (ReportFormState.detailFields, ReportStep.place),
      ReportStep.place => (ReportFormState.placeFields, ReportStep.place),
    };
    if (_form.checkStep(fields)) {
      _goTo(following);
    } else {
      _say('Some details are missing. Check the highlighted fields.');
    }
  }

  /// Back a step; from the first, leaves (asking first when begun).
  void _back() {
    if (_step == ReportStep.photo) {
      unawaited(_leave());
    } else {
      _goTo(ReportStep.values[_step.index - 1]);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    await _form.submit();
    if (!mounted) return;

    final state = ref.read(reportFormControllerProvider);
    if (state.phase case SubmissionDone(:final reportId)) {
      await _confirm(reportId);
    } else if (state.showErrors && state.errors.isNotEmpty) {
      // Back to the first step with something missing, where it is marked.
      final missing = state.errors.keys.toSet();
      final step = missing.any(ReportFormState.photoFields.contains)
          ? ReportStep.photo
          : missing.any(ReportFormState.detailFields.contains)
          ? ReportStep.details
          : ReportStep.place;
      if (step != _step) _goTo(step);
      _say('Some details are missing. Check the highlighted fields.');
    }
  }

  /// Not in the design: the confirmation after filing. Plain Material,
  /// flagged. "Done" returns to the page the form was opened from (3.A),
  /// or starts a fresh form when there is none.
  ///
  /// It names the report by the number the database gave it, DR-2026-0047,
  /// read back once, as Feed and the console name it. Until 2026-12-19 it
  /// named it before that read, by the first letters of its id
  /// (#DR-FKCKDP), a number found nowhere else. If the read fails, the
  /// message goes without a number.
  Future<void> _confirm(String reportId) async {
    final read = await ref
        .read(damageReportRepositoryProvider)
        .getById(reportId);
    if (!mounted) return;
    final number = switch (read) {
      Success(:final value) when (value.refNo ?? '').isNotEmpty => value.refNo,
      _ => null,
    };
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Report submitted'),
        content: Text(
          number == null
              ? 'Your report has been sent to the General Services Unit for '
                    'review. You can follow it in Feed.'
              : 'Report #$number has been sent to the General Services Unit '
                    'for review.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    _title.clear();
    _description.clear();
    ref.invalidate(reportFormControllerProvider);
    _goTo(ReportStep.photo);
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(reportFormControllerProvider);
    final enabled = !form.isLocked;

    return PopScope(
      // Leaving mid-upload would abandon photos already sent; Back on a
      // later step steps back; leaving a report begun asks first. Opened
      // with nothing beneath, Back on the first step leaves the app as
      // before.
      canPop:
          !form.phase.isBusy &&
          _step == ReportStep.photo &&
          (!_begun(form) || !Navigator.of(context).canPop()),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || form.phase.isBusy) return;
        _back();
      },
      child: switch (_step) {
        ReportStep.photo => CameraStep(
          photos: form.photos,
          enabled: enabled,
          onTaken: _addTaken,
          onGallery: () => _addPhotos(PhotoSource.gallery),
          onRemove: _form.removePhoto,
          onNext: _next,
          onClose: _back,
          onScanCode: _applyScan,
          scannedPlace: form.roomFromScan ? placeOf(form.facility!) : null,
        ),
        ReportStep.details || ReportStep.place => _formStep(form, enabled),
      },
    );
  }

  Widget _formStep(ReportFormState form, bool enabled) {
    return Scaffold(
      backgroundColor: AppColors.mobilePageBackground,
      body: Column(
        children: [
          const RequestorHeader(),
          const SizedBox(height: 10),
          _TitleRow(onBack: form.phase.isBusy ? null : _back),
          const SizedBox(height: 4),
          _StepBar(step: _step),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(_step),
              controller: _scroll,
              padding: const EdgeInsets.only(top: 12, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _step == ReportStep.place
                    ? [
                        LocationCard(form: form),
                        if (form.phase case SubmissionFailed(:final message))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: Text(
                              message,
                              style: AppTextStyles.coordinates.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 25),
                        _SubmitButton(phase: form.phase, onPressed: _submit),
                      ]
                    : [
                        _PhotoSummary(
                          photos: form.photos,
                          onChange: enabled
                              ? () => _goTo(ReportStep.photo)
                              : null,
                        ),
                        const SizedBox(height: 14),
                        // In the Work Order Form's order (2026-12-13):
                        // the request, the problem, the date needed; then
                        // what the paper does not ask.
                        const _RequestCard(),
                        const SizedBox(height: 19),
                        _ProblemFields(
                          form: form,
                          title: _title,
                          description: _description,
                          enabled: enabled,
                          onTitle: _form.setTitle,
                          onDescription: _form.setDescription,
                        ),
                        const SizedBox(height: 10),
                        _DateNeededField(
                          day: form.dateNeeded,
                          enabled: enabled,
                          onChanged: _form.setDateNeeded,
                        ),
                        const SizedBox(height: 22),
                        _SortingFields(
                          form: form,
                          enabled: enabled,
                          onType: _form.setDamageType,
                          onUrgency: _form.setUrgency,
                        ),
                        const SizedBox(height: 25),
                        _NextButton(onPressed: enabled ? _next : null),
                        const SizedBox(height: 12),
                        const _WhatHappensNext(),
                      ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "← Report Damage". The arrow steps back a step.
class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(5, 0, 11, 0),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: onBack,
          padding: const EdgeInsets.all(8),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: SvgPicture.asset(
            'assets/icons/mobile_back.svg',
            width: 16,
            height: 16,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text('Report Damage', style: AppTextStyles.mobileScreenTitle),
        ),
      ],
    ),
  );
}

/// "Step 2 of 3 · Details" over three bars, gold up to this step.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step});

  final ReportStep step;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${step.count} · ${step.label}',
          style: AppTextStyles.coordinates.copyWith(
            color: AppColors.textStrong,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final each in ReportStep.values) ...[
              if (each != ReportStep.photo) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: each.index <= step.index
                        ? AppColors.accentGold
                        : AppColors.surfaceMuted,
                    borderRadius: AppRadius.pill,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// The photos from the first step, small, with Change to go back to the
/// camera.
class _PhotoSummary extends StatelessWidget {
  const _PhotoSummary({required this.photos, required this.onChange});

  final List<DraftPhoto> photos;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(17, 0, 10, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FormLabel(
                'Photos (${photos.length})',
                color: AppColors.textStrong,
              ),
            ),
            TextButton(onPressed: onChange, child: const Text('Change')),
          ],
        ),
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => DraftPhotoThumb(
              photo: photos[index],
              size: 56,
              label: 'Photo ${index + 1}',
            ),
          ),
        ),
      ],
    ),
  );
}

/// Next, on the Details step: the Submit button's look, with an arrow.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(11, 0, 15, 0),
    child: PressScale(
      child: SizedBox(
        height: 56,
        child: FilledButton.icon(
          onPressed: onPressed,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text('Next', style: AppTextStyles.submitLabel),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryFill,
            shape: const RoundedRectangleBorder(borderRadius: AppRadius.xLarge),
          ),
        ),
      ),
    ),
  );
}

/// WORK ORDER REQUEST (2026-12-13): the boxes at the top of GSU's Work
/// Order Form that a requester fills in by hand on paper, filled in here —
/// who is asking, and today's date. The report stores the same name and
/// the time it is sent. Department joins them once the report keeps it
/// (held back for now).
class _RequestCard extends ConsumerWidget {
  const _RequestCard();

  static final DateFormat _format = DateFormat('EEE, MMM d, y');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = switch (ref.watch(currentActorProvider)) {
      AsyncData(value: final actor?) => actor.name,
      _ => '…',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 18, 0),
      child: GoldEdgeCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        children: [
          FormLabel('Work order request', color: AppColors.textStrong),
          const SizedBox(height: 10),
          FormBoxLine(label: 'Requested by', value: name),
          const SizedBox(height: 6),
          FormBoxLine(
            label: 'Date requested',
            value: _format.format(DateTime.now()),
          ),
        ],
      ),
    );
  }
}

/// PROBLEM (2026-12-13): the Work Order Form's box, in two parts — a few
/// words (the report's title) and what is wrong (its description). The
/// printed form joins the two in its Problem box. The design drew them as
/// FACILITY / ISSUE TITLE and DAMAGE DESCRIPTION (`169:705`); the default
/// input look since 2026-12-08.
class _ProblemFields extends StatelessWidget {
  const _ProblemFields({
    required this.form,
    required this.title,
    required this.description,
    required this.enabled,
    required this.onTitle,
    required this.onDescription,
  });

  final ReportFormState form;
  final TextEditingController title;
  final TextEditingController description;
  final bool enabled;
  final ValueChanged<String> onTitle;
  final ValueChanged<String> onDescription;

  @override
  Widget build(BuildContext context) {
    final part = AppType.bodySmall.copyWith(color: AppColors.textStrong);
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormLabel('Problem', color: AppColors.textStrong),
          const SizedBox(height: 6),
          Text('In a few words: tap one, or type your own.', style: part),
          const SizedBox(height: 4),
          CommonProblemChips(
            title: form.title,
            enabled: enabled,
            onPicked: (problem) {
              title.text = problem;
              onTitle(problem);
            },
          ),
          const SizedBox(height: 4),
          TextField(
            controller: title,
            enabled: enabled,
            onChanged: onTitle,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            style: AppTextStyles.formTextArea,
            decoration: const InputDecoration(
              hintText: 'e.g., Broken Ceiling Fan',
              filled: true,
              counterText: '',
            ),
          ),
          FieldError(form.errorFor(ReportField.title), color: AppColors.error),
          const SizedBox(height: 12),
          Text("What's wrong? Say what you see and since when.", style: part),
          const SizedBox(height: 4),
          TextField(
            controller: description,
            enabled: enabled,
            onChanged: onDescription,
            minLines: 4,
            maxLines: 10,
            maxLength: 2000,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: AppTextStyles.formTextArea,
            decoration: const InputDecoration(
              hintText: "e.g., The ceiling fan won't turn on and smells like burning.",
              filled: true,
              counterText: '',
            ),
          ),
          FieldError(
            form.errorFor(ReportField.description),
            color: AppColors.error,
          ),
        ],
      ),
    );
  }
}

/// Damage type and urgency (2026-12-13): the paper form does not ask
/// them, so they come after its boxes, under a heading saying what they
/// are for. Both are the requester's suggestions; GSU decides (§1.2).
class _SortingFields extends StatelessWidget {
  const _SortingFields({
    required this.form,
    required this.enabled,
    required this.onType,
    required this.onUrgency,
  });

  final ReportFormState form;
  final bool enabled;
  final ValueChanged<DamageCategory?> onType;
  final ValueChanged<PriorityLevel> onUrgency;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(17, 0, 18, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Helps GSU sort it',
            style: AppType.label.copyWith(color: AppColors.textStrong),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Your best guess is fine: GSU confirms both.',
          style: AppType.bodySmall,
        ),
        const SizedBox(height: 12),
        FieldPair(
          left: LabelledField(
            label: 'Damage type',
            labelColor: AppColors.textStrong,
            errorColor: AppColors.error,
            field: FilterSelect<DamageCategory>(
              style: FilterSelectStyle.form,
              placeholder: 'Select Type',
              enabled: enabled,
              value: form.damageType,
              options: [
                // A suggestion, so it can be taken back.
                const FilterOption(value: null, label: 'Not sure'),
                for (final category in DamageCategory.values)
                  FilterOption(value: category, label: category.label),
              ],
              onChanged: onType,
            ),
          ),
          right: LabelledField(
            label: 'Urgency level',
            labelColor: AppColors.textStrong,
            errorColor: AppColors.error,
            error: form.errorFor(ReportField.urgency),
            field: FilterSelect<PriorityLevel>(
              style: FilterSelectStyle.form,
              placeholder: 'Select Level',
              enabled: enabled,
              value: form.urgency,
              // The design's dot (`169:701`), shown once a level is chosen.
              leading: form.urgency == null
                  ? null
                  : Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppColors.accentOlive,
                        shape: BoxShape.circle,
                      ),
                    ),
              options: [
                for (final level in PriorityLevel.values)
                  FilterOption(value: level, label: level.title),
              ],
              onChanged: (level) {
                if (level != null) onUrgency(level);
              },
            ),
          ),
        ),
      ],
    ),
  );
}

/// What happens after Submit, under Next (2026-12-13): the rest of the
/// Work Order Form in plain words — Assigned to, the work, Inspected by,
/// Conformed by.
class _WhatHappensNext extends StatelessWidget {
  const _WhatHappensNext();

  static const List<String> _steps = [
    'GSU assigns it',
    'Utility fixes it',
    'GSU inspects it',
    'you confirm and rate it',
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Semantics(
      label:
          'After you submit: ${_steps.take(3).join(', ')}, then '
          '${_steps.last}.',
      excludeSemantics: true,
      child: Text(
        'After you submit: ${_steps.join(' → ')}',
        textAlign: TextAlign.center,
        style: AppType.bodySmall,
      ),
    ),
  );
}

/// DATE NEEDED (2026-12-05), optional: GSU's job order form asks it. A
/// working day, holidays left out as in GSU's own scheduling.
class _DateNeededField extends ConsumerWidget {
  const _DateNeededField({
    required this.day,
    required this.enabled,
    required this.onChanged,
  });

  final DateTime? day;
  final bool enabled;
  final ValueChanged<DateTime?> onChanged;

  static final DateFormat _format = DateFormat('EEE, MMM d, y');

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final picked = await pickSchedulingDay(
      context,
      ref,
      initial: day,
      helpText: 'Date needed',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = day;
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormLabel('Date needed (optional)', color: AppColors.textStrong),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: enabled ? () => _pick(context, ref) : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    alignment: Alignment.centerLeft,
                  ),
                  icon: const Icon(Icons.event_rounded, size: 20),
                  label: Text(
                    chosen == null ? 'Choose a date' : _format.format(chosen),
                  ),
                ),
              ),
              if (chosen != null)
                IconButton(
                  onPressed: enabled ? () => onChanged(null) : null,
                  tooltip: 'Clear the date needed',
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Submit Report (`169:790`). While sending it carries the progress:
/// which photo is going up, filled left to right — an addition, flagged.
class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.phase, required this.onPressed});

  final SubmissionPhase phase;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final busy = phase.isBusy;
    final fraction = switch (phase) {
      SubmissionUploading(:final fraction) => fraction,
      SubmissionSaving() || SubmissionDone() => 1.0,
      _ => 0.0,
    };
    final label = switch (phase) {
      SubmissionUploading(:final current, :final total) =>
        'Uploading photo $current of $total…',
      SubmissionSaving() => 'Submitting…',
      SubmissionDone() => 'Submitted',
      _ => 'Submit Report',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 0, 15, 0),
      child: Semantics(
        button: true,
        enabled: !busy,
        label: label,
        excludeSemantics: true,
        child: PressScale(
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: AppRadius.xLarge,
              boxShadow: [
                BoxShadow(
                  color: AppColors.submitGlow,
                  offset: const Offset(0, 8),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Material(
              color: AppColors.primaryFill,
              borderRadius: AppRadius.xLarge,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: busy || phase is SubmissionDone ? null : onPressed,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (busy)
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: fraction,
                        child: const ColoredBox(color: Color(0x33FFFFFF)),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (busy)
                            const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.textOnDark,
                              ),
                            )
                          else
                            SvgPicture.asset(
                              'assets/icons/report_send.svg',
                              width: 19,
                              height: 16,
                            ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              label,
                              style: AppTextStyles.submitLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
