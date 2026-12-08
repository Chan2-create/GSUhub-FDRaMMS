import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/routing/route_paths.dart';
import '../../../shells/mobile/mobile_title_row.dart';
import '../../../shells/requestor/requestor_shell.dart';
import '../../auth/presentation/phone_sign_out.dart';
import '../../auth/presentation/widgets/terms_notice.dart';
import '../../user_management/presentation/widgets/profile_cards.dart';
import 'support_providers.dart';

/// The faculty and staff app's Settings tab (2026-12-08), where Profile
/// was, after SmartMati: Help first, so a first-time requestor still
/// finds it a tap from the bar; then the theme; then the terms they
/// agreed to and the app's version; and Logout last.
///
/// Who the person is stays on Profile, opened from the header's avatar.
class RequestorSettingsScreen extends ConsumerWidget {
  const RequestorSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: 'Settings',
          onBack: () => context.go(RoutePaths.staffHome),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              requestorBottomInset(context),
            ),
            children: [
              _SettingsCard(
                title: 'Help',
                children: [
                  _SettingsRow(
                    key: const ValueKey('settings-help'),
                    icon: Icons.help_outline_rounded,
                    label: 'Help & FAQ',
                    detail:
                        'How to report damage, what each status means, and '
                        'who to contact',
                    onTap: () => context.push(RoutePaths.staffHelp),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const PhoneThemeCard(title: 'Appearance'),
              const SizedBox(height: 12),
              _SettingsCard(
                title: 'About',
                children: [
                  _SettingsRow(
                    key: const ValueKey('settings-terms'),
                    icon: Icons.description_outlined,
                    label: TermsNotice.title,
                    detail: TermsNotice.updated,
                    onTap: () => showTermsNotice(context, agreeable: false),
                  ),
                  _SettingsRow(
                    icon: Icons.info_outline_rounded,
                    label: 'App version',
                    detail: version ?? 'GSUhub for faculty and staff',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => confirmPhoneSignOut(context, ref),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary),
                  minimumSize: const Size.fromHeight(50),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.large,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A titled white card of rows, as Profile's sections.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadius.xLarge,
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.resting,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Semantics(
            header: true,
            child: Text(title, style: AppType.subtitle),
          ),
        ),
        for (final (index, child) in children.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              indent: 20,
              endIndent: 20,
              color: AppColors.borderSubtle,
            ),
          child,
        ],
        const SizedBox(height: 6),
      ],
    ),
  );
}

/// One row: an icon tile, what it is, a line under it, and a chevron when
/// it opens something.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.detail,
    super.key,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.surfaceSunken,
              borderRadius: AppRadius.large,
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.fieldValue),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppType.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
