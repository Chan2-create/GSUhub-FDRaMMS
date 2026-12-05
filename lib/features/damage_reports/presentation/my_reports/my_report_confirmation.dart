part of 'my_report_detail_screen.dart';

/// Why the work is paused, for a report on hold (2026-12-05): the
/// technician's reason, from the timeline row the hold wrote.
class _OnHoldCard extends ConsumerWidget {
  const _OnHoldCard({required this.report});

  final DamageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = switch (ref.watch(myReportHistoryProvider(report.id))) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <StatusChange>[],
    };
    final hold = changes
        .where(
          (change) =>
              change.event == null && change.status == ReportStatus.onHold,
        )
        .fold<StatusChange?>(
          null,
          (latest, change) =>
              latest == null || change.changedAt.isAfter(latest.changedAt)
              ? change
              : latest,
        );
    final reason = hold?.note;

    return _NoteCard(
      label: 'Work on hold',
      body: reason == null || reason.isEmpty
          ? 'The technician paused the work. It continues once what they '
                'are waiting for is ready.'
          : reason,
      quoted: reason != null && reason.isNotEmpty,
    );
  }
}

/// "Is it fixed?" (2026-12-05): GSU's "Conformed by", asked once the work
/// is signed off; afterwards, the answer. Rating waits for "fixed".
class _ConfirmationSection extends ConsumerStatefulWidget {
  const _ConfirmationSection({required this.report});

  final DamageReport report;

  @override
  ConsumerState<_ConfirmationSection> createState() =>
      _ConfirmationSectionState();
}

class _ConfirmationSectionState extends ConsumerState<_ConfirmationSection> {
  bool _busy = false;

  static final DateFormat _day = DateFormat('MMM d, y');

  DamageReport get _report => widget.report;

  Future<void> _confirmFixed() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Confirm it is fixed?'),
        content: const Text(
          'GSU records that you checked the repair and it is fixed. You can '
          'then rate the service. This cannot be changed afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text("Yes, it's fixed"),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(workflowControllerProvider)
        .confirmRepair(reportId: _report.id, fixed: true);
    if (!mounted) return;
    setState(() => _busy = false);
    _tell(switch (result) {
      Success() => 'Thank you. You can now rate the service.',
      Error(:final failure) => failure.message,
    });
  }

  Future<void> _notFixed() async {
    final photo = ValueNotifier<PickedPhoto?>(null);
    final sent = await showTextEntrySheet(
      context,
      title: 'Not fixed',
      intro:
          'Tell GSU what is still wrong. GSU is notified and can send the '
          'work back to the technician.',
      label: 'What is still wrong',
      hint: 'e.g. The light still flickers after a few minutes.',
      submitLabel: 'Send to GSU',
      extra: _NotFixedPhoto(photo: photo),
      onSubmit: (text) => ref
          .read(workflowControllerProvider)
          .confirmRepair(
            reportId: _report.id,
            fixed: false,
            reason: text,
            photo: photo.value,
          ),
    );
    photo.dispose();
    if (sent && mounted) _tell('Sent. GSU has been told it is not fixed.');
  }

  void _tell(String message) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final answer = _report.requestorConfirmation;
    final when = _report.confirmedAt;
    if (answer == RepairConfirmation.fixed) {
      final on = when == null ? '' : ' on ${_day.format(when.toLocal())}';
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: _NoteCard(
          label: _report.confirmedAutomatically
              ? 'Confirmed automatically'
              : 'You confirmed it is fixed',
          body: _report.confirmedAutomatically
              ? 'There was no answer in time, so GSUhub confirmed the repair'
                    '$on.'
              : 'You checked the repair and confirmed it$on.',
          quoted: false,
        ),
      );
    }
    if (answer == RepairConfirmation.notFixed) {
      final url = _report.confirmationPhotoUrl;
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _NoteCard(
              label: 'You said it is not fixed',
              body: _report.confirmationNote ?? '',
            ),
            const SizedBox(height: 8),
            Text(
              'GSU has been told and can send the work back to the '
              'technician.',
              style: AppTextStyles.signUpLabel,
            ),
            if (url != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ClipRRect(
                  borderRadius: AppRadius.large,
                  child: Image.network(
                    url,
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    semanticLabel: 'Your photo of what is still wrong',
                    errorBuilder: (_, _, _) => SizedBox.square(
                      dimension: 88,
                      child: ColoredBox(
                        color: AppColors.reportThumbPlaceholder,
                        child: const Icon(
                          Icons.broken_image_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    if (!_report.awaitsConfirmation) return const SizedBox.shrink();

    final days = ref
        .watch(repairConfirmationSettingsProvider)
        .autoConfirmWorkingDays;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _GoldEdgeCard(
        children: [
          Semantics(
            header: true,
            child: Text(
              'Is it fixed?',
              style: AppTextStyles.trackingSectionTitle,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'GSU has signed off the work. Check it and tell GSU whether it '
            'is fixed. With no answer in $days working '
            '${days == 1 ? 'day' : 'days'}, GSUhub confirms it for you.',
            style: AppTextStyles.trackingBody,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _notFixed,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  label: const Text('Not fixed'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _confirmFixed,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: const Text("It's fixed"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The optional photo of what is still wrong, inside the "Not fixed"
/// sheet.
class _NotFixedPhoto extends ConsumerStatefulWidget {
  const _NotFixedPhoto({required this.photo});

  final ValueNotifier<PickedPhoto?> photo;

  @override
  ConsumerState<_NotFixedPhoto> createState() => _NotFixedPhotoState();
}

class _NotFixedPhotoState extends ConsumerState<_NotFixedPhoto> {
  String? _problem;

  Future<void> _pick(PhotoSource source) async {
    final result = await ref
        .read(photoPickerServiceProvider)
        .pick(source, limit: 1);
    if (!mounted) return;
    switch (result) {
      case Error(:final failure):
        setState(() => _problem = failure.message);
      case Success(value: final picked) when picked.isNotEmpty:
        final photo = picked.first;
        setState(() {
          if (photo.sizeInBytes >= ReportFormController.maxPhotoBytes) {
            _problem = 'That photo is over 10 MB. Choose a smaller one.';
          } else {
            _problem = null;
            widget.photo.value = photo;
          }
        });
      case Success():
        break;
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.photo,
    builder: (context, photo, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        if (photo != null)
          Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.medium,
                child: Image.memory(
                  photo.bytes,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  semanticLabel: 'The photo you chose',
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: Text('Photo added')),
              TextButton(
                onPressed: () => widget.photo.value = null,
                child: const Text('Remove'),
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _pick(PhotoSource.camera),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Take a photo'),
              ),
              TextButton.icon(
                onPressed: () => _pick(PhotoSource.gallery),
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Choose a photo'),
              ),
            ],
          ),
        if (_problem case final problem?)
          Text(
            problem,
            style: AppTextStyles.signUpLabel.copyWith(color: AppColors.danger),
          ),
      ],
    ),
  );
}
