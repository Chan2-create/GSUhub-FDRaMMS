import 'package:flutter/material.dart';

import '../../../../core/constants/app_typography.dart';

/// Why GSU turns a report down: its usual reasons, or another in the
/// administrator's words (2026-12-16; typed from nothing before). The
/// requestor reads it on their report.
enum RejectReason {
  duplicate('Duplicate report', 'e.g. Same as DR-2026-0003'),
  notGsu('Not part of GSU’s work', 'e.g. Please report this to the ICT office'),
  notEnough('Not enough details', 'e.g. Which room, and what is broken?'),
  other('Other', 'Why is this report being turned down?');

  const RejectReason(this.label, this.hint);

  final String label;

  /// An example for the details box.
  final String hint;

  /// The reason as stored and shown: the choice, with any details after
  /// it; for Other, the details alone.
  String compose(String details) {
    final more = details.trim();
    if (this == RejectReason.other) return more;
    return more.isEmpty ? label : '$label: $more';
  }

  /// Whether [reason] and [details] make a reason to store: one picked,
  /// and for Other, the details that say what.
  static bool ready(RejectReason? reason, String details) =>
      reason != null &&
      (reason != RejectReason.other || details.trim().isNotEmpty);
}

/// Asks why the report is turned down. Rejection needs a reason: a
/// dismissed report with no recorded why tells the requestor nothing and
/// leaves the next reviewer guessing. The reason; null when cancelled.
Future<String?> showRejectDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const RejectDialog());

class RejectDialog extends StatefulWidget {
  const RejectDialog({super.key});

  static Key choiceKey(RejectReason reason) =>
      ValueKey('reject-${reason.name}');
  static const Key detailsKey = ValueKey('reject-details');
  static const Key confirmKey = ValueKey('reject-confirm');

  @override
  State<RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<RejectDialog> {
  final _details = TextEditingController();
  RejectReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    final other = reason == RejectReason.other;
    return AlertDialog(
      title: const Text('Reject this report'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pick a reason. The person who reported it reads it on their '
                'report.',
                style: AppType.body,
              ),
              const SizedBox(height: 8),
              RadioGroup<RejectReason>(
                groupValue: reason,
                onChanged: (picked) => setState(() => _reason = picked),
                child: Column(
                  children: [
                    for (final choice in RejectReason.values)
                      RadioListTile<RejectReason>(
                        key: RejectDialog.choiceKey(choice),
                        value: choice,
                        title: Text(choice.label),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: RejectDialog.detailsKey,
                controller: _details,
                minLines: 2,
                maxLines: 4,
                maxLength: 400,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: other ? 'Reason' : 'Details (optional)',
                  hintText: reason?.hint,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: RejectDialog.confirmKey,
          onPressed: RejectReason.ready(reason, _details.text)
              ? () => Navigator.of(context).pop(reason!.compose(_details.text))
              : null,
          child: const Text('Reject report'),
        ),
      ],
    );
  }
}
