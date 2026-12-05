import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/service_providers.dart';
import '../../../core/widgets/motion.dart';

/// A thin bar along the top of the console's page while what it shows is
/// still on its way from the database (2026-12-02): any live view that has
/// not had its first answer. A load quicker than [delay] shows nothing,
/// so a quick page never flickers.
class FirstLoadBar extends ConsumerStatefulWidget {
  const FirstLoadBar({super.key});

  static const Duration delay = Duration(milliseconds: 250);

  static const Key barKey = ValueKey('first-load-bar');

  @override
  ConsumerState<FirstLoadBar> createState() => _FirstLoadBarState();
}

class _FirstLoadBarState extends ConsumerState<FirstLoadBar> {
  late final ValueNotifier<int> _pending = ref
      .read(liveSyncProvider)
      .firstReads;
  Timer? _wait;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _pending.addListener(_onPending);
    _onPending();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _pending.removeListener(_onPending);
    super.dispose();
  }

  void _onPending() {
    if (_pending.value == 0) {
      _wait?.cancel();
      _wait = null;
      if (_shown && mounted) setState(() => _shown = false);
      return;
    }
    if (_shown || (_wait?.isActive ?? false)) return;
    _wait = Timer(FirstLoadBar.delay, () {
      if (mounted && _pending.value > 0) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) => _shown
      ? const LoadingBar(key: FirstLoadBar.barKey, label: 'Loading the page')
      : const SizedBox.shrink();
}
