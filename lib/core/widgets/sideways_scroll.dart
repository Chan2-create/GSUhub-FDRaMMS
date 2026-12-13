import 'package:flutter/material.dart';

/// [child] scrolled sideways, with its scrollbar.
///
/// The scroll view and the scrollbar share one [ScrollController]. A
/// Scrollbar given none looks for the page's primary controller, which a
/// sideways scroll is never attached to: scrolling then threw, and the
/// thumb could not be dragged (found 2026-12-13).
class SidewaysScroll extends StatefulWidget {
  const SidewaysScroll({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  State<SidewaysScroll> createState() => _SidewaysScrollState();
}

class _SidewaysScrollState extends State<SidewaysScroll> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _scroll,
    child: SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: widget.padding,
      child: widget.child,
    ),
  );
}
