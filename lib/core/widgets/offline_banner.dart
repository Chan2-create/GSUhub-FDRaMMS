import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../data/live_sync.dart';
import '../di/service_providers.dart';
import '../services/connectivity_service.dart';

/// A strip that says the backend cannot be reached, shown only while it
/// cannot (§1.5 makes connectivity a requirement).
///
/// Screens that update live (Objective 3.B) keep showing what they last
/// read when the connection drops, and nothing on them changes to say so.
/// Without this, a report that has moved on would sit on screen looking
/// current.
///
/// With [watchLiveSync] (the console, 2026-12-02), it also speaks up when
/// the server is reachable but the live channel is down: changes made
/// elsewhere then arrive late, by polling. That waits [liveDownGrace]
/// first, since the channel rejoins on its own after a sign-in or a tab
/// coming back to the front, and a flash of yellow each time would cry
/// wolf.
///
/// Neither the design nor the manuscript draws an offline state, so this
/// is plain — flagged in the 3.B report.
class OfflineBanner extends ConsumerStatefulWidget {
  const OfflineBanner({super.key, this.watchLiveSync = false});

  final bool watchLiveSync;

  static const Duration liveDownGrace = Duration(seconds: 4);

  static const String offlineText =
      "You're offline. Showing your last saved updates until the "
      'connection is back.';

  static const String liveDownText =
      'Live updates are paused. Reconnecting… Changes made elsewhere may '
      'take a little longer to show.';

  @override
  ConsumerState<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends ConsumerState<OfflineBanner> {
  ValueNotifier<LiveSyncStatus>? _status;
  Timer? _grace;
  bool _liveDown = false;

  @override
  void initState() {
    super.initState();
    if (widget.watchLiveSync) {
      _status = ref.read(liveSyncProvider).status..addListener(_onStatus);
      _onStatus();
    }
  }

  @override
  void dispose() {
    _grace?.cancel();
    _status?.removeListener(_onStatus);
    super.dispose();
  }

  void _onStatus() {
    final status = _status!.value;
    // Down after having been up: never joined at all is still starting.
    final down = status.everConnected && !status.connected;
    if (!down) {
      _grace?.cancel();
      _grace = null;
      if (_liveDown && mounted) setState(() => _liveDown = false);
      return;
    }
    if (_liveDown || (_grace?.isActive ?? false)) return;
    _grace = Timer(OfflineBanner.liveDownGrace, () {
      if (mounted) setState(() => _liveDown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final offline =
        ref.watch(reachabilityProvider).value == BackendReachability.offline;
    final text = offline
        ? OfflineBanner.offlineText
        : _liveDown
        ? OfflineBanner.liveDownText
        : null;
    if (text == null) return const SizedBox.shrink();

    return Semantics(
      liveRegion: true,
      child: ColoredBox(
        color: AppColors.ctaAmber,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                offline ? Icons.cloud_off_outlined : Icons.sync_problem_rounded,
                size: 18,
                color: AppColors.ctaAmberForeground,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.ctaAmberForeground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
