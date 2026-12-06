/// Whether a sign-in outlives the browser (2026-12-05, the console's
/// "Remember me").
///
/// Kept apart from [AuthService] — whose contract every shell and every
/// test fake implements — because only the console's sign-in page asks
/// it, and only a browser can answer it: the phone apps always keep their
/// sign-in.
library;

import 'auth_service.dart';

abstract interface class SignInPersistence {
  /// Sets how long the next sign-in lasts: [remember] keeps it after the
  /// browser is closed; otherwise it ends with the browser tab.
  ///
  /// Called before signing in. Never fails the sign-in: if the browser
  /// refuses, the sign-in keeps the default, which is to be remembered.
  Future<void> keepSignedIn({required bool remember});
}
