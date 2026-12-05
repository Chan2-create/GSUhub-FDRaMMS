import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_text_styles.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/utils/account_validation.dart';
import '../../../core/utils/result.dart';

/// Change password, from the header's account menu (2026-12-01).
///
/// The current password, then the new one twice, held to the app's
/// password policy as the person types ([PasswordPolicy]: 8 to 12
/// characters with an uppercase letter, a lowercase letter, a number and
/// a special character). The change signs in again with the current
/// password first ([AuthService.changePassword]), so a wrong one changes
/// nothing, and says so.
Future<void> showChangePasswordDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _ChangePasswordDialog(),
);

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(authServiceProvider)
        .changePassword(
          currentPassword: _current.text,
          newPassword: _next.text,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password changed. Use the new one next time you sign in.',
            ),
          ),
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    suffixIcon: IconButton(
      tooltip: _hidden ? 'Show passwords' : 'Hide passwords',
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change password'),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _form,
        // Checked while typing, once a field has been touched.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('current-password'),
              controller: _current,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.password],
              decoration: _decoration('Current password'),
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Enter your current password.' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('new-password'),
              controller: _next,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.newPassword],
              maxLength: PasswordPolicy.maxLength,
              decoration: _decoration('New password'),
              validator: (value) {
                final password = value ?? '';
                if (password.isNotEmpty && password == _current.text) {
                  return 'Choose a password different from the current one.';
                }
                return PasswordPolicy.validate(password);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey('repeat-password'),
              controller: _again,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.newPassword],
              decoration: _decoration('New password again'),
              validator: (value) => value != _next.text
                  ? 'The two new passwords do not match.'
                  : null,
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Changing…' : 'Change password'),
      ),
    ],
  );
}
