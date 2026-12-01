import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/routing/route_paths.dart';
import '../../../features/settings/presentation/support_providers.dart';

/// The console's footer (2026-12-02): the version, the university, and
/// who to ask for help, as set in Settings. On a narrow window the three
/// wrap onto more lines.
class AdminFooter extends ConsumerWidget {
  const AdminFooter({super.key});

  static const String owner =
      '© Davao Oriental State University – General Services Unit';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final contact = ref.watch(supportContactProvider);
    const style = AppTextStyles.bodySmall;

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              version == null ? 'GSUhub Admin' : 'GSUhub Admin v$version',
              style: style,
            ),
            const Text(owner, style: style),
            if (contact.isEmpty)
              // A setting not yet made, said plainly, with the way to it.
              TextButton(
                onPressed: () => context.go(RoutePaths.adminSettings),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  textStyle: style,
                ),
                child: const Text(
                  'Support contact not set yet: add it in Settings',
                ),
              )
            else
              SelectableText('Support: ${contact.summary}', style: style),
          ],
        ),
      ),
    );
  }
}
