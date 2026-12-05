import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/service_providers.dart';
import '../../core/utils/initials.dart';
import '../../core/utils/result.dart';
import '../../features/user_management/presentation/profile_providers.dart';

/// Who is signed in to the console, as the frame shows them: the
/// sidebar's user block and the header's account menu (2026-12-04).
///
/// One source, so the two can no longer disagree: the sidebar took the
/// first two letters of the name ("Christian Ranque" read "CH") where the
/// header took the first and last names' initials ("CR"), and the sidebar
/// named every account "System Administrator" where the header read the
/// role on file.
@immutable
class ConsoleAccount {
  const ConsoleAccount({
    required this.name,
    required this.email,
    required this.role,
    this.initials,
  });

  /// The name on file; before the profile arrives, the address's local
  /// part.
  final String name;
  final String email;

  /// The role's label, or empty when none is known yet.
  final String role;

  /// [initialsOf] the name on file; null while there is no profile, where
  /// the avatar shows the generic figure rather than an address's letters.
  final String? initials;

  /// Name, address and role on their own lines, for a tooltip.
  String get whole =>
      [name, if (email.isNotEmpty) email, if (role.isNotEmpty) role].join('\n');
}

final consoleAccountProvider = Provider<ConsoleAccount>((ref) {
  final user = ref.watch(authStateProvider).value;
  final profile = switch (ref.watch(signedInProfileProvider).value) {
    Success(:final value) => value,
    _ => null,
  };
  final email = profile?.email ?? user?.email ?? '';
  return ConsoleAccount(
    name:
        profile?.fullName ??
        (email.isEmpty ? 'Signed in' : email.split('@').first),
    email: email,
    role: (profile?.role ?? user?.role)?.profileLabel ?? '',
    initials: profile == null ? null : initialsOf(profile.fullName),
  );
});
