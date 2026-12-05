import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';

/// One thing a row's ⋮ can do.
class SheetAction {
  const SheetAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.detail,
    this.destructive = false,
  });

  final String label;
  final IconData icon;

  /// Runs after the sheet has closed, with the context the sheet was
  /// opened from.
  final VoidCallback onSelected;

  /// A line under the label: what happens.
  final String? detail;

  /// Drawn in the danger colour: Remove.
  final bool destructive;
}

/// A row's actions on a phone (2026-12-05; redesign Phase 4): the ⋮ opens
/// a sheet from the bottom with the row's name and its actions, large
/// enough for a thumb, in place of a row of buttons on every row.
Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
  String? subtitle,
}) async {
  // A message still showing would sit over the sheet.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final chosen = await showModalBottomSheet<SheetAction>(
    context: context,
    showDragHandle: true,
    // As tall as its actions, scrolling on a short screen: the default
    // sheet stops at 9/16 of the screen.
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: AppType.title),
                  ),
                  if (subtitle case final line?) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(line, style: AppType.bodySmall),
                  ],
                ],
              ),
            ),
            for (final action in actions)
              ListTile(
                minTileHeight: 56,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                leading: Icon(
                  action.icon,
                  color: action.destructive
                      ? AppColors.danger
                      : AppColors.textSecondary,
                ),
                title: Text(
                  action.label,
                  style: AppType.subtitle.copyWith(
                    color: action.destructive ? AppColors.danger : null,
                  ),
                ),
                subtitle: action.detail == null
                    ? null
                    : Text(action.detail!, style: AppType.bodySmall),
                onTap: () => Navigator.of(sheet).pop(action),
              ),
          ],
        ),
      ),
    ),
  );
  chosen?.onSelected();
}

/// The ⋮ a row ends with: a 48-point target, named for the row it acts
/// on.
class RowActionsButton extends StatelessWidget {
  const RowActionsButton({
    required this.rowName,
    required this.onPressed,
    super.key,
  });

  /// "Fluke Multimeter": the button reads "Actions for Fluke Multimeter".
  final String rowName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Actions for $rowName',
    onPressed: onPressed,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    icon: Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
  );
}
