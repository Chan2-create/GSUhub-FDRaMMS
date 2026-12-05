import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// The end of a table row in the console (§34): a **View** button, then
/// one ⋮ menu with what else the row can do. The Damage Reports and Work
/// Order tables share these, so a row reads the same on both.

/// Opens the row's detail page.
class RowViewButton extends StatelessWidget {
  const RowViewButton({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.primary,
      backgroundColor: AppColors.primary.withValues(alpha: 0.06),
      side: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      minimumSize: const Size(50, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
    child: Text(
      'View',
      style: AppTextStyles.rowActionText.copyWith(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// The row's ⋮: [tooltip] names the row ("Actions for #REP-12"), so a
/// screen reader, and a test, can tell one row's menu from another's.
class RowMenuButton<T> extends StatelessWidget {
  const RowMenuButton({
    required this.tooltip,
    required this.items,
    required this.onSelected,
    super.key,
  });

  final String tooltip;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: tooltip,
    icon: Icon(Icons.more_vert, size: 20, color: AppColors.iconMuted),
    position: PopupMenuPosition.under,
    // Sized to the row, not to a 48 px touch target that would make
    // every row taller than its text.
    style: IconButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(32, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    onSelected: onSelected,
    itemBuilder: (context) => items,
  );
}

/// One line of a row's menu: what it does and, when the row cannot do it
/// now, why not, in a caption under the name. A disabled entry with no
/// reason would leave the administrator guessing.
class RowMenuEntry extends StatelessWidget {
  const RowMenuEntry(this.label, {this.reason, super.key});

  final String label;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final reason = this.reason;
    if (reason == null) return Text(label);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Text(reason, style: AppTextStyles.tableCellCaption),
        ),
      ],
    );
  }
}
