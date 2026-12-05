import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/routing/route_paths.dart';
import '../../../features/settings/presentation/support_providers.dart';

/// The console's footer (2026-12-02): the version, the university, and
/// who to ask for help, as set in Settings. On a narrow window the three
/// wrap onto more lines. On a phone only the support line is kept, the
/// one with something to do, so the footer takes one line of the small
/// screen (2026-12-05).
class AdminFooter extends ConsumerWidget {
  const AdminFooter({super.key});

  static const String owner =
      '© Davao Oriental State University – General Services Unit';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final contact = ref.watch(supportContactProvider);
    final style = AppType.bodySmall;
    final phone = Breakpoints.isCompact(context);

    return DecoratedBox(
      decoration: BoxDecoration(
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
            if (!phone)
              Text(
                version == null ? 'GSUhub Admin' : 'GSUhub Admin v$version',
                style: style,
              ),
            if (!phone) Text(owner, style: style),
            if (contact.isEmpty)
              // A setting not yet made, said plainly, with the way to it:
              // a quiet caption, underlined as a link (2026-12-05; it was
              // in link colour on every page).
              TextButton(
                onPressed: () => context.go(RoutePaths.adminSettings),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  foregroundColor: AppColors.textMuted,
                  textStyle: style.copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.textFaint,
                  ),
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
