import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Opens a compact, card-sized date-range popup on desktop/tablet windows
/// instead of Material's default full-screen web modal, while staying
/// full-screen on phone widths (`< 520px`).
///
/// [saveText] names the button that confirms the range: "Save" unless
/// given; the dashboard's says "View" (2026-12-11), since choosing days
/// there shows them rather than storing anything.
Future<DateTimeRange?> showCompactDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  String? helpText,
  String? saveText,
}) => showDateRangePicker(
  context: context,
  firstDate: firstDate,
  lastDate: lastDate,
  initialDateRange: initialDateRange,
  helpText: helpText,
  saveText: saveText,
  builder: (context, child) {
    if (child == null) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    if (size.width < 520) return child;

    final width = (size.width - 48).clamp(320.0, 400.0);
    final height = (size.height - 64).clamp(400.0, 560.0);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: height),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F0F172A),
                offset: Offset(0, 12),
                blurRadius: 32,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(size: Size(width, height)),
              child: Theme(
                data: Theme.of(context).copyWith(
                  datePickerTheme: DatePickerThemeData(
                    backgroundColor: AppColors.surface,
                    surfaceTintColor: Colors.transparent,
                    headerBackgroundColor: AppColors.surfaceMuted,
                    headerForegroundColor: AppColors.textPrimary,
                    rangePickerBackgroundColor: AppColors.surface,
                    rangePickerSurfaceTintColor: Colors.transparent,
                    rangePickerHeaderBackgroundColor: AppColors.surfaceMuted,
                    rangePickerHeaderForegroundColor: AppColors.textPrimary,
                    rangeSelectionBackgroundColor: AppColors.primary.withValues(
                      alpha: 0.14,
                    ),
                    dayForegroundColor: WidgetStateProperty.resolveWith((
                      states,
                    ) {
                      if (states.contains(WidgetState.selected)) {
                        return AppColors.textOnDark;
                      }
                      return null;
                    }),
                    dayBackgroundColor: WidgetStateProperty.resolveWith((
                      states,
                    ) {
                      if (states.contains(WidgetState.selected)) {
                        return AppColors.primaryFill;
                      }
                      return null;
                    }),
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  },
);
