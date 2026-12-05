import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/data/live_sync.dart';
import 'package:gsuhub/core/di/service_providers.dart';
import 'package:gsuhub/core/services/connectivity_service.dart';
import 'package:gsuhub/core/widgets/motion.dart';
import 'package:gsuhub/core/widgets/offline_banner.dart';
import 'package:gsuhub/shells/admin/widgets/first_load_bar.dart';
import 'package:material_ui/material_ui.dart';

class _QuietChannel implements ChangeChannel {
  @override
  Future<void> close() async {}
}

/// Phase 2 of the 2026-12-02 brief: the console's loading bar and offline
/// banner, quick page changes, and reduced motion.
void main() {
  LiveSync newSync() => LiveSync(
    openChannel: ({required onChange, required onStatus}) => _QuietChannel(),
  );

  group('LiveSync.firstReads', () {
    test(
      'counts views waiting for their first answer, rows or error',
      () async {
        final sync = newSync();
        addTearDown(sync.dispose);
        final rows = Completer<LiveRows>();
        final refused = Completer<LiveRows>();

        final a = sync
            .watchRows(tables: {'a'}, fetch: () => rows.future)
            .listen((_) {});
        final b = sync
            .watchRows(tables: {'b'}, fetch: () => refused.future)
            .listen((_) {}, onError: (_) {});
        addTearDown(a.cancel);
        addTearDown(b.cancel);
        await pumpEventQueue();
        expect(sync.firstReads.value, 2);

        rows.complete([
          {'id': '1'},
        ]);
        await pumpEventQueue();
        expect(sync.firstReads.value, 1);

        refused.completeError(StateError('refused'));
        await pumpEventQueue();
        expect(sync.firstReads.value, 0);
      },
    );

    test(
      'a view out of sight, or no longer watched, is not waited on',
      () async {
        final sync = newSync();
        addTearDown(sync.dispose);
        final never = Completer<LiveRows>();
        final subscription = sync
            .watchRows(tables: {'a'}, fetch: () => never.future)
            .listen((_) {});
        await pumpEventQueue();
        expect(sync.firstReads.value, 1);

        subscription.pause();
        expect(sync.firstReads.value, 0);
        subscription.resume();
        expect(sync.firstReads.value, 1);

        await subscription.cancel();
        expect(sync.firstReads.value, 0);
      },
    );
  });

  Widget scope(LiveSync sync, Widget child, {bool offline = false}) =>
      ProviderScope(
        overrides: [
          liveSyncProvider.overrideWithValue(sync),
          reachabilityProvider.overrideWith(
            (ref) => Stream.value(
              offline
                  ? BackendReachability.offline
                  : BackendReachability.online,
            ),
          ),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      );

  group('the console\'s loading bar', () {
    testWidgets('shows only for a load longer than a moment', (tester) async {
      final sync = newSync();
      addTearDown(sync.dispose);
      await tester.pumpWidget(scope(sync, const FirstLoadBar()));

      sync.firstReads.value = 1;
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(FirstLoadBar.barKey), findsNothing);

      await tester.pump(FirstLoadBar.delay);
      expect(find.byKey(FirstLoadBar.barKey), findsOneWidget);

      sync.firstReads.value = 0;
      await tester.pump();
      expect(find.byKey(FirstLoadBar.barKey), findsNothing);
    });

    testWidgets('stands still under reduced motion', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: LoadingBar()),
          ),
        ),
      );
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, isNotNull);
      // Nothing left to animate: it settles.
      await tester.pumpAndSettle();
    });
  });

  group('the console\'s banner', () {
    testWidgets('says when the live channel has been down a while', (
      tester,
    ) async {
      final sync = newSync();
      addTearDown(sync.dispose);
      await tester.pumpWidget(
        scope(sync, const OfflineBanner(watchLiveSync: true)),
      );
      await tester.pump();

      // Never joined yet: still starting, not down.
      expect(find.text(OfflineBanner.liveDownText), findsNothing);

      sync.status.value = const LiveSyncStatus(
        connected: true,
        everConnected: true,
      );
      sync.status.value = const LiveSyncStatus(everConnected: true);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(OfflineBanner.liveDownText), findsNothing);

      await tester.pump(OfflineBanner.liveDownGrace);
      expect(find.text(OfflineBanner.liveDownText), findsOneWidget);

      sync.status.value = const LiveSyncStatus(
        connected: true,
        everConnected: true,
      );
      await tester.pump();
      expect(find.text(OfflineBanner.liveDownText), findsNothing);
    });

    testWidgets('a quick rejoin shows nothing', (tester) async {
      final sync = newSync();
      addTearDown(sync.dispose);
      await tester.pumpWidget(
        scope(sync, const OfflineBanner(watchLiveSync: true)),
      );
      sync.status.value = const LiveSyncStatus(everConnected: true);
      await tester.pump(const Duration(seconds: 2));
      sync.status.value = const LiveSyncStatus(
        connected: true,
        everConnected: true,
      );
      await tester.pump(OfflineBanner.liveDownGrace);
      expect(find.text(OfflineBanner.liveDownText), findsNothing);
    });

    testWidgets('offline says so, as on the phones', (tester) async {
      final sync = newSync();
      addTearDown(sync.dispose);
      await tester.pumpWidget(
        scope(sync, const OfflineBanner(watchLiveSync: true), offline: true),
      );
      await tester.pump();
      expect(find.text(OfflineBanner.offlineText), findsOneWidget);
    });
  });

  group('quick page changes', () {
    test('take under 200 ms on the console', () {
      const console = QuickFadeTransitions();
      expect(
        console.transitionDuration,
        lessThanOrEqualTo(const Duration(milliseconds: 200)),
      );
      expect(
        console.reverseTransitionDuration,
        lessThanOrEqualTo(const Duration(milliseconds: 200)),
      );
    });

    test('pages pushed over a phone tab keep the platform\'s transition', () {
      const platform = ZoomPageTransitionsBuilder();
      const tabs = QuickFadeTransitions(pushed: platform);
      expect(tabs.transitionDuration, platform.transitionDuration);
      final theme = QuickFadeTransitions.over(
        const PageTransitionsTheme(
          builders: {TargetPlatform.android: platform},
        ),
        fadeAll: false,
      );
      expect(
        (theme.builders[TargetPlatform.android]! as QuickFadeTransitions)
            .pushed,
        platform,
      );
    });

    Future<Widget> transitionUnder(
      WidgetTester tester, {
      required bool reduced,
    }) async {
      late Widget built;
      const page = Text('page');
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Builder(
              builder: (context) {
                built = const QuickFadeTransitions().buildTransitions(
                  MaterialPageRoute<void>(builder: (_) => page),
                  context,
                  const AlwaysStoppedAnimation(0.5),
                  const AlwaysStoppedAnimation(0),
                  page,
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return built;
    }

    testWidgets('fade, and are not there at all under reduced motion', (
      tester,
    ) async {
      expect(
        await transitionUnder(tester, reduced: false),
        isA<FadeTransition>(),
      );
      expect(await transitionUnder(tester, reduced: true), isA<Text>());
    });
  });

  testWidgets('motionDuration is nothing under reduced motion', (tester) async {
    const normal = Duration(milliseconds: 150);
    late Duration plain;
    late Duration reduced;
    await tester.pumpWidget(
      Column(
        children: [
          Builder(
            builder: (context) {
              plain = motionDuration(context, normal);
              return const SizedBox();
            },
          ),
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                reduced = motionDuration(context, normal);
                return const SizedBox();
              },
            ),
          ),
        ],
      ),
    );
    expect(plain, normal);
    expect(reduced, Duration.zero);
  });
}
