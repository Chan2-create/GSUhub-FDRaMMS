import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';
import '../utils/result.dart';

/// A sheet that asks for one piece of text and acts on it (2026-12-05): a
/// diagnosis, why work is on hold, why a repair is not fixed. It stays
/// open, with the reason, when the action is refused; it closes, true, once
/// it succeeds. [required]: the button waits for some text.
Future<bool> showTextEntrySheet(
  BuildContext context, {
  required String title,
  required String label,
  required String submitLabel,
  required Future<Result<void>> Function(String text) onSubmit,
  String? intro,
  String? hint,
  String? initial,
  int maxLength = 500,
  bool required = true,
  Widget? extra,
}) async {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: _TextEntry(
        title: title,
        label: label,
        submitLabel: submitLabel,
        onSubmit: onSubmit,
        intro: intro,
        hint: hint,
        initial: initial,
        maxLength: maxLength,
        required: required,
        extra: extra,
      ),
    ),
  );
  return done ?? false;
}

class _TextEntry extends StatefulWidget {
  const _TextEntry({
    required this.title,
    required this.label,
    required this.submitLabel,
    required this.onSubmit,
    required this.maxLength,
    required this.required,
    this.intro,
    this.hint,
    this.initial,
    this.extra,
  });

  final String title;
  final String label;
  final String submitLabel;
  final Future<Result<void>> Function(String text) onSubmit;
  final String? intro;
  final String? hint;
  final String? initial;
  final int maxLength;
  final bool required;
  final Widget? extra;

  @override
  State<_TextEntry> createState() => _TextEntryState();
}

class _TextEntryState extends State<_TextEntry> {
  late final _text = TextEditingController(text: widget.initial);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _ready => !widget.required || _text.text.trim().isNotEmpty;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onSubmit(_text.text.trim());
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop(true);
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(widget.title, style: AppType.title),
          ),
          if (widget.intro case final intro?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(intro, style: AppType.body),
          ],
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _text,
            enabled: !_busy,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: widget.maxLength,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
          ?widget.extra,
          if (_error case final error?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              error,
              style: AppType.bodySmall.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _busy || !_ready ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(_busy ? 'Saving…' : widget.submitLabel),
          ),
        ],
      ),
    ),
  );
}
