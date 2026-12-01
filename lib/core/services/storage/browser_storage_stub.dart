import 'browser_storage.dart';

/// Not a browser: remembered for the session only.
BrowserStorage createBrowserStorage() => MemoryBrowserStorage();
