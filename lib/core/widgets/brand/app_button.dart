import 'package:material_ui/material_ui.dart';

import '../../constants/app_spacing.dart';
import '../../theme/app_type_scale.dart';
import '../../theme/brand_colors.dart';

enum AppButtonVariant {
  /// Navy, filled: the one main action in a view.
  primary,

  /// Gold, filled: the main action on a navy or indigo block.
  accent,

  /// White with a navy outline: the second action beside a primary.
  outline,

  /// Navy text on a dark block: the second action beside an accent.
  outlineOnDark,
}

/// The sign-in and landing pages' button (2026-12-04): flat brand colours,
/// 52 tall (44 when [compact]), a hover a step darker, a 2px focus ring,
/// and a spinner in place of the label while [loading], when it also
/// ignores presses.
///
/// Filled variants build a plain [FilledButton] and outlined ones an
/// [OutlinedButton], so they are found, focused and announced as buttons.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.compact = false,
    this.semanticLabel,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;

  /// Leading icon, 18px.
  final IconData? icon;
  final bool loading;

  /// Fills the width it is given.
  final bool expand;
  final bool compact;

  /// What a screen reader says, when [label] alone is not enough.
  final String? semanticLabel;

  static const double height = 52;
  static const double compactHeight = 44;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, hover, border, ring) = switch (variant) {
      AppButtonVariant.primary => (
        BrandColors.navy800,
        BrandColors.white,
        BrandColors.navy700,
        null,
        BrandColors.gold500,
      ),
      AppButtonVariant.accent => (
        BrandColors.gold500,
        BrandColors.navy950,
        BrandColors.gold300,
        null,
        BrandColors.white,
      ),
      AppButtonVariant.outline => (
        BrandColors.white,
        BrandColors.navy800,
        BrandColors.navy50,
        BrandColors.ink400,
        BrandColors.navy800,
      ),
      AppButtonVariant.outlineOnDark => (
        Colors.transparent,
        BrandColors.white,
        BrandColors.white.withValues(alpha: 0.08),
        BrandColors.white.withValues(alpha: 0.4),
        BrandColors.gold300,
      ),
    };
    final minHeight = compact ? compactHeight : height;

    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(minHeight, minHeight)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      ),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: AppRadius.large),
      ),
      elevation: const WidgetStatePropertyAll(0),
      textStyle: const WidgetStatePropertyAll(AppTypeScale.labelLarge),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      animationDuration: const Duration(milliseconds: 150),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        // While loading the button keeps its colour: a grey flash would
        // read as an error.
        if (loading) return background;
        if (states.contains(WidgetState.disabled)) return BrandColors.muted;
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return hover;
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) && !loading
            ? BrandColors.ink500
            : foreground,
      ),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: ring, width: 2);
        }
        return border == null ? null : BorderSide(color: border);
      }),
      mouseCursor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? (loading ? SystemMouseCursors.progress : SystemMouseCursors.basic)
            : SystemMouseCursors.click,
      ),
    );

    final child = AnimatedSwitcher(
      duration: const Duration(milliseconds: 150),
      child: loading
          ? SizedBox.square(
              key: const ValueKey('busy'),
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.25,
                color: foreground,
              ),
            )
          : Row(
              key: const ValueKey('label'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
    );

    final pressed = loading ? null : onPressed;
    final button = switch (variant) {
      AppButtonVariant.primary || AppButtonVariant.accent => FilledButton(
        onPressed: pressed,
        style: style,
        child: child,
      ),
      _ => OutlinedButton(onPressed: pressed, style: style, child: child),
    };

    return Semantics(
      label: semanticLabel,
      liveRegion: loading,
      child: SizedBox(
        width: expand ? double.infinity : null,
        height: minHeight,
        child: button,
      ),
    );
  }
}
