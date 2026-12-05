import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';

/// Lays the design system's first elevation ([AppShadows.rest], "the
/// sticky header once scrolled") along [child]'s top edge while the page
/// in it is scrolled down, and nothing at the top (2026-12-04): the top
/// bar keeps its 1px rule and gains a shadow only when there is content
/// under it.
///
/// Listens to the page's own scrolling (the first vertical scrollable
/// below it); only the shadow is rebuilt, never the page or the shell.
class ScrollShadowFrame extends StatefulWidget {
  const ScrollShadowFrame({required this.child, super.key});

  final Widget child;

  @override
  State<ScrollShadowFrame> createState() => _ScrollShadowFrameState();
}

class _ScrollShadowFrameState extends State<ScrollShadowFrame> {
  final ValueNotifier<bool> _scrolled = ValueNotifier(false);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth == 0 && metrics.axis == Axis.vertical) {
      _scrolled.value = metrics.pixels > metrics.minScrollExtent;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Stack(
          children: [
            Positioned.fill(child: widget.child),
            // A strip just above the edge, clipped away, whose shadow falls on
            // the page.
            Positioned(
              top: -AppSpacing.sm,
              left: 0,
              right: 0,
              height: AppSpacing.sm,
              child: IgnorePointer(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _scrolled,
                  builder: (context, scrolled, _) => scrolled
                      ? const DecoratedBox(
                          decoration: BoxDecoration(boxShadow: AppShadows.rest),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
      );
}
