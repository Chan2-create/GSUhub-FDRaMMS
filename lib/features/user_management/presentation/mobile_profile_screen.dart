import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../shells/mobile/mobile_title_row.dart';
import '../../../shells/requestor/requestor_shell.dart';
import '../../auth/presentation/phone_sign_out.dart';
import '../data/models/app_user.dart';
import 'profile_providers.dart';
import 'widgets/profile_cards.dart';

/// Profile on both phone apps: who is signed in and what their account
/// holds (Objective 3.A; drawn as a profile on 2026-11-13, where it had
/// been a name on a blank page). The Utility app's adds the theme and
/// Logout; the faculty app's, opened from the header's avatar since
/// 2026-12-08, leaves both to its Settings tab.
///
/// The manuscript gives nobody profile editing and the design draws no
/// Profile page: accounts are changed by an administrator, in User
/// Accounts (2.C), and the page says who to ask.
class MobileProfileScreen extends ConsumerWidget {
  const MobileProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The one page serves both apps; Back goes to whichever it is in.
    final inPersonnelApp = GoRouterState.of(context).matchedLocation
        .startsWith(RoutePaths.personnelProfile);
    // The faculty app opens it from the header's avatar, over the tab
    // (2026-12-08): the theme and Logout are in its Settings, so here it
    // is only who you are and what the account holds.
    final accountOnly = !inPersonnelApp;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: 'Profile',
          onBack: () {
            if (accountOnly && context.canPop()) {
              context.pop();
              return;
            }
            context.go(
              inPersonnelApp
                  ? RoutePaths.personnelDashboard
                  : RoutePaths.staffHome,
            );
          },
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
              AsyncValueView<AppUser>(
                value: ref.watch(signedInProfileProvider),
                loading: const Skeleton(
                  child: Column(
                    children: [
                      SkeletonBox(height: 180, radius: 16),
                      SizedBox(height: 16),
                      SkeletonBox(height: 140, radius: 16),
                    ],
                  ),
                ),
                onRetry: () => ref.invalidate(signedInProfileProvider),
                data: (person) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProfileHeaderCard(person: person),
                    const SizedBox(height: 12),
                    ProfileSections(
                      person: person,
                      showThemeChoice: !accountOnly,
                    ),
                  ],
                ),
              ),
              if (!accountOnly) ...[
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
            ],
          ),
        ),
      ],
    );
  }
}
