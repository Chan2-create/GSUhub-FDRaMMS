import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// Whether the keyboard is what is being used right now (2026-12-09).
///
/// [keyboardFocus] reads Flutter's focus highlight mode, which a mouse
/// never leaves on a computer: a row reached with Tab kept its ring and
/// arrow while the mouse lit another row, and two rows looked chosen.
/// Here a key press turns the keyboard on, and a click or a moving mouse
/// turns it off, so a ring shows only while the keyboard is in use, as a
/// browser's focus-visible does.
abstract final class KeyboardMode {
  static final ValueNotifier<bool> _active = ValueNotifier<bool>(true);

  /// True after a key press, false after a click or a mouse move. Starts
  /// true: until the pointer is used, focus can only have come from keys.
  static ValueListenable<bool> get active {
    _listen();
    return _active;
  }

  static bool _pointerRouted = false;

  // The keyboard handler is added again on each read, removed first so it
  // is never there twice: the keyboard's handlers can be cleared (the test
  // binding does, between tests). The pointer route is added once.
  static void _listen() {
    HardwareKeyboard.instance
      ..removeHandler(_onKey)
      ..addHandler(_onKey);
    if (!_pointerRouted) {
      _pointerRouted = true;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    }
  }

  static bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) _active.value = true;
    // Only watched, never handled.
    return false;
  }

  static void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent ||
        (event is PointerHoverEvent && event.kind == PointerDeviceKind.mouse)) {
      _active.value = false;
    }
  }
}
