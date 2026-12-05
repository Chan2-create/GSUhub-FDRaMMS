import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/auth/presentation/admin_login_screen.dart';

import '../support/app_fonts.dart';

/// Login form behaviour (Objective 2.A).
///
/// Drives a fake [AuthService] rather than Firebase — the point is the
/// form's validation and error handling, and a test that needed a live
/// backend would be testing Firebase instead.
void main() {
  late _FakeAuthService auth;

  setUp(() => auth = _FakeAuthService());
  // Real fonts, so the fit checks below measure real text.
  setUpAll(loadAppFonts);

  /// The admin console is a desktop-web screen designed at 1440x1024. The
  /// 800x600 default test surface pushes the LOGIN button below the fold,
  /// where it cannot be tapped — so the viewport is sized to match the
  /// platform the screen actually targets.
  Future<void> pumpLogin(
    WidgetTester tester, {
    String? redirectTo,
    Size size = const Size(1440, 1024),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // A real router, because a successful sign-in calls `context.go` —
    // with a plain MaterialApp that throws, and the test would be
    // asserting against a crash rather than the behaviour.
    final router = GoRouter(
      initialLocation: RoutePaths.adminLogin,
      routes: [
        GoRoute(
          path: RoutePaths.adminLogin,
          builder: (context, state) => AdminLoginScreen(redirectTo: redirectTo),
        ),
        GoRoute(
          path: RoutePaths.adminDashboard,
          builder: (context, state) => const Text('DASHBOARD'),
        ),
        GoRoute(
          path: RoutePaths.adminReports,
          builder: (context, state) => const Text('REPORTS'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(auth)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'LOGIN'));
    await tester.pumpAndSettle();
    // A successful sign-in says so for a moment, then moves on by itself
    // (2026-12-05).
    if (find.text('Login successful').evaluate().isNotEmpty) {
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }
  }

  group('layout', () {
    testWidgets('shows the designed copy', (tester) async {
      await pumpLogin(tester);

      expect(find.text('Welcome back!'), findsOneWidget);
      expect(find.text('Forget password?'), findsOneWidget);
      expect(find.text('DAVAO ORIENTAL STATE\nUNIVERSITY'), findsOneWidget);
    });

    testWidgets('has no sign-up link — accounts are provisioned', (
      tester,
    ) async {
      await pumpLogin(tester);

      // Manuscript §1.5 limits access to authorized accounts; an admin
      // console that let anyone register would contradict that.
      expect(find.textContaining('Sign up'), findsNothing);
      expect(find.textContaining('Create account'), findsNothing);
    });

    testWidgets('labels the identifier field Email, not Username', (
      tester,
    ) async {
      await pumpLogin(tester);

      // Deviation from Figma, made deliberately: Firebase Auth signs in
      // with an email address, and a field labelled "Username" would
      // reject a username with an error the user cannot act on.
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });
  });

  // Figure 13, with the groupmate's photograph, on every screen
  // (2026-12-01). Sizes are the window as the page lays it out: the
  // console is drawn at 90%, so a 1366 x 768 monitor gives 1518 x 853.
  group('Figure 13 on every screen', () {
    testWidgets('the background is the monument photograph, filling the '
        'page', (tester) async {
      await pumpLogin(tester);

      final photo = tester.widget<Image>(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  AdminLoginScreen.backgroundPhoto,
        ),
      );
      expect(AdminLoginScreen.backgroundPhoto, contains('login_monument'));
      expect(photo.fit, BoxFit.cover);
    });

    const screens = {
      '1366 x 768': Size(1518, 853),
      '1440 x 900': Size(1600, 1000),
      '1920 x 1080': Size(2133, 1200),
      '2560 x 1440': Size(2844, 1600),
      'tablet 768 x 1024': Size(853, 1138),
      'phone 390 x 844': Size(390, 844),
    };

    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets('$name: whole, the card its designed width, LOGIN in '
          'view', (tester) async {
        await pumpLogin(tester, size: size);
        expect(tester.takeException(), isNull);

        final wide = size.width >= 1000;
        final card = tester.getRect(find.byKey(AdminLoginScreen.cardKey));
        final scale = wide ? AdminLoginScreen.scaleFor(size.width) : 1.0;
        // Never stretched past the design's 561, drawn larger only on the
        // widest monitors, and inside the window.
        expect(card.width, lessThanOrEqualTo(561 * scale + 0.5));
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(size.width));

        final login = tester.getRect(
          find.widgetWithText(FilledButton, 'LOGIN'),
        );
        if (size.width >= 720) {
          // Desktops and tablets: no scrolling to sign in.
          expect(login.bottom, lessThanOrEqualTo(size.height), reason: name);
        }

        if (wide) {
          // Heading on the left, card on the right, the pair in the
          // middle of the window, as in the figure.
          final heading = tester.getRect(
            find.text('DAVAO ORIENTAL STATE\nUNIVERSITY'),
          );
          expect(heading.left, lessThan(card.left));
          final pairCentre = (heading.left + card.right) / 2;
          expect(
            (pairCentre - size.width / 2).abs(),
            lessThan(size.width * 0.05),
          );
          // Vertically centred, not stuck at the top.
          expect(card.center.dy, greaterThan(size.height * 0.4));
        }
      });
    }
  });

  group('validation', () {
    testWidgets('rejects an empty submission without calling the service', (
      tester,
    ) async {
      await pumpLogin(tester);
      await submit(tester);

      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(auth.signInCallCount, 0);
    });

    testWidgets('rejects a malformed email', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(auth.signInCallCount, 0);
    });

    testWidgets('accepts a well-formed email and signs in', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'LOGIN'));
      await tester.pumpAndSettle();
      expect(find.text('Login successful'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(auth.signInCallCount, 1);
      expect(auth.lastEmail, 'admin@dorsu.edu.ph');
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets('forwards to the originally requested route', (tester) async {
      // The guard records where an unauthenticated user was headed; a
      // successful sign-in must land there rather than the dashboard.
      await pumpLogin(tester, redirectTo: RoutePaths.adminReports);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      expect(find.text('REPORTS'), findsOneWidget);
    });
  });

  group('error handling', () {
    testWidgets('surfaces a wrong-credentials message', (tester) async {
      auth.signInResult = const Result.failure(
        PermissionFailure('Incorrect email or password.'),
      );
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'wrong');
      await submit(tester);

      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('surfaces a deactivated-account message distinctly', (
      tester,
    ) async {
      const message =
          'This account is not authorized to use GSUhub, or has been '
          'deactivated. Contact the GSU administrator.';
      auth.signInResult = const Result.failure(PermissionFailure(message));
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'former@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      // Distinct from "wrong password" so a deactivated user stops
      // retrying their perfectly correct credentials.
      expect(find.text(message), findsOneWidget);
    });

    testWidgets('surfaces a network failure distinctly', (tester) async {
      auth.signInResult = const Result.failure(
        NetworkFailure('Cannot reach the server.'),
      );
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      expect(find.text('Cannot reach the server.'), findsOneWidget);
    });
  });

  group('password reset', () {
    testWidgets('opens a dialog prefilled with the typed email', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.tap(find.text('Forget password?'));
      await tester.pumpAndSettle();

      expect(find.text('Reset your password'), findsOneWidget);
      // Scoped to the dialog: the login field still holds the same text,
      // so an unscoped finder would match twice.
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('admin@dorsu.edu.ph'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sends the reset and confirms without confirming the '
        'account exists', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'someone@dorsu.edu.ph',
      );
      await tester.tap(find.text('Forget password?'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();

      expect(auth.resetCallCount, 1);
      // Deliberately ambiguous: confirming which addresses have accounts
      // would turn this form into an account-enumeration oracle.
      expect(find.textContaining('If an account exists'), findsOneWidget);
    });
  });
}

class _FakeAuthService implements AuthService {
  Result<AuthUser> signInResult = const Result.success(
    AuthUser(uid: 'admin-1', email: 'admin@dorsu.edu.ph', role: UserRole.admin),
  );

  int signInCallCount = 0;
  int resetCallCount = 0;
  String? lastEmail;

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> authStateChanges() => const Stream.empty();

  @override
  Future<Result<AuthUser>> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCallCount++;
    lastEmail = email;
    return signInResult;
  }

  @override
  Future<Result<void>> sendPasswordResetEmail({required String email}) async {
    resetCallCount++;
    return const Result.success(null);
  }

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => const Result.success(null);

  @override
  Future<Result<void>> register({
    required String email,
    required String password,
    required Future<Result<void>> Function(String uid) writeProfile,
  }) async => const Result.success(null);

  @override
  Future<Result<void>> signOut() async => const Result.success(null);
}
