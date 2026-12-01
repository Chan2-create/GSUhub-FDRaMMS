import 'package:web/web.dart' as web;

import 'browser_storage.dart';

BrowserStorage createBrowserStorage() => _LocalStorage();

/// `window.localStorage`, under a `gsuhub.` prefix. Blocked or full storage
/// throws; that reads as nothing remembered, and a write that fails is
/// dropped.
class _LocalStorage implements BrowserStorage {
  static const String _prefix = 'gsuhub.';

  @override
  String? read(String key) {
    try {
      return web.window.localStorage.getItem('$_prefix$key');
    } on Object {
      return null;
    }
  }

  @override
  void write(String key, String value) {
    try {
      web.window.localStorage.setItem('$_prefix$key', value);
    } on Object {
      // Remembering is a convenience; the choice still applies now.
    }
  }
}
