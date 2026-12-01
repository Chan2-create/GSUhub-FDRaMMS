import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/data/live_sync.dart';

class _Channel implements ChangeChannel {
  @override
  Future<void> close() async {}
}

/// What the dashboard's "Updated 2 min ago" / "Reconnecting…" reads
/// (2026-12-01): LiveSync's [LiveSyncStatus].
void main() {
  late void Function(ChangeChannelStatus status) report;
  late LiveSync sync;

  setUp(() {
    sync = LiveSync(
      openChannel: ({required onChange, required onStatus}) {
        report = onStatus;
        return _Channel();
      },
      retryDelay: const Duration(hours: 1),
      pollInterval: const Duration(hours: 1),
      joinRecheck: const Duration(hours: 1),
    );
  });
  tearDown(() => sync.dispose());

  test('a read records when it happened', () async {
    final at = DateTime(2026, 12, 1, 9, 30);
    final rows = sync.watchRows(
      tables: {'damage_reports'},
      fetch: () async => [
        {'id': 'r-1'},
      ],
    );
    await withClock(Clock.fixed(at), () async {
      await rows.first;
    });

    expect(sync.status.value.lastReadAt, at);
  });

  test('joined, lost and joined again: connected, then reconnecting', () async {
    final sub = sync
        .watchRows(tables: {'damage_reports'}, fetch: () async => [])
        .listen((_) {});
    addTearDown(sub.cancel);
    await pumpEventQueue();

    expect(sync.status.value.connected, isFalse);
    expect(sync.status.value.everConnected, isFalse);

    report(ChangeChannelStatus.subscribed);
    expect(sync.status.value.connected, isTrue);
    expect(sync.status.value.everConnected, isTrue);

    report(ChangeChannelStatus.interrupted);
    // Reconnecting: was connected, is not now.
    expect(sync.status.value.connected, isFalse);
    expect(sync.status.value.everConnected, isTrue);
  });
}
