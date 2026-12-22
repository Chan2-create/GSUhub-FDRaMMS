import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/config/session_policy.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/services/storage/browser_storage.dart';
import 'package:gsuhub/core/session/inactivity_monitor.dart';
import 'package:gsuhub/core/session/session_watch.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/features/auth/presentation/admin_login_screen.dart';
import 'package:gsuhub/shells/mobile/floating_nav_bar.dart';

import '../support/app_fonts.dart';
import '../support/fake_admin_backend.dart';
import '../support/fake_requestor_app.dart';
import '../support/fake_session.dart';

/// Sessions end after 15 minutes without activity (2026-11-15; 30 before), on the
/// phone and on the console: a warning with a countdown at 13 minutes,
/// cleared by doing anything; then signed out, on the sign-in page, which
/// says why. The database can end a session too, and the app follows.
void main() {
  setUpAll(loadAppFonts);

  late DateTime now;
  late InactivityMonitor monitor;

  setUp(() {
    now = DateTime(2026, 11, 14, 9);
    monitor = InactivityMonitor(clock: () => now);
  });

  /// Moves the clock on and lets the monitor's next tick see it.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    now = now.add(duration);
    await tester.pump(const Duration(seconds: 1));
  }

  final warning = find.text('Still there?');

  /// When the warning shows: 13 minutes in, two before the end.
  final warningAt = SessionPolicy.inactivityLimit - SessionPolicy.warningBefore;

  group('the faculty and staff app', () {
    // It sits above the phone's scaled 390-wide layout, so it gets the
    // screen's own width; its rows ran 137 px off a narrow one (2026-12-22).
    testWidgets('the warning fits a narrow screen', (tester) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);
      tester.view.physicalSize = const Size(260, 640);
      await tester.pump();

      await elapse(tester, warningAt);
      expect(warning, findsOneWidget);
      expect(find.text('Stay signed in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('warns at 13 minutes with a countdown, and any tap clears it', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);
      expect(
        app.sessions.touches,
        1,
        reason: 'signing in tells the database the person is here',
      );

      await elapse(tester, warningAt - const Duration(seconds: 2));
      expect(warning, findsNothing);

      await elapse(tester, const Duration(seconds: 2));
      expect(warning, findsOneWidget);
      expect(find.text('2:00'), findsOneWidget);
      expect(find.text('until you are signed out'), findsOneWidget);
      // The limit it names is the one the clock keeps: it said 30 for a
      // while after the limit became 15.
      expect(
        find.textContaining(
          'after ${SessionPolicy.inactivityLimit.inMinutes} minutes without '
          'activity',
        ),
        findsOneWidget,
      );

      await elapse(tester, const Duration(seconds: 1));
      expect(find.text('1:59'), findsOneWidget);

      // A tap anywhere, even on the dimmed page, is activity.
      await tester.tapAt(const Offset(20, 300));
      await tester.pump();
      expect(warning, findsNothing);
      expect(find.text('Home'), findsWidgets, reason: 'still signed in');

      // And the clock started over: 13 more minutes before the next.
      await elapse(tester, warningAt - const Duration(minutes: 1));
      expect(warning, findsNothing);
      await elapse(tester, const Duration(minutes: 1));
      expect(warning, findsOneWidget);

      await tester.tap(find.text('Stay signed in'));
      await tester.pump();
      expect(warning, findsNothing);
    });

    testWidgets('signs out at 15 minutes, saying why on the sign-in page', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester, start: RoutePaths.staffMyReports);

      await elapse(tester, SessionPolicy.inactivityLimit);
      await tester.pumpAndSettle();

      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
      expect(app.auth.currentUser, isNull);
      expect(
        app.users.tokens,
        contains(null),
        reason: 'the phone\'s push token was retired first, as Logout does',
      );
      expect(monitor.isWatching, isFalse);
    });

    testWidgets('a phone that slept past the limit is signed out on waking', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);

      // No ticks: the app was in the background. Then it comes back.
      // (Inactive, not paused: the test binding stops pumping frames for a
      // paused app, and never quite resumes them.)
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = now.add(const Duration(minutes: 45));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
    });

    testWidgets('so is one shown again after it was hidden, as phones do '
        '(2026-12-20)', (tester) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      now = now.add(const Duration(minutes: 20));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
    });

    group('opened again (2026-12-20)', () {
      /// What the device remembers of the person's last activity.
      MemoryBrowserStorage lastActive(Duration ago, {String? uid}) =>
          MemoryBrowserStorage({
            SessionWatch.activityKey:
                '${uid ?? fakeRequestor.uid}|'
                '${now.subtract(ago).millisecondsSinceEpoch}',
          });

      testWidgets('after the limit, it goes straight to the sign-in page: '
          'the page it was left on never shows', (tester) async {
        final app = RequestorHarness(monitor: monitor);
        await app.pump(
          tester,
          settle: false,
          overrides: [
            browserStorageProvider.overrideWithValue(
              lastActive(const Duration(minutes: 20)),
            ),
          ],
        );
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            find.byType(FloatingNavBar),
            findsNothing,
            reason: 'frame $frame shows the signed-in app',
          );
        }
        await tester.pumpAndSettle();

        expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
        expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
        expect(app.auth.currentUser, isNull);
        expect(
          app.sessions.touches,
          0,
          reason: 'known on the phone: no need to ask the database',
        );
      });

      testWidgets('within the limit, it carries on, and counts from now', (
        tester,
      ) async {
        final storage = lastActive(const Duration(minutes: 5));
        final app = RequestorHarness(monitor: monitor);
        await app.pump(
          tester,
          overrides: [browserStorageProvider.overrideWithValue(storage)],
        );

        expect(find.byType(FloatingNavBar), findsOneWidget);
        expect(app.sessions.touches, 1);
        expect(
          storage.read(SessionWatch.activityKey),
          '${fakeRequestor.uid}|${now.millisecondsSinceEpoch}',
        );
      });

      testWidgets('what was remembered of someone else counts for nothing', (
        tester,
      ) async {
        final app = RequestorHarness(monitor: monitor);
        await app.pump(
          tester,
          overrides: [
            browserStorageProvider.overrideWithValue(
              lastActive(const Duration(hours: 3), uid: 'someone-else'),
            ),
          ],
        );

        expect(find.byType(FloatingNavBar), findsOneWidget);
      });
    });

    testWidgets('the device keeps when the person last did anything, and '
        'forgets it when they sign out (2026-12-20)', (tester) async {
      final storage = MemoryBrowserStorage();
      final app = RequestorHarness(monitor: monitor);
      await app.pump(
        tester,
        overrides: [browserStorageProvider.overrideWithValue(storage)],
      );
      String? saved() => storage.read(SessionWatch.activityKey);
      String at(DateTime time) =>
          '${fakeRequestor.uid}|${time.millisecondsSinceEpoch}';
      final signedIn = now;
      expect(saved(), at(signedIn));

      // Not on every tap: at most every few seconds.
      now = now.add(const Duration(seconds: 2));
      await tester.tapAt(const Offset(20, 300));
      expect(saved(), at(signedIn));
      now = now.add(const Duration(seconds: 30));
      await tester.tapAt(const Offset(20, 300));
      final tapped = now;
      expect(saved(), at(tapped));

      // And at once when the app goes out of sight.
      now = now.add(const Duration(seconds: 1));
      await tester.tapAt(const Offset(20, 300));
      final lastTap = now;
      expect(saved(), at(tapped));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(saved(), at(lastTap));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      await logOutFromSettings(tester);
      expect(saved(), isEmpty);
    });

    testWidgets('the sign-in page shows the moment the session ends, while '
        'the phone is still retiring its push token (2026-12-20)', (
      tester,
    ) async {
      // Dark, to see the sign-in page is drawn light from the start.
      final app = RequestorHarness(monitor: monitor);
      await app.pump(
        tester,
        start: RoutePaths.staffMyReports,
        overrides: [
          browserStorageProvider.overrideWithValue(
            MemoryBrowserStorage({'mobile_theme.choice': 'dark'}),
          ),
        ],
      );
      expect(AppColors.brightness, Brightness.dark);

      // A slow network, as on a phone just woken.
      final gate = Completer<void>();
      app.users.tokenGate = gate;
      await elapse(tester, SessionPolicy.inactivityLimit);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
      expect(AppColors.brightness, Brightness.light);
      expect(
        app.auth.currentUser,
        isNotNull,
        reason: 'signed out once the token is retired, not before',
      );

      gate.complete();
      await tester.pumpAndSettle();
      expect(app.auth.currentUser, isNull);
      expect(app.users.tokens, contains(null));
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
      expect(
        GoRouter.of(tester.element(find.text('LOGIN TO DASHBOARD')))
            .routerDelegate
            .currentConfiguration
            .uri
            .queryParameters['redirect'],
        RoutePaths.staffMyReports,
        reason: 'signing in again returns to the page it ended on',
      );
    });

    testWidgets('"Sign out now" on the warning is a chosen Logout', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);

      await elapse(tester, warningAt);
      await tester.tap(find.text('Sign out now'));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(
        find.text(SessionPolicy.endedMessage),
        findsNothing,
        reason: 'they chose to leave; nothing to explain',
      );
      expect(app.auth.currentUser, isNull);
    });

    testWidgets('the database ending the session signs the app out too', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);

      // Its next answer: the session was idle too long (PT401).
      app.sessions.touchResult = const Result.failure(
        SessionExpiredFailure('Your session ended.'),
      );
      // The app asks it again at most once a minute, on activity.
      now = now.add(const Duration(seconds: 61));
      await tester.tapAt(const Offset(20, 300));
      await tester.pumpAndSettle();

      expect(app.sessions.touches, 2);
      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
    });

    testWidgets('while in use, the database hears of it once a minute', (
      tester,
    ) async {
      final app = RequestorHarness(monitor: monitor);
      await app.pump(tester);

      for (var i = 0; i < 5; i++) {
        await tester.tapAt(const Offset(20, 300));
        now = now.add(const Duration(seconds: 10));
      }
      expect(app.sessions.touches, 1, reason: 'five taps in 50 seconds');

      now = now.add(const Duration(seconds: 15));
      await tester.tapAt(const Offset(20, 300));
      await tester.pump();
      expect(app.sessions.touches, 2);
    });
  });

  group('the console', () {
    Future<void> pumpConsole(
      WidgetTester tester, {
      required ScriptedAuthService auth,
      required FakeSessionRepository sessions,
      String? start,
    }) async {
      tester.view
        ..physicalSize = const Size(1440, 1024)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        fakeAdminScope(
          authService: auth,
          sessions: sessions,
          monitor: monitor,
          startLocation: start,
          child: const GsuhubApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'mouse movement and keys count as activity; the warning shows over '
      'the page',
      (tester) async {
        final auth = ScriptedAuthService(signedIn: fakeAdminUser);
        await pumpConsole(
          tester,
          auth: auth,
          sessions: FakeSessionRepository(),
        );

        await elapse(tester, warningAt);
        expect(warning, findsOneWidget);
        expect(find.text('2:00'), findsOneWidget);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(const Offset(720, 520));
        await tester.pump();
        expect(warning, findsNothing, reason: 'the mouse moved');

        await elapse(tester, warningAt);
        expect(warning, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(warning, findsNothing, reason: 'a key was pressed');
      },
    );

    testWidgets(
      'signed out at 15 minutes; signing in again returns to the page',
      (tester) async {
        final auth = ScriptedAuthService(signedIn: fakeAdminUser)
          ..signInResult = const Result.success(fakeAdminUser);
        await pumpConsole(
          tester,
          auth: auth,
          sessions: FakeSessionRepository(),
          start: RoutePaths.adminReports,
        );
        expect(find.text('Work Order Reports'), findsWidgets);

        await elapse(tester, SessionPolicy.inactivityLimit);
        await tester.pumpAndSettle();

        final login = find.byType(AdminLoginScreen);
        expect(login, findsOneWidget);
        expect(find.text(SessionPolicy.endedMessage), findsOneWidget);
        expect(
          tester.widget<AdminLoginScreen>(login).showInactivityNotice,
          isTrue,
        );
        expect(
          tester.widget<AdminLoginScreen>(login).redirectTo,
          RoutePaths.adminReports,
          reason: 'the page the session ended on',
        );
        expect(
          GoRouter.of(tester.element(login))
              .routerDelegate
              .currentConfiguration
              .uri
              .toString(),
          '/admin/login?redirect=%2Fadmin%2Freports&notice=inactivity',
        );
        await tester.tap(find.byTooltip('Dismiss notice'));
        await tester.pumpAndSettle();
        expect(find.text(SessionPolicy.endedMessage), findsNothing);
        expect(auth.currentUser, isNull);
      },
    );
  });
}
