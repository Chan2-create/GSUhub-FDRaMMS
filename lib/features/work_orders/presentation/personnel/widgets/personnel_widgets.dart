import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_typography.dart';
import '../../../../../core/di/service_providers.dart';
import '../../../../../core/enums/priority_level.dart';
import '../../../../../core/enums/work_order_status.dart';
import '../../../../../core/services/photo_picker_service.dart';
import '../../../../../core/utils/result.dart';
import '../../../../../core/widgets/status_chip.dart';

/// Building blocks the personnel pages share (Objective 5; Figures 24–25).

/// The Utility app's card (2026-12-05: the design system's card): the
/// surface, a hairline border, a resting shadow and, for a card that needs
/// the technician, a coloured left edge.
class PersonnelCard extends StatelessWidget {
  const PersonnelCard({
    required this.child,
    super.key,
    this.edge,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final Color? edge;

  /// A ground of its own; the surface by default.
  final Color? color;

  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final edgeColor = edge;
    final fill = color;
    Widget content = Padding(padding: padding, child: child);
    if (edgeColor != null) {
      content = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: edgeColor),
            Expanded(child: content),
          ],
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.large,
        boxShadow: fill == null ? AppShadows.resting : null,
      ),
      child: Material(
        color: fill ?? AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.large,
          side: BorderSide(color: AppColors.border),
        ),
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Small capitals on a pill: a damage type, a priority, a stock level.
class PersonnelChip extends StatelessWidget {
  const PersonnelChip(
    this.label, {
    super.key,
    this.background,
    this.foreground,
    this.icon,
  });

  final String label;

  /// Its ground and ink; neutral by default.
  final Color? background;
  final Color? foreground;

  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ink = foreground ?? AppColors.textSecondary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background ?? AppColors.surfaceControl,
        borderRadius: AppRadius.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final glyph?) ...[
              ExcludeSemantics(child: Icon(glyph, size: 13, color: ink)),
              const SizedBox(width: 4),
            ],
            // Wraps when the room is narrow, as the chip always did.
            Flexible(
              child: Text(
                label.toUpperCase(),
                style: AppType.caps.copyWith(color: ink, letterSpacing: 0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A work order's priority as Figure 25 words it: "HIGH PRIORITY" in red
/// for high and critical, "STANDARD" otherwise.
class PriorityTag extends StatelessWidget {
  const PriorityTag(this.priority, {super.key});

  final PriorityLevel priority;

  static bool isUrgent(PriorityLevel priority) =>
      priority == PriorityLevel.high || priority == PriorityLevel.critical;

  @override
  Widget build(BuildContext context) => isUrgent(priority)
      ? PersonnelChip(
          priority == PriorityLevel.critical ? 'Critical' : 'High priority',
          background: AppColors.dangerFill,
          foreground: AppColors.danger,
          icon: Icons.priority_high_rounded,
        )
      : const PersonnelChip('Standard');
}

/// How the personnel app names a work order's status.
String workStatusLabel(WorkOrderStatus status) => switch (status) {
  WorkOrderStatus.pending => 'Pending',
  WorkOrderStatus.inProgress => 'In progress',
  WorkOrderStatus.onHold => 'On hold',
  WorkOrderStatus.forReview => 'Awaiting sign-off',
  WorkOrderStatus.completed => 'Completed',
};

/// The dot colour for a work order's status: the status's own colour,
/// the same as its chip in the console (2026-12-01).
Color workStatusColor(WorkOrderStatus status) =>
    StatusLook.ofWorkOrder(status).ink;

/// "Upload Proof" — the outlined gold button on a task (Figure 24).
class UploadProofButton extends StatelessWidget {
  const UploadProofButton({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  // The theme's outlined button (2026-12-05), 48 tall for a thumb.
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.upload_rounded, size: 18),
    label: const Text('Upload Proof'),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
    ),
  );
}

/// A section heading with an optional action on the right.
class PersonnelSectionTitle extends StatelessWidget {
  const PersonnelSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, style: AppType.title),
        ),
      ),
      ?trailing,
    ],
  );
}

/// Asks camera or gallery, then picks up to [limit] photos. Null when the
/// person backed out; a failure (a refused permission) is shown here.
Future<List<PickedPhoto>?> pickPhotos(
  BuildContext context,
  WidgetRef ref, {
  required int limit,
}) async {
  // A message still showing would sit over the choices (2026-12-16).
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final source = await showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Take photo'),
            onTap: () => Navigator.of(context).pop(PhotoSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.of(context).pop(PhotoSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  final picked = await ref
      .read(photoPickerServiceProvider)
      .pick(source, limit: limit);
  if (!context.mounted) return null;
  switch (picked) {
    case Success(:final value):
      return value.isEmpty ? null : value;
    case Error(:final failure):
      showPersonnelMessage(context, failure.message, isError: true);
      return null;
  }
}

/// A snackbar, red for a failure.
void showPersonnelMessage(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : null,
      ),
    );
}

/// Shows [result]'s failure, or [success] when given.
bool reportOutcome(
  BuildContext context,
  Result<void> result, {
  String? success,
}) {
  if (!context.mounted) return false;
  switch (result) {
    case Success():
      if (success != null) showPersonnelMessage(context, success);
      return true;
    case Error(:final failure):
      showPersonnelMessage(context, failure.message, isError: true);
      return false;
  }
}
