import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../classification/data/models/stuck_report_limits.dart';
import '../../damage_reports/presentation/stuck_providers.dart';
import 'widgets/settings_parts.dart';

/// Settings → Stuck reports (2026-12-01): how many working days a report
/// may wait in one status before the console flags it, with a badge on
/// its row in Damage Reports and a count on the dashboard.
class StuckSettingsSection extends ConsumerStatefulWidget {
  const StuckSettingsSection({super.key, this.onUnsavedChanged});

  /// Told whether the tab holds edits that are not saved.
  final ValueChanged<bool>? onUnsavedChanged;

  @override
  ConsumerState<StuckSettingsSection> createState() =>
      _StuckSettingsSectionState();
}

class _StuckSettingsSectionState extends ConsumerState<StuckSettingsSection>
    with ReportsUnsaved {
  late StuckReportLimits _saved = ref.read(stuckLimitsProvider);
  late final _pending = TextEditingController(text: '${_saved.pendingDays}');
  late final _review = TextEditingController(text: '${_saved.underReviewDays}');
  late final _assigned = TextEditingController(text: '${_saved.assignedDays}');
  bool _saving = false;

  @override
  void dispose() {
    _pending.dispose();
    _review.dispose();
    _assigned.dispose();
    super.dispose();
  }

  List<TextEditingController> get _fields => [_pending, _review, _assigned];

  bool get _valid => _fields.every(
    (field) => StuckReportLimits.problemWith(field.text) == null,
  );

  StuckReportLimits? get _draft => _valid
      ? StuckReportLimits(
          pendingDays: int.parse(_pending.text.trim()),
          underReviewDays: int.parse(_review.text.trim()),
          assignedDays: int.parse(_assigned.text.trim()),
        )
      : null;

  bool get _unsaved => _draft != _saved;

  void _discard() => setState(() {
    _pending.text = '${_saved.pendingDays}';
    _review.text = '${_saved.underReviewDays}';
    _assigned.text = '${_saved.assignedDays}';
  });

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null) return;
    setState(() => _saving = true);
    final result = await ref
        .read(configRepositoryProvider)
        .updateStuckReportLimits(draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.isSuccess) _saved = draft;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.fold(
            (_) =>
                'Stuck-report limits saved. The badges and the '
                "dashboard's count follow them now.",
            (failure) => failure.message,
          ),
        ),
      ),
    );
  }

  Widget _field(String label, String help, TextEditingController controller) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autovalidateMode: AutovalidateMode.always,
          validator: (value) => StuckReportLimits.problemWith(value ?? ''),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            helperText: help,
            suffixText: 'working days',
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // A save elsewhere (another tab, another administrator): follow it
    // unless this tab holds edits.
    ref.listen(stuckLimitsProvider, (_, limits) {
      if (!_unsaved) {
        _saved = limits;
        _discard();
      }
    });
    reportUnsaved(widget.onUnsavedChanged, unsaved: _unsaved);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Stuck reports',
          description:
              'How long a report may wait in one status before it is '
              'flagged Stuck on Damage Reports and counted on the dashboard. '
              'Working days only: Saturdays, Sundays and the holidays in '
              'Settings are skipped. Work In Progress is flagged once its '
              'schedule date has passed. Nothing changes a report; it is '
              'a warning.',
          child: Column(
            children: [
              _field(
                'Pending for more than',
                'From the day the report was filed.',
                _pending,
              ),
              _field(
                'Under Review with no change for more than',
                'From the last change to the report.',
                _review,
              ),
              _field(
                'Assigned, work not started, for more than',
                'From the day the work order was made.',
                _assigned,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SettingsSaveBar(
          state: _unsaved ? SettingsSaveState.unsaved : SettingsSaveState.saved,
          canDiscard: _unsaved && !_saving,
          onDiscard: _discard,
          canSave: _unsaved && _valid && !_saving,
          onSave: _save,
          saving: _saving,
        ),
      ],
    );
  }
}
