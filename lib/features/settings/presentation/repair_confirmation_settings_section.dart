import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../../classification/data/models/repair_confirmation_settings.dart';
import '../../classification/presentation/classification_providers.dart';
import 'widgets/settings_parts.dart';

/// Settings → Repair confirmation (2026-12-05): after how many working days
/// a repair the requestor has not answered for confirms itself.
class RepairConfirmationSettingsSection extends ConsumerStatefulWidget {
  const RepairConfirmationSettingsSection({super.key, this.onUnsavedChanged});

  /// Told whether the tab holds edits that are not saved.
  final ValueChanged<bool>? onUnsavedChanged;

  @override
  ConsumerState<RepairConfirmationSettingsSection> createState() =>
      _RepairConfirmationSettingsSectionState();
}

class _RepairConfirmationSettingsSectionState
    extends ConsumerState<RepairConfirmationSettingsSection>
    with ReportsUnsaved {
  late RepairConfirmationSettings _saved = ref.read(
    repairConfirmationSettingsProvider,
  );
  late final _days = TextEditingController(
    text: '${_saved.autoConfirmWorkingDays}',
  );
  bool _saving = false;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  RepairConfirmationSettings? get _draft =>
      RepairConfirmationSettings.problemWith(_days.text) == null
      ? RepairConfirmationSettings(
          autoConfirmWorkingDays: int.parse(_days.text.trim()),
        )
      : null;

  bool get _unsaved => _draft != _saved;

  void _discard() =>
      setState(() => _days.text = '${_saved.autoConfirmWorkingDays}');

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null) return;
    setState(() => _saving = true);
    final result = await ref
        .read(configRepositoryProvider)
        .updateRepairConfirmationSettings(draft);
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
                'Saved. Unanswered repairs confirm themselves after '
                '${draft.autoConfirmWorkingDays} working '
                '${draft.autoConfirmWorkingDays == 1 ? 'day' : 'days'}.',
            (failure) => failure.message,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A save elsewhere: follow it unless this tab holds edits.
    ref.listen(repairConfirmationSettingsProvider, (_, settings) {
      if (!_unsaved) {
        _saved = settings;
        _discard();
      }
    });
    reportUnsaved(widget.onUnsavedChanged, unsaved: _unsaved);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Repair confirmation',
          description:
              'Once GSU signs the work off, the requestor confirms whether '
              'it is fixed ("Conformed by" on the job order form) before '
              'rating it. Not fixed tells GSU, who can reopen the work. With '
              'no answer, the repair confirms itself after this many working '
              'days, and its timeline says it was automatic.',
          child: TextFormField(
            controller: _days,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autovalidateMode: AutovalidateMode.always,
            validator: (value) =>
                RepairConfirmationSettings.problemWith(value ?? ''),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Confirm automatically after',
              helperText:
                  'From the day the work was signed off. Saturdays, Sundays '
                  'and the holidays in Settings are skipped.',
              suffixText: 'working days',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SettingsSaveBar(
          state: _unsaved ? SettingsSaveState.unsaved : SettingsSaveState.saved,
          canDiscard: _unsaved && !_saving,
          onDiscard: _discard,
          canSave: _unsaved && _draft != null && !_saving,
          onSave: _save,
          saving: _saving,
        ),
      ],
    );
  }
}
