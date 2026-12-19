import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../desktop/reports_desktop_tokens.dart';

/// The pieces the report page is drawn with (2026-12-05, the
/// command-center redesign): a larger type scale than the console's
/// tables, since this page is read rather than scanned, the Dashboard's
/// card, and the console's controls for the review's form. Presentation
/// only.

const double _px = 1 / ShellMetrics.consoleScale;

/// The report page's type, sized for reading: every size here is what
/// shows on screen, the console's 0.9 scale undone.
abstract final class DetailText {
  /// The report's title: 30/38, 700.
  static TextStyle get title => DashText.pageTitle.copyWith(
    fontSize: 30 * _px,
    height: 38 / 30,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// A card's title: 19/26, 700.
  static TextStyle get cardTitle => DashText.sectionTitle.copyWith(
    fontSize: 19 * _px,
    height: 26 / 19,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// A field's name: 13/18, 600, upper case by the caller, spaced.
  static TextStyle get label => DashText.meta.copyWith(
    fontSize: 13 * _px,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.7,
    color: AppColors.textSecondary,
  );

  /// A field's value: 17/24, 500.
  static TextStyle get value => DashText.body.copyWith(
    fontSize: 17 * _px,
    height: 24 / 17,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  /// The report's own words: 17/28.
  static TextStyle get body => DashText.body.copyWith(
    fontSize: 17 * _px,
    height: 28 / 17,
    color: AppColors.textPrimary,
  );

  /// A note under a value, an explanation: 15/22, secondary.
  static TextStyle get note => DashText.body.copyWith(
    fontSize: 15 * _px,
    height: 22 / 15,
    color: AppColors.textSecondary,
  );

  /// A time, a byline: 14/20, muted.
  static TextStyle get meta => DashText.meta.copyWith(
    fontSize: 14 * _px,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: DashColors.toneInk(DashTone.ended),
  );

  /// An id: #DR-K3MPQ9.
  static TextStyle get mono => AppTextStyles.monoIdentifier.copyWith(
    fontSize: 15 * _px,
    height: 22 / 15,
    color: AppColors.textSecondary,
  );

  /// A score: 34/40.
  static TextStyle get stat =>
      DashText.kpiValue.copyWith(fontSize: 34 * _px, height: 40 / 34);
}

/// One card on the report page: the Dashboard's card, a glyph before the
/// title, the whole of its explanation, one thing at the right.
class DetailCard extends StatelessWidget {
  const DetailCard({
    required this.title,
    required this.child,
    super.key,
    this.icon,
    this.subtitle,
    this.trailing,
    this.dividerUnderHeader = false,
    this.contentPadding,
  });

  final String title;
  final IconData? icon;
  final String? subtitle;
  final Widget? trailing;
  final bool dividerUnderHeader;
  final EdgeInsetsGeometry? contentPadding;
  final Widget child;

  static const double _pad = 24 * _px;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final icon = this.icon;
    final trailing = this.trailing;
    final heading = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[DetailIcon(icon), const SizedBox(width: 12)],
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                // Level with the glyph's middle when there is no note.
                padding: EdgeInsets.only(
                  top: icon != null && subtitle == null ? 5 * _px : 0,
                ),
                child: Semantics(
                  header: true,
                  child: Text(title, style: DetailText.cardTitle),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: DetailText.note),
              ],
            ],
          ),
        ),
      ],
    );

    final header = trailing == null
        ? Align(alignment: Alignment.centerLeft, child: heading)
        : LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 520
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: heading,
                        ),
                      ),
                      const SizedBox(width: 16),
                      trailing,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [heading, const SizedBox(height: 12), trailing],
                  ),
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
        border: Border.all(color: DashColors.outline),
        boxShadow: DashShadows.rest,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius - 1),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  _pad,
                  _pad,
                  _pad,
                  dividerUnderHeader ? _pad - 4 : 0,
                ),
                child: header,
              ),
              if (dividerUnderHeader)
                Divider(height: 1, thickness: 1, color: DashColors.divider),
              Padding(
                padding:
                    contentPadding ??
                    EdgeInsets.fromLTRB(
                      _pad,
                      dividerUnderHeader ? _pad : 16 * _px,
                      _pad,
                      _pad,
                    ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card's glyph: navy on navy's lightest step.
class DetailIcon extends StatelessWidget {
  const DetailIcon(this.icon, {super.key, this.tone});

  final IconData icon;

  /// Amber, green or red in place of navy.
  final DashTone? tone;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone;
    return ExcludeSemantics(
      child: Container(
        width: 36 * _px,
        height: 36 * _px,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tone == null
              ? DashColors.filterSelected
              : DashColors.toneFill(tone),
          borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
        ),
        child: Icon(
          icon,
          size: 19 * _px,
          color: tone == null ? AppColors.primary : DashColors.toneInk(tone),
        ),
      ),
    );
  }
}

/// A tinted note: what waits, what is scheduled, what is missing.
class DetailNotice extends StatelessWidget {
  const DetailNotice({
    required this.icon,
    required this.child,
    super.key,
    this.tone = DashTone.active,
  });

  final IconData icon;
  final DashTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14 * _px),
    decoration: BoxDecoration(
      color: DashColors.toneFill(tone),
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18 * _px, color: DashColors.toneInk(tone)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DefaultTextStyle.merge(
            style: DetailText.note.copyWith(color: DashColors.toneInk(tone)),
            child: child,
          ),
        ),
      ],
    ),
  );
}

/// The console's controls for the report page's review: filled fields with
/// the Damage Reports search's corners and focus ring, segmented buttons
/// in navy with larger words, and the console's buttons. A theme, so the
/// review's form changes without each control being restyled.
class DetailFormTheme extends StatelessWidget {
  const DetailFormTheme({required this.child, super.key});

  final Widget child;

  /// A button's words: 15, 600.
  static TextStyle get _buttonText =>
      DashText.button.copyWith(fontSize: 15 * _px, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(ReportsDeskMetrics.controlRadius);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );
    final danger = DashColors.toneInk(DashTone.danger);

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: DashColors.surface,
          labelStyle: DetailText.note,
          floatingLabelStyle: DetailText.label.copyWith(
            color: AppColors.primary,
            letterSpacing: 0,
          ),
          hintStyle: DetailText.note.copyWith(
            color: DashColors.toneInk(DashTone.ended),
          ),
          helperStyle: DetailText.meta,
          border: border(DashColors.outline),
          enabledBorder: border(DashColors.outline),
          disabledBorder: border(DashColors.divider),
          focusedBorder: border(DashColors.focusRing, 1.5),
          errorBorder: border(danger),
          focusedErrorBorder: border(danger, 1.5),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size(0, 40 * _px)),
            textStyle: WidgetStatePropertyAll(
              DetailText.note.copyWith(fontWeight: FontWeight.w600),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.primaryFill
                  : DashColors.surface,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              // The chosen one first (2026-12-16): on an approved report
              // it is chosen and disabled, and faint grey on navy could not
              // be read.
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.textOnDark
                  : states.contains(WidgetState.disabled)
                  ? AppColors.textFaint
                  : AppColors.textPrimary,
            ),
            side: WidgetStatePropertyAll(BorderSide(color: DashColors.outline)),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  ReportsDeskMetrics.controlRadius,
                ),
              ),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: inventoryPrimaryButtonStyle().copyWith(
            textStyle: WidgetStatePropertyAll(_buttonText),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: reportsDeskToolbarButtonStyle().copyWith(
            textStyle: WidgetStatePropertyAll(_buttonText),
            // The toolbar's buttons are never disabled; these are, while a
            // move is being made.
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? AppColors.textFaint
                  : AppColors.textPrimary,
            ),
            iconColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? AppColors.textFaint
                  : AppColors.textSecondary,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: inventoryQuietButtonStyle().copyWith(
            textStyle: WidgetStatePropertyAll(_buttonText),
          ),
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          titleTextStyle: DetailText.value,
          subtitleTextStyle: DetailText.note,
        ),
      ),
      child: child,
    );
  }
}
