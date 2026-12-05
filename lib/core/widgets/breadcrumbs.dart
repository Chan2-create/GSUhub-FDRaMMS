import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// One step of a [Breadcrumbs] trail: a page, and its address unless it is
/// the page shown.
class Crumb {
  const Crumb(this.label, [this.path]);

  final String label;

  /// Where the step leads; null for the last step, the page itself.
  final String? path;
}

/// "Damage Reports › #DR-0012" at the top of an inner page (2026-12-01):
/// each step before the last links back to its page.
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs(this.crumbs, {super.key});

  final List<Crumb> crumbs;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Breadcrumb',
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i < crumbs.length; i++) ...[
          if (i > 0)
            ExcludeSemantics(
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ),
          _step(context, crumbs[i]),
        ],
      ],
    ),
  );

  Widget _step(BuildContext context, Crumb crumb) {
    final path = crumb.path;
    if (path == null) {
      return Text(
        crumb.label,
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    return TextButton(
      onPressed: () => context.go(path),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(crumb.label, style: AppTextStyles.linkText),
    );
  }
}
