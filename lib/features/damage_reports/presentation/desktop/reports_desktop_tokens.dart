import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';

abstract final class ReportsDeskMetrics {
  static const double _px = 1 / ShellMetrics.consoleScale;

  static const double toolbarHeight = 40 * _px;
  static const double mainActionHeight = 48 * _px;
  static const double inputHeight = 40 * _px;
  static const double filterHeight = 32 * _px;
  static const double menuItemHeight = 36 * _px;
  static const double popoverPadding = 8 * _px;
  static const double controlRadius = 12 * _px;
  static const double menuRadius = 8 * _px;
  static const double focusWidth = 2 * _px;
  static const double searchWidth = 280 * _px;
  static const double toolbarGap = 8 * _px;
  static const double sectionGap = 24 * _px;

  static const double tableHeaderHeight = 44 * _px;
  static const double tableRowHeight = 64 * _px;
  static const double tableBodyMaxHeight = 640 * _px;
  static const double tableStateHeight = 208 * _px;
  static const double tableFooterHeight = 56 * _px;
  static const double tableCellPadding = 12 * _px;
  static const double selectionColumnWidth = 48 * _px;
  static const double checkboxHitSize = 48 * _px;
  static const double reportColumnMinWidth = 320 * _px;
  static const double damageTypeColumnWidth = 128 * _px;
  static const double locationColumnWidth = 168 * _px;
  static const double assignedColumnWidth = 152 * _px;
  static const double priorityColumnWidth = 176 * _px;
  static const double statusColumnWidth = 160 * _px;
  static const double dateColumnWidth = 128 * _px;
  static const double actionsColumnWidth = 80 * _px;

  /// How narrow each column may go before the table scrolls sideways
  /// (2026-12-16), so a laptop shows the whole row and its ⋮.
  static const double reportColumnTightWidth = 224 * _px;
  static const double damageTypeColumnTightWidth = 112 * _px;
  static const double locationColumnTightWidth = 136 * _px;
  static const double assignedColumnTightWidth = 124 * _px;
  static const double priorityColumnTightWidth = 144 * _px;
  static const double statusColumnTightWidth = 158 * _px;
  static const double dateColumnTightWidth = 114 * _px;
  static const double actionsColumnTightWidth = 56 * _px;
  static const double thumbnailSize = 44 * _px;

  static const double mapHeight = 420 * _px;
  static const double mapHeightCompact = 360 * _px;
  static const double mapSideCompactHeight = 320 * _px;
  static const double mapSideWidth = 360 * _px;
  static const double mapSideBySideFrom = 1120;
  static const double mapStateHeight = 208 * _px;
}

ButtonStyle reportsDeskToolbarButtonStyle({bool selected = false}) =>
    ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
        Size(0, ReportsDeskMetrics.toolbarHeight),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (selected) return DashColors.filterSelected;
        if (states.contains(WidgetState.pressed)) {
          return DashColors.segmentSelected;
        }
        if (states.contains(WidgetState.hovered)) {
          return DashColors.hoverFill;
        }
        return DashColors.surface;
      }),
      // Greyed when it cannot be pressed (2026-12-19): Settings' Discard
      // changes, with nothing to discard, looked as pressable as ever.
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AppColors.textMuted
            : AppColors.textPrimary,
      ),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: DashColors.focusRing,
            width: ReportsDeskMetrics.focusWidth,
          );
        }
        return BorderSide(color: ReportsDeskColors.border);
      }),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ReportsDeskMetrics.controlRadius),
        ),
      ),
      textStyle: WidgetStatePropertyAll(DashText.button),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
    );

ButtonStyle reportsDeskMenuItemStyle() => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(0, ReportsDeskMetrics.menuItemHeight),
  ),
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: ReportsDeskMetrics.popoverPadding),
  ),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.hovered)
        ? ReportsDeskColors.hoverFill
        : Colors.transparent,
  ),
  foregroundColor: WidgetStatePropertyAll(AppColors.textPrimary),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ReportsDeskMetrics.menuRadius),
    ),
  ),
  side: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? BorderSide(
            color: DashColors.focusRing,
            width: ReportsDeskMetrics.focusWidth,
          )
        : const BorderSide(color: Colors.transparent),
  ),
  textStyle: WidgetStatePropertyAll(DashText.body),
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
);

abstract final class ReportsDeskColors {
  static Color get inputFill => DashColors.track;
  static Color get chipFill => DashColors.track;
  static Color get headerFill => DashColors.track;
  static Color get border => DashColors.outline;
  static Color get divider => DashColors.divider;
  static Color get hoverFill => DashColors.hoverFill;
  static Color get focus => DashColors.focusRing;
  static Color get selectedAccent => DashColors.focusRing;
  static Color get selectedRow => Color.alphaBlend(
    DashColors.focusRing.withValues(alpha: 0.06),
    DashColors.surface,
  );
}
