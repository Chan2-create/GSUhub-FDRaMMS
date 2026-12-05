import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';
import 'shell_icon.dart';

/// A group's heading in the sidebar: "Overview", "Management", "System",
/// in sentence case with space above and no rule.
///
/// The heading keeps its height folded, empty, so no row moves up or down
/// while the sidebar changes width.
class SidebarSection extends StatelessWidget {
  const SidebarSection({
    required this.label,
    required this.labelOpacity,
    this.showLabel = true,
    this.first = false,
    super.key,
  });

  final String label;
  final Animation<double> labelOpacity;
  final bool showLabel;

  /// The first group, right under the search: less space above it.
  final bool first;

  /// Where a label starts: in line with the item icons.
  static const double labelStart =
      ShellMetrics.itemInset + ShellMetrics.itemPadding;

  static const double height =
      ShellMetrics.sectionGap +
      ShellMetrics.sectionLine +
      ShellMetrics.sectionBelow;

  /// The first group's heading.
  static const double firstHeight =
      SidebarMetrics.firstSectionGap +
      ShellMetrics.sectionLine +
      ShellMetrics.sectionBelow;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: first ? firstHeight : height,
    child: showLabel
        ? Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Padding(
              padding: const EdgeInsets.only(bottom: ShellMetrics.sectionBelow),
              child: SidebarReveal(
                openWidth: ShellMetrics.sidebarWidth,
                opacity: labelOpacity,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: labelStart),
                  child: Semantics(
                    header: true,
                    child: Text(
                      label,
                      style: SidebarText.section,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          )
        : null,
  );
}
