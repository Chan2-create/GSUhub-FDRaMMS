import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import 'motion.dart';

/// How an [AppCard] sits on the page (2026-12-05).
enum AppCardTone {
  /// White (or the dark surface), a hairline border, a resting shadow:
  /// most cards.
  plain,

  /// A border and no shadow: cards inside cards, quiet panels.
  outlined,

  /// The brand's faint tint: a highlight, a "for you" panel.
  tinted,

  /// Recessed below the page: a filter strip, a Kanban column.
  sunken,
}

/// The one card surface (2026-12-05; docs/design_system.md): what
/// `SectionCard`, `PersonnelCard`, `StatCard` and the rest are drawn on.
///
/// [accent] draws a coloured edge down the left: for a card that needs the
/// person (a request waiting on them, an overdue job), never decoration.
/// [onTap] makes the whole card a button, with hover, press and keyboard
/// focus; it lifts a little on hover, unless motion is reduced.
class AppCard extends StatefulWidget {
  const AppCard({
    required this.child,
    super.key,
    this.tone = AppCardTone.plain,
    this.padding = AppSpacing.card,
    this.accent,
    this.onTap,
    this.semanticLabel,
    this.clip = false,
  });

  final Widget child;
  final AppCardTone tone;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final VoidCallback? onTap;

  /// What a screen reader says for a tappable card.
  final String? semanticLabel;

  /// Clip the child to the card's corners: a table, a photo.
  final bool clip;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tone = widget.tone;
    final background = switch (tone) {
      AppCardTone.plain || AppCardTone.outlined => AppColors.surface,
      AppCardTone.tinted => AppColors.primaryTint,
      AppCardTone.sunken => AppColors.surfaceSunken,
    };
    final borderColor = switch (tone) {
      AppCardTone.tinted => AppColors.primaryTintStrong,
      AppCardTone.sunken => AppColors.borderSubtle,
      _ => AppColors.border,
    };
    final lifted = widget.onTap != null && _hovered;
    final shadows = tone == AppCardTone.plain
        ? (lifted ? AppShadows.raised : AppShadows.resting)
        : const <BoxShadow>[];

    Widget content = Padding(padding: widget.padding, child: widget.child);
    final accent = widget.accent;
    if (accent != null) {
      content = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(child: content),
          ],
        ),
      );
    }

    final card = AnimatedContainer(
      duration: motionDuration(context, AppMotion.fast),
      curve: AppMotion.enter,
      clipBehavior: widget.clip || accent != null ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.large,
        border: Border.all(
          color: lifted ? AppColors.borderStrong : borderColor,
        ),
        boxShadow: shadows,
      ),
      child: content,
    );

    final tap = widget.onTap;
    if (tap == null) return card;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadius.large,
          child: InkWell(
            onTap: tap,
            borderRadius: AppRadius.large,
            child: card,
          ),
        ),
      ),
    );
  }
}

/// An icon on a tinted rounded square (2026-12-05): a card's or a row's
/// mark. [color] tints both the icon and, faintly, its ground.
class IconTile extends StatelessWidget {
  const IconTile({required this.icon, super.key, this.color, this.size = 40});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? AppColors.primary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ink.withValues(
            alpha: AppColors.brightness == Brightness.dark ? 0.18 : 0.1,
          ),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(icon, size: size * 0.5, color: ink),
      ),
    );
  }
}
