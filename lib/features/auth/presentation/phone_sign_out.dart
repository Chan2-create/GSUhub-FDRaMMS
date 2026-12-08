import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/widgets/sign_out_dialog.dart';
import '../../notifications/presentation/push_coordinator.dart';
import 'auth_controller.dart';

/// Logout on the phone apps, after the person confirms: the faculty app's
/// Settings and the Utility app's Profile (2026-12-08; it was Profile's
/// alone).
Future<void> confirmPhoneSignOut(BuildContext context, WidgetRef ref) async {
  // Taken before the await: signing out moves the guard, which may replace
  // the page underneath us.
  final router = GoRouter.of(context);
  if (!await confirmSignOut(context)) return;
  // The phone's push token goes first, while the account can still clear
  // it: the next person to sign in here must not get this one's notices.
  await ref.read(pushCoordinatorProvider).signOutDevice();
  await ref.read(authControllerProvider.notifier).signOut();
  router.go(RoutePaths.staffLogin);
}
