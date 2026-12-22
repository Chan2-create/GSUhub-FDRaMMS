import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/auth_service.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/auth/presentation/admin_login_screen.dart';
import 'package:gsuhub/features/auth/presentation/explore_system_section.dart';

import '../support/app_fonts.dart';
import '../support/fake_admin_backend.dart' show FakeSignInPersistence;

/// Login form behaviour (Objective 2.A).
///
/// Drives a fake [AuthService] rather than Firebase — the point is the
/// form's validation and error handling, and a test that needed a live
/// backend would be testing Firebase instead.
void main() {
  late _FakeAuthService auth;
  late FakeSignInPersistence persistence;
  late MemoryBrowserStorage storage;

  setUp(() {
    auth = _FakeAuthService();
    persistence = FakeSignInPersistence();
    storage = MemoryBrowserStorage();
  });
  // Real fonts, so the fit checks below measure real text.
  setUpAll(loadAppFonts);

  /// The admin console is a desktop-web screen designed at 1440x1024. The
  /// 800x600 default test surface pushes the Sign in button below the fold,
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
        overrides: [
          authServiceProvider.overrideWithValue(auth),
          signInPersistenceProvider.overrideWithValue(persistence),
          browserStorageProvider.overrideWithValue(storage),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(AdminLoginScreen.cardKey),
        matching: find.widgetWithText(FilledButton, 'LOGIN'),
      ),
    );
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

      // The mockup's copy (2026-12-05).
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Secure administrator access'), findsNothing);
      expect(
        find.text('Sign in to the General Services Unit Hub'),
        findsOneWidget,
      );
      expect(find.text('GSUhub'), findsNothing);
      expect(find.text('Portal'), findsNothing);
      expect(find.text('ADMINISTRATOR'), findsOneWidget);
      expect(find.text('ADMIN'), findsNothing);
      expect(find.text('A D M I N'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/images/gsuhub_mark.png',
        ),
        findsNothing,
      );
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Davao Oriental State University'), findsOneWidget);
      // The hero's lockup, and the header's "A service of" (2026-12-05).
      expect(find.text('General Services Unit'), findsNWidgets(2));
      expect(find.text('A SERVICE OF'), findsOneWidget);
      expect(find.text('Explore the system'), findsOneWidget);
    });

    // The redesign (2026-12-04): the logo once, in the header, cropped to
    // its wordmark; the seal on the photograph; nothing in the form.
    for (final size in const [
      Size(1440, 900),
      Size(768, 1024),
      Size(360, 800),
    ]) {
      testWidgets('shows the GSUhub logo once, in the header, at '
          '${size.width.toInt()}px', (tester) async {
        await pumpLogin(tester, size: size);

        bool isAsset(Widget widget, String name) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == name;

        expect(
          find.byWidgetPredicate(
            (w) => isAsset(w, 'assets/images/gsuhub_logo.png'),
          ),
          findsNothing,
        );
        final wordmark = find.byWidgetPredicate(
          (w) => isAsset(w, 'assets/images/gsuhub_wordmark.png'),
        );
        expect(wordmark, findsOneWidget);
        expect(
          find.descendant(of: find.byType(AppBar), matching: wordmark),
          findsOneWidget,
        );
        expect(tester.widget<Image>(wordmark).errorBuilder, isNotNull);
        expect(
          find.descendant(
            of: find.byKey(AdminLoginScreen.cardKey),
            matching: find.byType(Image),
          ),
          findsNothing,
        );
        expect(
          find.byWidgetPredicate(
            (w) => isAsset(w, 'assets/images/gsu_unit_seal_256.png'),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('keeps fields and account recovery aligned at 360px', (
      tester,
    ) async {
      await pumpLogin(tester, size: const Size(360, 800));
      expect(tester.takeException(), isNull);

      final email = tester.getRect(find.byType(TextFormField).first);
      final password = tester.getRect(find.byType(TextFormField).last);
      final forgotPassword = tester.getRect(find.text('Forgot password?'));

      expect(email.height, 52);
      expect(password.height, 52);
      expect(password.left, email.left);
      expect(forgotPassword.right, email.right);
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

  // The split sign-in, with the groupmate's photograph, on every screen
  // (redesigned 2026-12-04). The sign-in page is drawn at full size, not
  // the console's 90%, so these are real window sizes.
  group('sign-in layout on every screen', () {
    testWidgets('the background is the campus building photograph, filling the '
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
      expect(
        AdminLoginScreen.backgroundPhoto,
        contains('login_campus_building'),
      );
      expect(photo.fit, BoxFit.cover);
    });

    const screens = {
      'smallest desktop 1024 x 768': Size(1024, 768),
      '1366 x 768': Size(1366, 768),
      '1440 x 900': Size(1440, 900),
      '1920 x 1080': Size(1920, 1080),
      '2560 x 1440': Size(2560, 1440),
      'tablet landscape 900 x 900': Size(900, 900),
      'tablet 768 x 1024': Size(768, 1024),
      'phone 360 x 800': Size(360, 800),
      'phone 390 x 844': Size(390, 844),
    };

    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets('$name: whole, the form its designed width, Sign in in '
          'view', (tester) async {
        await pumpLogin(tester, size: size);
        expect(tester.takeException(), isNull);

        final form = tester.getRect(find.byKey(AdminLoginScreen.cardKey));
        // Never wider than a comfortable line, and inside the window.
        expect(form.width, lessThanOrEqualTo(420.5));
        expect(form.left, greaterThanOrEqualTo(0));
        expect(form.right, lessThanOrEqualTo(size.width));

        final login = tester.getRect(
          find.descendant(
            of: find.byKey(AdminLoginScreen.cardKey),
            matching: find.widgetWithText(FilledButton, 'LOGIN'),
          ),
        );
        if (size.width >= 720) {
          // Desktops and tablets: no scrolling to sign in.
          expect(login.bottom, lessThanOrEqualTo(size.height), reason: name);
        }
        final fields = find.byType(TextFormField);
        expect(tester.getRect(fields.first).height, 52, reason: name);

        final photo = tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    AdminLoginScreen.backgroundPhoto,
          ),
        );
        // Edge to edge: no card floating in an empty page.
        expect(photo.left, 0, reason: name);

        if (size.width >= 1024) {
          // The photograph fills the left 58% and the page's whole height,
          // running up behind the floating header (2026-12-05); the form
          // sits in the middle of the rest, below the header.
          expect(photo.width, closeTo(size.width * 0.58, 1), reason: name);
          expect(photo.top, 0);
          expect(photo.bottom, greaterThanOrEqualTo(size.height - 0.5));
          expect(form.left, greaterThan(photo.right));
          final formSide = (photo.right + size.width) / 2;
          expect((form.center.dx - formSide).abs(), lessThan(1), reason: name);
          // Slimmer on a laptop's window (2026-12-05): the bar as drawn.
          final bar = tester.getSize(find.byType(AppBar)).height;
          final body = (bar + size.height) / 2;
          expect((form.center.dy - body).abs(), lessThan(1), reason: name);
          final heading = tester.getRect(
            find.text('Keeping the DOrSU campus in working order.'),
          );
          expect(heading.right, lessThanOrEqualTo(photo.right));
        } else {
          // A full-width banner above the form.
          expect(photo.width, size.width, reason: name);
          expect(form.top, greaterThan(photo.bottom));
          expect(
            find.text('Keeping the DOrSU campus in working order.'),
            findsNothing,
          );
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

    testWidgets('rejects a password shorter than eight characters', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'short');
      await submit(tester);

      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
      expect(auth.signInCallCount, 0);
    });

    // "Remember me" (2026-12-05), and it works: ticked, the sign-in is
    // kept after the browser closes and the email is filled in next time;
    // left off — the default — the sign-in ends with the tab.
    group('remember me', () {
      Future<void> signInWith(WidgetTester tester, {required bool tick}) async {
        await tester.enterText(
          find.byType(TextFormField).first,
          'admin@dorsu.edu.ph',
        );
        await tester.enterText(find.byType(TextFormField).last, 'password123');
        if (tick) {
          await tester.tap(find.text('Remember me'));
          await tester.pump();
        }
        await submit(tester);
      }

      Checkbox box(WidgetTester tester) =>
          tester.widget<Checkbox>(find.byType(Checkbox));

      testWidgets('is offered beside Forgot password, off by default', (
        tester,
      ) async {
        await pumpLogin(tester);
        expect(find.text('Remember me'), findsOneWidget);
        expect(find.text('Forgot password?'), findsOneWidget);
        expect(box(tester).value, isFalse);
      });

      testWidgets('ticked, keeps the sign-in and remembers the email', (
        tester,
      ) async {
        await pumpLogin(tester);
        await signInWith(tester, tick: true);

        expect(persistence.calls, [true]);
        expect(auth.signInCallCount, 1);
        expect(storage.read(AdminLoginScreen.rememberKey), 'yes');
        expect(
          storage.read(AdminLoginScreen.rememberedEmailKey),
          'admin@dorsu.edu.ph',
        );
      });

      testWidgets('left off, the sign-in ends with the tab and no email is '
          'kept', (tester) async {
        storage.values[AdminLoginScreen.rememberedEmailKey] = 'old@dorsu.edu';
        await pumpLogin(tester);
        await signInWith(tester, tick: false);

        expect(persistence.calls, [false]);
        expect(storage.read(AdminLoginScreen.rememberKey), 'no');
        expect(storage.read(AdminLoginScreen.rememberedEmailKey), '');
      });

      testWidgets('the next visit comes ticked, with the email filled in', (
        tester,
      ) async {
        storage.values.addAll({
          AdminLoginScreen.rememberKey: 'yes',
          AdminLoginScreen.rememberedEmailKey: 'admin@dorsu.edu.ph',
        });
        await pumpLogin(tester);

        expect(box(tester).value, isTrue);
        expect(find.text('admin@dorsu.edu.ph'), findsOneWidget);
      });

      testWidgets('a failed sign-in remembers nothing', (tester) async {
        auth.signInResult = const Result.failure(
          PermissionFailure('Incorrect email or password.'),
        );
        await pumpLogin(tester);
        await signInWith(tester, tick: true);

        expect(storage.read(AdminLoginScreen.rememberKey), isNull);
        expect(storage.read(AdminLoginScreen.rememberedEmailKey), isNull);
      });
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
      expect(find.text('Login successful'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(Dialog, 'Login successful'),
          matching: find.image(
            const AssetImage('assets/images/gsuhub_gear.png'),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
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

      expect(find.text('Login successful'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('REPORTS'), findsOneWidget);
    });
  });

  group('error handling', () {
    testWidgets('uses a generic message for failed login', (tester) async {
      auth.signInResult = const Result.failure(
        PermissionFailure('Incorrect email or password.'),
      );
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'wrong-pass');
      await submit(tester);

      expect(find.text('Invalid email or password'), findsOneWidget);
    });

    testWidgets('does not disclose a deactivated account on the login screen', (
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

      expect(find.text('Invalid email or password'), findsOneWidget);
      expect(find.text(message), findsNothing);
    });

    testWidgets('does not expose authentication failure details', (
      tester,
    ) async {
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

      expect(find.text('Invalid email or password'), findsOneWidget);
      expect(find.text('Cannot reach the server.'), findsNothing);
    });
  });

  group('admins only (2026-12-20)', () {
    testWidgets('asks the sign-in to admit the Administrator alone', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      expect(auth.lastOnlyRoles, {UserRole.admin});
      expect(find.text('Login successful'), findsOneWidget);
    });

    testWidgets('turns a faculty or Utility account away, saying where to '
        'sign in, with no welcome pop-up', (tester) async {
      auth.signInResult = const Result.failure(WrongSignInPageFailure());
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'faculty@dorsu.edu.ph',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await submit(tester);

      expect(find.text(WrongSignInPageFailure.consoleMessage), findsOneWidget);
      expect(find.text('Invalid email or password'), findsNothing);
      expect(find.text('Login successful'), findsNothing);
      expect(find.text('Administrator'), findsNothing);
      // Still on the sign-in page, the form ready for another try.
      expect(find.byType(TextFormField), findsNWidgets(2));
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
      await tester.tap(find.text('Forgot password?'));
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
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Send link'));
      await tester.pumpAndSettle();

      expect(auth.resetCallCount, 1);
      // Deliberately ambiguous: confirming which addresses have accounts
      // would turn this form into an account-enumeration oracle.
      expect(find.textContaining('If an account exists'), findsOneWidget);
    });
  });

  group('Explore the system', () {
    for (final size in const [
      Size(360, 800),
      Size(768, 1024),
      Size(1440, 900),
    ]) {
      testWidgets('has no layout overflow at ${size.width}px', (tester) async {
        await pumpLogin(tester, size: size);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows the sticky header, preview data, and real charts', (
      tester,
    ) async {
      await pumpLogin(tester);

      // The header is the logo alone (2026-12-05): no Sign in, no sign-up.
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Sign in'),
        ),
        findsNothing,
      );
      expect(find.text('For DOrSU administrators'), findsOneWidget);
      expect(find.text('128'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('Illustrative preview, not live data'), findsOneWidget);
      expect(find.text('EXPLORE THE SYSTEM'), findsNothing);
    });

    testWidgets('preview tabs switch to sample reports and work orders', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.ensureVisible(find.text('Work order reports'));
      // Out from under the floating header.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work order reports'));
      await tester.pumpAndSettle();
      expect(find.text('Leaking ceiling'), findsOneWidget);

      await tester.ensureVisible(find.text('Work orders').first);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work orders').first);
      await tester.pumpAndSettle();
      expect(find.text('Repair ceiling leak'), findsOneWidget);
    });

    testWidgets('Explore the system in the header scrolls past the sign-in', (
      tester,
    ) async {
      await pumpLogin(tester, size: const Size(1440, 900));
      expect(
        tester.getRect(find.text('For DOrSU administrators')).top,
        greaterThan(900),
      );

      await tester.tap(find.text('Explore the system'));
      await tester.pumpAndSettle();

      final intro = tester.getRect(find.text('For DOrSU administrators'));
      expect(intro.top, greaterThanOrEqualTo(ExploreTopBar.height));
      expect(intro.bottom, lessThan(900));
    });

    testWidgets('See how it works scrolls to the connected process', (
      tester,
    ) async {
      await pumpLogin(tester);

      final action = find.text('See how it works');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();

      final processHeading = tester.getRect(find.text('HOW IT WORKS'));
      // Below the floating header, not under it (2026-12-05).
      expect(processHeading.top, greaterThanOrEqualTo(ExploreTopBar.height));
      expect(processHeading.top, lessThan(tester.view.physicalSize.height));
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

  /// The roles the page asked the last sign-in to admit.
  Set<UserRole>? lastOnlyRoles;

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> authStateChanges() => const Stream.empty();

  @override
  Future<Result<AuthUser>> signInWithEmailAndPassword({
    required String email,
    required String password,
    Set<UserRole>? onlyRoles,
  }) async {
    signInCallCount++;
    lastEmail = email;
    lastOnlyRoles = onlyRoles;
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
