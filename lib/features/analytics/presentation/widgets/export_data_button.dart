import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/themed_svg.dart';
import '../analytics_export.dart';
import '../analytics_providers.dart';

/// Export Data (2.C): the Analytics period's figures and reports as CSV,
/// Excel or PDF. On the Analytics page's header since 2026-12-05 (it was
/// in the console's top bar on every page); the command palette offers
/// the same from anywhere.
class ExportDataButton extends ConsumerStatefulWidget {
  const ExportDataButton({super.key, this.iconOnly = false});

  /// The export glyph alone, where the bar is narrow.
  final bool iconOnly;

  @override
  ConsumerState<ExportDataButton> createState() => _ExportDataButtonState();
}

class _ExportDataButtonState extends ConsumerState<ExportDataButton> {
  bool _busy = false;
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final range = ref.watch(analyticsRangeProvider);
    final message =
        'Download reports for the Analytics period '
        '(${range.label.toLowerCase()}) as CSV, Excel or PDF';
    void toggle() => _menu.isOpen ? _menu.close() : _menu.open();
    final icon = SvgPicture.asset(
      colorMapper: themedSvgColors,
      'assets/icons/topbar_export.svg',
      width: widget.iconOnly ? 14 : 12,
      height: widget.iconOnly ? 14 : 12,
      colorFilter: ColorFilter.mode(
        widget.iconOnly ? AppColors.primary : AppColors.onPrimary,
        BlendMode.srcIn,
      ),
    );
    // One button, three formats (2026-12-01): the same rows in each.
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        for (final format in ExportFormat.values)
          MenuItemButton(
            onPressed: () => _export(format),
            leadingIcon: Icon(switch (format) {
              ExportFormat.csv => Icons.table_rows_rounded,
              ExportFormat.xlsx => Icons.grid_on_rounded,
              ExportFormat.pdf => Icons.picture_as_pdf_rounded,
            }, size: 18),
            child: Text('${format.label} (.${format.extension})'),
          ),
      ],
      child: widget.iconOnly
          ? IconButton(
              tooltip:
                  'Export Data: ${message[0].toLowerCase()}${message.substring(1)}',
              onPressed: _busy ? null : toggle,
              icon: icon,
            )
          : Tooltip(
              message: message,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : toggle,
                icon: icon,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Export data',
                      style: AppType.label.copyWith(color: AppColors.onPrimary),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down_rounded, size: 18),
                  ],
                ),
                style: OutlinedButton.styleFrom(
                  // The fill under white text: primary itself turns light
                  // in the dark theme (2026-12-05).
                  backgroundColor: AppColors.primaryFill,
                  foregroundColor: AppColors.onPrimary,
                  side: BorderSide(color: AppColors.primaryFill),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  minimumSize: const Size(0, 40),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.large,
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> _export(ExportFormat format) async {
    setState(() => _busy = true);
    await ref
        .read(analyticsExportControllerProvider)
        .export(context, format: format);
    if (mounted) setState(() => _busy = false);
  }
}
