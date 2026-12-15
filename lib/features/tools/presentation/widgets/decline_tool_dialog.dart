import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_typography.dart';
import '../../../inventory/presentation/inventory_controller.dart';
import '../../../inventory/presentation/widgets/inventory_widgets.dart';
import '../../data/models/tool_request.dart';

/// The × beside Confirm on a tool's line (the GSU Administrator,
/// 2026-12-16): a checkout is declined with a reason the technician
/// reads; a return is said not to have been received yet. Until then one
/// button, "Not handed over", did both, and said neither.

/// Why GSU declines a technician's request for a tool.
enum DeclineToolReason {
  needed('Needed for another job', 'e.g. The pump repair this afternoon'),
  unavailable('Tool is not available', 'e.g. It is already promised'),
  problem('Tool has a problem', 'e.g. The battery does not charge'),
  mistake('Asked by mistake', 'e.g. They meant the other drill'),
  other('Other', 'Why can they not take the tool?');

  const DeclineToolReason(this.label, this.hint);

  final String label;

  /// An example for the details box.
  final String hint;

  /// The reason as stored and shown: the choice, with any details after
  /// it; for Other, the details alone.
  String compose(String details) {
    final more = details.trim();
    if (this == DeclineToolReason.other) return more;
    return more.isEmpty ? label : '$label: $more';
  }

  /// Whether [reason] and [details] make a reason to send: one picked,
  /// and for Other, the details that say what.
  static bool ready(DeclineToolReason? reason, String details) =>
      reason != null &&
      (reason != DeclineToolReason.other || details.trim().isNotEmpty);
}

/// Asks why, and declines the checkout [request] the technician scanned
/// for. The tool goes back on the shelf; the technician reads the reason.
Future<void> showDeclineCheckoutDialog(
  BuildContext context,
  WidgetRef ref,
  ToolRequest request, {
  String? technicianName,
}) async {
  final who = technicianName ?? 'the technician';
  final reason = await showDialog<String>(
    context: context,
    builder: (_) => DeclineToolDialog(technician: who, tool: request.toolName),
  );
  if (reason == null || !context.mounted) return;
  final result = await ref
      .read(inventoryControllerProvider)
      .rejectToolHandover(request.id, reason: reason);
  if (context.mounted) {
    showInventoryOutcome(
      context,
      result,
      'Declined $who’s request for ${request.toolName}. They are told why.',
    );
  }
}

/// Says the tool in the return [request] has not been received yet. It
/// stays on loan to the technician, who hands it in and scans it again.
Future<void> showNotReceivedDialog(
  BuildContext context,
  WidgetRef ref,
  ToolRequest request, {
  String? technicianName,
}) async {
  final who = technicianName ?? 'the technician';
  final tool = request.toolName;
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Haven’t received $tool yet?'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Text(
          'It stays under $who’s name. They are told to bring it to GSU and '
          'scan it again.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Go back'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Not received yet'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  final result = await ref
      .read(inventoryControllerProvider)
      .rejectToolHandover(request.id);
  if (context.mounted) {
    showInventoryOutcome(
      context,
      result,
      '$tool is still with $who. They are told to bring it in.',
    );
  }
}

/// The reasons to pick from. Pops the reason to send; null when the
/// request is kept.
class DeclineToolDialog extends StatefulWidget {
  const DeclineToolDialog({
    required this.technician,
    required this.tool,
    super.key,
  });

  final String technician;
  final String tool;

  static Key choiceKey(DeclineToolReason reason) =>
      ValueKey('decline-tool-${reason.name}');
  static const Key detailsKey = ValueKey('decline-tool-details');
  static const Key confirmKey = ValueKey('decline-tool-confirm');

  @override
  State<DeclineToolDialog> createState() => _DeclineToolDialogState();
}

class _DeclineToolDialogState extends State<DeclineToolDialog> {
  final _details = TextEditingController();
  DeclineToolReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    final other = reason == DeclineToolReason.other;
    return AlertDialog(
      title: Text('Decline ${widget.technician}’s request for ${widget.tool}?'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pick a reason. ${widget.technician} reads it in the app, and '
                '${widget.tool} goes back on the shelf.',
                style: AppType.body,
              ),
              const SizedBox(height: 8),
              RadioGroup<DeclineToolReason>(
                groupValue: reason,
                onChanged: (picked) => setState(() => _reason = picked),
                child: Column(
                  children: [
                    for (final choice in DeclineToolReason.values)
                      RadioListTile<DeclineToolReason>(
                        key: DeclineToolDialog.choiceKey(choice),
                        value: choice,
                        title: Text(choice.label),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: DeclineToolDialog.detailsKey,
                controller: _details,
                minLines: 2,
                maxLines: 3,
                // With the reason before it, within the 300 the database
                // keeps.
                maxLength: 250,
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
          child: const Text('Keep the request'),
        ),
        FilledButton(
          key: DeclineToolDialog.confirmKey,
          onPressed: DeclineToolReason.ready(reason, _details.text)
              ? () => Navigator.of(context).pop(reason!.compose(_details.text))
              : null,
          child: const Text('Decline'),
        ),
      ],
    );
  }
}
