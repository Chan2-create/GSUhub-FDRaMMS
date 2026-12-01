import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'browser_storage_stub.dart'
    if (dart.library.js_interop) 'browser_storage_web.dart';

/// Small choices remembered per browser (2026-12-01): the dashboard's date
/// range, whether the sidebar is collapsed, the reports table's page size.
///
/// On the web, the browser's `localStorage`; elsewhere (the phone apps,
/// tests) a map kept in memory for the session. Every read and write is
/// allowed to fail — storage can be full, blocked or private — and a
/// failure reads as "nothing remembered", so each caller falls back to its
/// default.
abstract interface class BrowserStorage {
  String? read(String key);
  void write(String key, String value);
}

/// The browser's storage; overridden in tests with [MemoryBrowserStorage].
final browserStorageProvider = Provider<BrowserStorage>(
  (ref) => createBrowserStorage(),
);

/// A [BrowserStorage] kept in memory.
class MemoryBrowserStorage implements BrowserStorage {
  MemoryBrowserStorage([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;

  @override
  String? read(String key) => values[key];

  @override
  void write(String key, String value) => values[key] = value;
}
