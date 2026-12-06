import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/repository_providers.dart';
import '../data/models/support_contact.dart';
import 'support_providers.dart';
import 'widgets/settings_parts.dart';

/// Settings → Support contact (2026-12-02): who people should ask for help
/// with GSUhub. Shown in the console's footer, on its Help page, and on
/// the faculty app's Help page. Left empty until GSU gives the details.
class SupportSettingsSection extends ConsumerStatefulWidget {
  const SupportSettingsSection({super.key, this.onUnsavedChanged});

  /// Told whether the tab holds edits that are not saved.
  final ValueChanged<bool>? onUnsavedChanged;

  @override
  ConsumerState<SupportSettingsSection> createState() =>
      _SupportSettingsSectionState();
}

class _SupportSettingsSectionState extends ConsumerState<SupportSettingsSection>
    with ReportsUnsaved {
  late SupportContact _saved = ref.read(supportContactProvider);
  late final _office = TextEditingController(text: _saved.office);
  late final _phone = TextEditingController(text: _saved.phone);
  late final _email = TextEditingController(text: _saved.email);
  bool _saving = false;

  @override
  void dispose() {
    _office.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  SupportContact get _draft => SupportContact(
    office: _office.text.trim(),
    phone: _phone.text.trim(),
    email: _email.text.trim(),
  );

  bool get _valid =>
      SupportContact.problemWith(_office.text) == null &&
      SupportContact.problemWith(_phone.text) == null &&
      SupportContact.problemWith(_email.text, isEmail: true) == null;

  bool get _unsaved => _draft != _saved;

  void _discard() => setState(() {
    _office.text = _saved.office;
    _phone.text = _saved.phone;
    _email.text = _saved.email;
  });

  Future<void> _save() async {
    final draft = _draft;
    setState(() => _saving = true);
    final result = await ref
        .read(configRepositoryProvider)
        .updateSupportContact(draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.isSuccess) _saved = draft;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.fold(
            (_) => draft.isEmpty
                ? 'Support contact cleared.'
                : 'Support contact saved. The footer and both Help pages '
                      'show it now.',
            (failure) => failure.message,
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    String help,
    TextEditingController controller, {
    bool isEmail = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.text,
      autovalidateMode: AutovalidateMode.always,
      validator: (value) =>
          SupportContact.problemWith(value ?? '', isEmail: isEmail),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // A save elsewhere: follow it unless this tab holds edits.
    ref.listen(supportContactProvider, (_, contact) {
      if (!_unsaved) {
        _saved = contact;
        _discard();
      }
    });
    reportUnsaved(widget.onUnsavedChanged, unsaved: _unsaved);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'Support contact',
          description:
              'Who people should ask for help with GSUhub. It shows in the '
              "console's footer, on its Help page, and on the faculty app's "
              'Help page. Every field is optional; leave one empty rather '
              'than guess.',
          child: Column(
            children: [
              _field(
                'Office',
                'For example, the GSU office and its building.',
                _office,
              ),
              _field('Phone', 'A number people can call or text.', _phone),
              _field(
                'Email',
                'An address that is read every working day.',
                _email,
                isEmail: true,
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
