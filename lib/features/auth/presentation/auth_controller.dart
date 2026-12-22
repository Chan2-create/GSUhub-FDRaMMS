import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/session_policy.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/enums/user_role.dart';
import '../../../core/errors/failures.dart';
import '../../../core/services/auth_service.dart';

/// State of the login form.
@immutable
class LoginState {
  const LoginState({
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
    this.sessionNotice,
  });

  final bool isSubmitting;

  /// Shown as an inline banner above the form.
  final String? errorMessage;

  /// Confirmation copy, e.g. after a password-reset email is sent.
  final String? infoMessage;

  /// Why the person is back on the sign-in page without asking to be: the
  /// session ended after 15 minutes of inactivity (2026-11-14). Neither an
  /// error of theirs nor good news, so it gets its own quiet banner.
  final String? sessionNotice;

  LoginState copyWith({
    bool? isSubmitting,
    String? errorMessage,
    String? infoMessage,
    String? sessionNotice,
  }) => LoginState(
    isSubmitting: isSubmitting ?? this.isSubmitting,
    errorMessage: errorMessage,
    infoMessage: infoMessage,
    sessionNotice: sessionNotice,
  );
}

/// Drives the login form.
///
/// Talks only to [AuthService] — the Shared Backend Contract (1.A, rule 1)
/// forbids a widget or controller from touching Firebase Auth directly,
/// and this is the class that would otherwise be tempted to.
class AuthController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  AuthService get _auth => ref.read(authServiceProvider);

  /// A session that ended, still being signed out (2026-12-20).
  Future<void>? _signingOut;

  /// Signs in. Returns the authenticated user on success, or null — with
  /// [LoginState.errorMessage] set — on failure.
  ///
  /// The caller navigates; this deliberately does not, so the same
  /// controller works regardless of where the user was headed.
  ///
  /// [onlyRoles]: the roles this sign-in page admits; any other account is
  /// signed straight back out with a message saying so (the console's
  /// page, 2026-12-20).
  Future<AuthUser?> signIn({
    required String email,
    required String password,
    Set<UserRole>? onlyRoles,
  }) async {
    state = const LoginState(isSubmitting: true);

    // The sign-in page shows the moment a session ends, while it is still
    // being signed out; a sign-in pressed meanwhile would be undone by it.
    if (_signingOut case final ending?) {
      try {
        await ending;
      } on Object {
        // Its failure is reported where it was started; this sign-in
        // follows it either way.
      }
    }

    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
      onlyRoles: onlyRoles,
    );

    return result.fold(
      (user) {
        state = const LoginState();
        return user;
      },
      (failure) {
        state = LoginState(errorMessage: _messageFor(failure));
        return null;
      },
    );
  }

  /// Sends a password-reset email.
  ///
  /// Reports success even when the address has no account. Confirming
  /// which emails exist would turn this form into an account-enumeration
  /// oracle, and `FirebaseErrorMapper` already keeps sign-in errors vague
  /// for the same reason.
  Future<void> sendPasswordReset(String email) async {
    state = const LoginState(isSubmitting: true);

    final result = await _auth.sendPasswordResetEmail(email: email);

    state = result.fold(
      (_) => const LoginState(
        infoMessage:
            'If an account exists for that address, a password reset '
            'link is on its way.',
      ),
      (failure) => switch (failure) {
        // A network failure genuinely means "we did not send it", so the
        // user needs to know. Anything else is kept indistinguishable
        // from success.
        NetworkFailure() => LoginState(errorMessage: failure.message),
        ValidationFailure() => LoginState(errorMessage: failure.message),
        _ => const LoginState(
          infoMessage:
              'If an account exists for that address, a password reset '
              'link is on its way.',
        ),
      },
    );
  }

  Future<void> signOut() async {
    await _auth.signOut();
    state = const LoginState();
  }

  /// Signs out a session that ended without the person asking
  /// (`SessionWatch`): idle for 15 minutes, or (2026-11-17) the account
  /// deactivated or its role changed by an administrator. Leaves the
  /// sign-in page a line saying which.
  ///
  /// The line is set at once (2026-12-20), so the sign-in page can show the
  /// moment the session ends. [first], the phone's push token retired,
  /// runs next, while the account can still do it; the sign-out follows,
  /// even if it fails.
  Future<void> signOutExpired({
    SessionEndReason reason = SessionEndReason.idle,
    Future<void> Function()? first,
  }) {
    state = LoginState(sessionNotice: SessionPolicy.messageFor(reason));
    final done = _signOutAfter(first);
    _signingOut = done;
    return done;
  }

  Future<void> _signOutAfter(Future<void> Function()? first) async {
    try {
      await first?.call();
    } finally {
      await _auth.signOut();
      _signingOut = null;
    }
  }

  void clearMessages() => state = LoginState(isSubmitting: state.isSubmitting);

  /// Failures already carry non-leaky, user-facing copy from
  /// `FirebaseErrorMapper`; this only distinguishes the deactivated-account
  /// case, which the service reports as a permission failure with its own
  /// wording.
  static String _messageFor(Failure failure) => failure.message;
}

final authControllerProvider = NotifierProvider<AuthController, LoginState>(
  AuthController.new,
);
