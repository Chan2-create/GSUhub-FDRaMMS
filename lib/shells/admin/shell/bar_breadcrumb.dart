import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';
import 'bar_controls.dart';
import 'shell_icon.dart';

/// One step of the breadcrumb: its name, and where it leads, if anywhere.
class BarCrumb {
  const BarCrumb(this.label, [this.path]);

  final String label;

  /// Null for a step that is only a heading: the sidebar's group.
  final String? path;

  @override
  bool operator ==(Object other) =>
      other is BarCrumb && other.label == label && other.path == path;

  @override
  int get hashCode => Object.hash(label, path);
}

/// Where the page is (2026-12-04): the sidebar's group, then the module
/// and, on a record's own page, the record, each separated by a chevron,
/// and the page's own name last and strongest. The earlier steps give
/// way first when the bar is short of room; the name is cut last.
class PageBreadcrumb extends StatelessWidget {
  const PageBreadcrumb({required this.title, this.trail = const [], super.key});

  /// The page's own name.
  final String title;

  /// The steps before it.
  final List<BarCrumb> trail;

  /// Below this the bar keeps the page's name alone.
  static const double _trailRoom = BarMetrics.crumbRoom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final steps = constraints.maxWidth < _trailRoom
          ? const <BarCrumb>[]
          : trail;
      return Row(
        children: [
          for (final step in steps) ...[
            Flexible(child: _Step(step)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: BarMetrics.crumbGap),
              child: _Chevron(),
            ),
          ],
          Flexible(
            flex: 2,
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: BarText.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ShellIcon(
      ShellIcons.expand,
      size: BarMetrics.iconSmall,
      color: BarText.footnote.color!,
    ),
  );
}

/// An earlier step: a link where it leads somewhere.
class _Step extends StatelessWidget {
  const _Step(this.step);

  final BarCrumb step;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      step.label,
      style: BarText.crumb,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final path = step.path;
    if (path == null) return text;
    return Semantics(
      link: true,
      child: BarPressable(
        onPressed: () => context.go(path),
        radius: BarMetrics.rowRadius,
        builder: (context, hovered, focused) => Container(
          foregroundDecoration: focusRing(
            focused: focused,
            radius: BarMetrics.rowRadius,
            color: BarColors.focusRing,
          ),
          child: Text(
            step.label,
            style: BarText.crumb.copyWith(
              color: hovered ? BarColors.iconActive : null,
              decoration: hovered ? TextDecoration.underline : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
