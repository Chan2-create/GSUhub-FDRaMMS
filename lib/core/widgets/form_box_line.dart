import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_typography.dart';

/// One filled-in box of GSU's Work Order Form, as the phone apps show it
/// (2026-12-13): the box's name, then what it says. Used by the faculty
/// app's Work Order Request card and the Utility app's Work Order and
/// Sign-off cards. [trailing] marks where a step stands.
class FormBoxLine extends StatelessWidget {
  const FormBoxLine({
    required this.label,
    required this.value,
    super.key,
    this.valueStyle,
    this.trailing,
  });

  final String label;
  final String value;

  /// The value's look; bold dark text by default.
  final TextStyle? valueStyle;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 116, child: Text(label, style: AppType.bodySmall)),
        Expanded(
          child: Text(
            value,
            style:
                valueStyle ??
                AppType.body.copyWith(
                  color: AppColors.textStrong,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        if (trailing case final mark?) ...[const SizedBox(width: 8), mark],
      ],
    ),
  );
}
