import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_text_styles.dart';
import '../../core/routing/route_paths.dart';
import 'command_palette.dart';

/// Asks the header's search to open (2026-12-02): the `/` shortcut. The
/// search listens and opens when the count changes.
class ConsoleSearchRequests extends Notifier<int> {
  @override
  int build() => 0;

  void open() => state++;
}

final consoleSearchRequestsProvider =
    NotifierProvider<ConsoleSearchRequests, int>(ConsoleSearchRequests.new);

/// One keyboard shortcut, as the list shows it.
typedef ShortcutLine = (String keys, String what);

/// The console's keyboard shortcuts (2026-12-02):
///
///   Ctrl+K or ⌘K   the command palette, from anywhere
///   /              the header's search
///   g then d       the Dashboard
///   g then r       Damage Reports
///   g then w       Work Order Management
///   ?              this list
///
/// The single keys never fire while a text field has the keyboard, so
/// typing a "g" or a "/" types it; nor while a dialog is open over the
/// console.
class ConsoleShortcuts extends ConsumerStatefulWidget {
  const ConsoleShortcuts({required this.child, super.key, this.extraActions});

  final Widget child;

  /// More actions for the palette, such as replaying the tour.
  final List<PaletteCommand> Function()? extraActions;

  /// How long after `g` its second key counts.
  static const Duration chordWindow = Duration(milliseconds: 1500);

  static const List<ShortcutLine> lines = [
    ('Ctrl + K  or  ⌘ K', 'Open the command palette'),
    ('/', 'Search reports, work orders, buildings and people'),
    ('g  then  d', 'Go to the Dashboard'),
    ('g  then  r', 'Go to Damage Reports'),
    ('g  then  w', 'Go to Work Order Management'),
    ('?', 'Show these shortcuts'),
  ];

  @override
  ConsumerState<ConsoleShortcuts> createState() => _ConsoleShortcutsState();
}

class _ConsoleShortcutsState extends ConsumerState<ConsoleShortcuts> {
  DateTime? _gAt;
  bool _paletteOpen = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// A text field has the keyboard.
  static bool get _typing {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return false;
    if (focused.widget is EditableText) return true;
    return focused.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// Nothing (a dialog, a menu's route) is open over the console.
  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.keyK &&
        (keyboard.isControlPressed || keyboard.isMetaPressed)) {
      if (!_paletteOpen && _onTop) unawaited(_openPalette());
      return true;
    }
    if (_typing || !_onTop) return false;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return false;
    }

    final character = event.character;
    final gAt = _gAt;
    if (gAt != null &&
        DateTime.now().difference(gAt) <= ConsoleShortcuts.chordWindow) {
      _gAt = null;
      final path = switch (character) {
        'd' => RoutePaths.adminDashboard,
        'r' => RoutePaths.adminReports,
        'w' => RoutePaths.adminWorkOrders,
        _ => null,
      };
      if (path != null) {
        GoRouter.of(context).go(path);
        return true;
      }
    }
    switch (character) {
      case 'g':
        _gAt = DateTime.now();
        return true;
      case '/':
        ref.read(consoleSearchRequestsProvider.notifier).open();
        return true;
      case '?':
        unawaited(showShortcutList(context));
        return true;
    }
    return false;
  }

  Future<void> _openPalette() async {
    _paletteOpen = true;
    try {
      await showCommandPalette(
        context,
        hostRef: ref,
        showShortcuts: () => showShortcutList(context),
        extraActions: widget.extraActions?.call() ?? const [],
      );
    } finally {
      _paletteOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The list of shortcuts, in a dialog.
Future<void> showShortcutList(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Keyboard shortcuts'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (keys, what) in ConsoleShortcuts.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 150,
                    child: Text(keys, style: AppTextStyles.monoIdentifier),
                  ),
                  Expanded(child: Text(what, style: AppTextStyles.tableCell)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'The single keys do nothing while you are typing in a field.',
            style: AppTextStyles.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  ),
);
