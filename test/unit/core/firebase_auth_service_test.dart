import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/services/firebase/firebase_auth_service.dart';
import 'package:gsuhub/core/services/firebase/firebase_call_guard.dart';
import 'package:gsuhub/core/utils/result.dart';

import '../../support/test_app_config.dart';

/// The console's sign-in page admits the GSU Administrator alone
/// (2026-12-20): a faculty or Utility account is signed straight back out,
/// and the app never hears of it as signed in — not even for the moment
/// that would send the router to that account's own home.
void main() {
  const adminUid = 'admin-1';
  const facultyUid = 'faculty-1';
  const utilityUid = 'utility-1';

  late _FakeFirebaseAuth firebase;
  late FirebaseAuthService service;
  late List<AuthUser?> reported;
  late StreamSubscription<AuthUser?> subscription;

  Map<String, Object?> profile(String email, UserRole role) => {
    'email': email,
    'role': role.id,
    'accountStatus': AccountStatus.active.id,
  };

  setUp(() {
    firebase = _FakeFirebaseAuth({
      'admin@dorsu.edu.ph': adminUid,
      'faculty@dorsu.edu.ph': facultyUid,
      'utility@dorsu.edu.ph': utilityUid,
    });
    final profiles = {
      adminUid: profile('admin@dorsu.edu.ph', UserRole.admin),
      facultyUid: profile('faculty@dorsu.edu.ph', UserRole.requestor),
      utilityUid: profile(
        'utility@dorsu.edu.ph',
        UserRole.maintenancePersonnel,
      ),
    };
    service = FirebaseAuthService(
      auth: firebase,
      lookupProfile: (uid) async => Result.success(profiles[uid]),
      guard: FirebaseCallGuard(testAppConfig()),
    );
    reported = [];
    subscription = service.authStateChanges().listen(reported.add);
  });

  tearDown(() async {
    // Firebase's stream ends first: cancelling the service's stream while
    // it waits on that one would wait for an event that never comes.
    await firebase.dispose();
    await subscription.cancel();
  });

  Future<Result<AuthUser>> signIn(String email, {Set<UserRole>? onlyRoles}) =>
      service.signInWithEmailAndPassword(
        email: email,
        password: 'password123',
        onlyRoles: onlyRoles,
      );

  /// Lets the auth-state stream catch up with what Firebase emitted.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('the console page (Administrator only)', () {
    test('admits an Administrator', () async {
      final result = await signIn(
        'admin@dorsu.edu.ph',
        onlyRoles: const {UserRole.admin},
      );
      await settle();

      expect(result, isA<Success<AuthUser>>());
      expect(service.currentUser?.role, UserRole.admin);
      expect(reported.last?.uid, adminUid);
      expect(firebase.signOutCalls, 0);
    });

    for (final (email, label) in const [
      ('faculty@dorsu.edu.ph', 'faculty'),
      ('utility@dorsu.edu.ph', 'Utility'),
    ]) {
      test('turns a $label account away and signs it back out', () async {
        final result = await signIn(email, onlyRoles: const {UserRole.admin});
        await settle();

        expect(
          result,
          isA<Error<AuthUser>>().having(
            (error) => error.failure,
            'failure',
            isA<WrongSignInPageFailure>().having(
              (failure) => failure.message,
              'message',
              WrongSignInPageFailure.consoleMessage,
            ),
          ),
        );
        expect(firebase.signOutCalls, 1);
        expect(firebase.currentUser, isNull);
        expect(service.currentUser, isNull);
        // Never reported signed in, so the router never left the page.
        expect(reported.whereType<AuthUser>(), isEmpty);
      });
    }

    test('never reports them signed in, even when the stream reads the '
        'profile after the sign-in has already returned', () async {
      // Firebase's auth-state events arrive late: the sign-in, its profile
      // read and the sign-out are all done before the stream sees the
      // account at all.
      firebase.holdEvents = true;
      final result = await signIn(
        'faculty@dorsu.edu.ph',
        onlyRoles: const {UserRole.admin},
      );
      expect(result, isA<Error<AuthUser>>());

      firebase.releaseEvents();
      await settle();
      await settle();

      expect(reported.whereType<AuthUser>(), isEmpty);
      expect(reported, isNotEmpty);
      expect(service.currentUser, isNull);
    });
  });

  group('pages that name no roles', () {
    test('any active account signs in', () async {
      final result = await signIn('faculty@dorsu.edu.ph');
      await settle();

      expect(result, isA<Success<AuthUser>>());
      expect(reported.last?.role, UserRole.requestor);
      expect(firebase.signOutCalls, 0);
    });

    test('a turn-away on the console does not hold for the next sign-in '
        'elsewhere', () async {
      await signIn('faculty@dorsu.edu.ph', onlyRoles: const {UserRole.admin});
      await settle();

      // The same person, now on the mobile app's sign-in page.
      final result = await signIn('faculty@dorsu.edu.ph');
      await settle();

      expect(result, isA<Success<AuthUser>>());
      expect(service.currentUser?.uid, facultyUid);
      expect(reported.last?.uid, facultyUid);
    });
  });
}

/// Just enough of Firebase Auth: email sign-in to a known uid, sign-out,
/// and the auth-state stream — which can be held back, to play its events
/// late.
class _FakeFirebaseAuth implements fb.FirebaseAuth {
  _FakeFirebaseAuth(this._uidByEmail);

  final Map<String, String> _uidByEmail;
  final _changes = StreamController<fb.User?>.broadcast();
  final _held = <fb.User?>[];
  fb.User? _user;

  /// Keeps auth-state events back until [releaseEvents].
  bool holdEvents = false;
  int signOutCalls = 0;

  void releaseEvents() {
    holdEvents = false;
    _held
      ..forEach(_changes.add)
      ..clear();
  }

  void _emit(fb.User? user) =>
      holdEvents ? _held.add(user) : _changes.add(user);

  @override
  fb.User? get currentUser => _user;

  @override
  Stream<fb.User?> authStateChanges() => _changes.stream;

  @override
  Future<fb.UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = _FakeUser(_uidByEmail[email]!);
    _user = user;
    _emit(user);
    return _FakeCredential(user);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _user = null;
    _emit(null);
  }

  Future<void> dispose() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements fb.User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCredential implements fb.UserCredential {
  _FakeCredential(this.user);

  @override
  final fb.User user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
