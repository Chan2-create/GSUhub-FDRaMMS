import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../shell/keyboard_mode.dart';
import '../shell/shell_icon.dart';

/// One row of a dashboard list or table (2026-12-04): the whole row is
/// the button. Under the pointer it takes a quiet fill, from the keyboard
/// a ring, and either way a chevron appears at its end; both change at
/// once, so only one row is ever lit (2026-12-09). Rows sit edge to
/// edge in their surface, a hairline between them ([DashboardRows]).
class DashboardRow extends StatefulWidget {
  const DashboardRow({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
    super.key,
    this.height = DashMetrics.tableRow,
  });

  final Widget child;
  final VoidCallback onTap;

  /// What a screen reader says for the row, ending in what it opens.
  final String semanticLabel;

  /// The row's fixed height; null lets a stacked row grow to its
  /// content, with room above and below.
  final double? height;

  @override
  State<DashboardRow> createState() => _DashboardRowState();
}

class _DashboardRowState extends State<DashboardRow> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: KeyboardMode.active,
    builder: (context, keys, _) => _build(context, keyboard: keys),
  );

  // The fill and the chevron change at once, with no fade: a fade left
  // the row just left half lit while the next lit up, and two rows read
  // as chosen (2026-12-09). The ring shows only while the keyboard is in
  // use ([KeyboardMode]), so a row reached with Tab does not stay ringed
  // while the mouse lights another.
  Widget _build(BuildContext context, {required bool keyboard}) {
    final ring = _focused && keyboard && keyboardFocus;
    final active = _hovered || ring;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      // Excluding the row's text excludes its InkWell's action too.
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          highlightColor: DashColors.hoverFill,
          child: Container(
            height: widget.height,
            padding: EdgeInsetsDirectional.only(
              start: DashMetrics.cardPadding,
              end: DashMetrics.cardPadding - DashMetrics.chevronRoom / 2,
              top: widget.height == null ? DashMetrics.controlPadding : 0,
              bottom: widget.height == null ? DashMetrics.controlPadding : 0,
            ),
            color: _hovered ? DashColors.hoverFill : Colors.transparent,
            foregroundDecoration: ring
                ? BoxDecoration(
                    border: Border.all(
                      color: DashColors.focusRing,
                      width: DashMetrics.focusRing,
                    ),
                  )
                : null,
            child: Row(
              children: [
                Expanded(child: widget.child),
                SizedBox(
                  width: DashMetrics.chevronRoom,
                  child: Opacity(
                    opacity: active ? 1 : 0,
                    child: Center(
                      child: ShellIcon(
                        ShellIcons.expand,
                        size: DashMetrics.chevron,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [rows] one under another, a hairline between them and none at the
/// ends.
class DashboardRows extends StatelessWidget {
  const DashboardRows({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) Divider(height: 1, thickness: 1, color: DashColors.divider),
        rows[i],
      ],
    ],
  );
}

/// A compact empty state: one line, no picture.
class DashboardNote extends StatelessWidget {
  const DashboardNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: DashMetrics.cardPadding,
      vertical: DashMetrics.bodyGap,
    ),
    child: Text(message, style: DashText.caption),
  );
}

/// An inline error: what went wrong in a line, and Try again.
class DashboardInlineError extends StatelessWidget {
  const DashboardInlineError({required this.onRetry, super.key, this.message});

  final VoidCallback onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: DashMetrics.cardPadding,
      vertical: DashMetrics.bodyGap - 4,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message ?? 'Could not load this. Check the connection.',
            style: DashText.caption.copyWith(
              color: DashColors.toneInk(DashTone.danger),
            ),
          ),
        ),
        const SizedBox(width: DashMetrics.controlGap),
        TextButton(
          onPressed: onRetry,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            textStyle: DashText.button,
          ),
          child: const Text('Try again'),
        ),
      ],
    ),
  );
}
