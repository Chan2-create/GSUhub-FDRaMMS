import 'package:flutter/material.dart';

import '../../../../core/utils/display_id.dart';
import '../../../work_orders/data/models/work_order.dart';

/// Which work order a tool goes out for (the GSU Administrator,
/// 2026-12-14: a checkout names the job, so GSU can see where each tool
/// was used). It opens on nothing, so the choice is made, not skipped:
/// one of [orders], or "Not for a work order". The technician's borrow
/// sheet and the console's Check out share it.
class ToolWorkOrderField extends StatelessWidget {
  const ToolWorkOrderField({
    required this.orders,
    required this.choice,
    required this.onChanged,
    super.key,
  });

  /// The technician's open work orders; null until they are known.
  final List<WorkOrder>? orders;

  /// The work order picked, [none], or null while nothing is.
  final String? choice;

  /// Null while the form is being sent, or before a technician is picked.
  final ValueChanged<String?>? onChanged;

  /// The choice that names no work order.
  static const String none = '';

  static const String noneLabel = 'Not for a work order';

  /// What the form says when nothing was picked.
  static const String ask =
      'Choose the work order the tool is for, or “$noneLabel”.';

  /// What [choice] comes to: a technician with no open work order has only
  /// [none] to choose, and a work order no longer open is not a choice.
  /// Null when the form must still ask.
  static String? settle(String? choice, List<WorkOrder>? orders) {
    if (orders == null || choice == none) return choice;
    if (orders.isEmpty) return none;
    return orders.any((order) => order.id == choice) ? choice : null;
  }

  /// The work order to save with the checkout, for a settled [choice].
  static String? idOf(String choice) => choice == none ? null : choice;

  @override
  Widget build(BuildContext context) {
    final orders = this.orders ?? const <WorkOrder>[];
    final settled = settle(choice, this.orders);
    final known = settled == none || orders.any((order) => order.id == settled);
    return DropdownButtonFormField<String>(
      // Made again once the work orders arrive, so the one it opened for
      // shows as picked.
      key: ValueKey('tool-work-order-${this.orders?.length}'),
      initialValue: known ? settled : null,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'For work order',
        hintText: 'Choose one',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: OutlineInputBorder(),
      ),
      items: [
        for (final order in orders)
          DropdownMenuItem(
            value: order.id,
            child: Text(
              '${DisplayId.workOrder(order.id)} · ${order.title}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        const DropdownMenuItem(value: none, child: Text(noneLabel)),
      ],
      onChanged: onChanged,
    );
  }
}
