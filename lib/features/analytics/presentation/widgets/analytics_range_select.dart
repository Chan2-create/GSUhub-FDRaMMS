import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/enums/date_range_filter.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../analytics_providers.dart';
import 'analytics_desk_parts.dart';

/// The period Analytics covers: 7, 30 or 90 days, or all time, as the
/// Dashboard's segmented control, in the page's header (2026-12-05; it sat
/// in the top bar before). It drives every figure on the page and the
/// Export data file.
class AnalyticsRangeSelect extends ConsumerWidget {
  const AnalyticsRangeSelect({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AnalyticsSegmented<DateRangeFilter>(
        key: const ValueKey('analytics-period'),
        semanticLabel: 'Analytics period',
        value: ref.watch(analyticsRangeProvider),
        onChanged: ref.read(analyticsRangeProvider.notifier).set,
        options: [
          for (final option in DateRangeFilter.values)
            (option, analyticsRangeShort(option)),
        ],
      );
}

/// Which twelve months the monthly charts show: the last twelve, or one
/// calendar year.
class AnalyticsYearSelect extends ConsumerWidget {
  const AnalyticsYearSelect({super.key});

  static String _label(int? year) => year?.toString() ?? 'Last 12 months';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(analyticsYearProvider);
    final set = ref.read(analyticsYearProvider.notifier).set;
    final currentYear = DateTime.now().year;

    Widget option(int? year) => MenuItemButton(
      style: reportsDeskMenuItemStyle(),
      trailingIcon: selected == year
          ? ShellIcon(ShellIcons.done, size: 16, color: DashColors.focusRing)
          : const SizedBox(width: 16),
      onPressed: () => set(year),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 140),
        child: Text(_label(year)),
      ),
    );

    return MenuAnchor(
      style: barPopoverStyle(),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option(null),
              for (var year = currentYear; year >= currentYear - 5; year--)
                option(year),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'The months the monthly charts show',
        waitDuration: const Duration(milliseconds: 500),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: reportsDeskToolbarButtonStyle(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShellIcon(
                ShellIcons.calendar,
                size: 16,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 8),
              Text('Months: ${_label(selected)}'),
              const SizedBox(width: 6),
              ShellIcon(
                ShellIcons.chevronDown,
                size: 14,
                color: DashColors.toneInk(DashTone.ended),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
