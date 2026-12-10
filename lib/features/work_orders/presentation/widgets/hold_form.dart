import 'package:flutter/material.dart';

import '../../../../core/constants/app_spacing.dart';

/// Why work is on hold: GSU's usual reasons, or another in the
/// technician's words (2026-12-05). The Utility app's sheet and the
/// console's dialog offer the same ones (2026-12-10).
enum HoldReason {
  parts('Parts not available'),
  equipment('Equipment not available'),
  access('Waiting for access'),
  other('Other');

  const HoldReason(this.label);

  final String label;

  /// The reason as stored and shown: the choice, with any details after
  /// it; for Other, the details alone.
  String compose(String details) {
    final more = details.trim();
    if (this == HoldReason.other) return more;
    return more.isEmpty ? label : '$label: $more';
  }

  /// Whether [reason] and [details] make a reason to store: one picked,
  /// and for Other, the details that say what.
  static bool ready(HoldReason? reason, String details) =>
      reason != null &&
      (reason != HoldReason.other || details.trim().isNotEmpty);
}

/// The reasons to pick from and the details box under them; the details
/// are required for Other. The sheet or dialog around it keeps the state
/// and the button.
class HoldReasonFields extends StatelessWidget {
  const HoldReasonFields({
    required this.reason,
    required this.onReason,
    required this.details,
    required this.onDetailsChanged,
    this.enabled = true,
    super.key,
  });

  final HoldReason? reason;
  final ValueChanged<HoldReason?> onReason;
  final TextEditingController details;
  final VoidCallback onDetailsChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final other = reason == HoldReason.other;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RadioGroup<HoldReason>(
          groupValue: reason,
          onChanged: (picked) {
            if (enabled) onReason(picked);
          },
          child: Column(
            children: [
              for (final choice in HoldReason.values)
                RadioListTile<HoldReason>(
                  key: ValueKey('hold-${choice.name}'),
                  value: choice,
                  title: Text(choice.label),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hold-details'),
          controller: details,
          enabled: enabled,
          minLines: 2,
          maxLines: 4,
          maxLength: 400,
          onChanged: (_) => onDetailsChanged(),
          decoration: InputDecoration(
            labelText: other ? 'What is it waiting for?' : 'Details (optional)',
            hintText: other
                ? 'e.g. The room is locked until the exam ends'
                : 'e.g. A replacement ballast from the supplier',
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}
