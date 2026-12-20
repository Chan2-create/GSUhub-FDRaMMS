import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/config/session_policy.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/features/auth/presentation/auth_controller.dart';

import '../../support/fake_requestor_app.dart';

/// A session that ended without the person asking (2026-12-20): the
/// sign-in page's line saying why is set at once, so the page can show at
/// once; the sign-out waits for the phone's push token to be retired
/// first; and a sign-in pressed meanwhile waits for the sign-out, which
/// would otherwise undo it.
void main() {
  late ScriptedAuthService auth;
  late ProviderContainer container;

  setUp(() {
    auth = ScriptedAuthService(signedIn: fakeRequestor);
    container = ProviderContainer(
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
  });

  AuthController controller() =>
      container.read(authControllerProvider.notifier);
  LoginState state() => container.read(authControllerProvider);

  test(
    'the notice is set at once; the sign-out follows the clean-up',
    () async {
      final cleanUp = Completer<void>();
      final done = controller().signOutExpired(first: () => cleanUp.future);

      expect(state().sessionNotice, SessionPolicy.endedMessage);
      await pumpEventQueue();
      expect(auth.currentUser, isNotNull, reason: 'still retiring the token');

      cleanUp.complete();
      await done;
      expect(auth.currentUser, isNull);
      expect(state().sessionNotice, SessionPolicy.endedMessage);
    },
  );

  test('a clean-up that fails still signs out, and says so', () async {
    final done = controller().signOutExpired(
      first: () async => throw StateError('offline'),
    );

    await expectLater(done, throwsStateError);
    expect(auth.currentUser, isNull);
  });

  test('a sign-in pressed meanwhile waits for the sign-out', () async {
    final cleanUp = Completer<void>();
    final ending = controller().signOutExpired(first: () => cleanUp.future);
    final signingIn = controller().signIn(
      email: 'faculty@dorsu.edu.ph',
      password: 'Horse#Bat12',
    );

    await pumpEventQueue();
    expect(auth.signInCalls, 0);
    expect(state().isSubmitting, isTrue);

    cleanUp.complete();
    await ending;
    expect(await signingIn, fakeRequestor);
    expect(auth.signInCalls, 1);
    expect(
      auth.currentUser,
      fakeRequestor,
      reason: 'signed in after the sign-out, not undone by it',
    );
  });

  test('a sign-in waits for nothing when no session is ending', () async {
    expect(
      await controller().signIn(
        email: 'faculty@dorsu.edu.ph',
        password: 'Horse#Bat12',
      ),
      fakeRequestor,
    );
    expect(auth.signInCalls, 1);
  });
}
