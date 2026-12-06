import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'browser_storage.dart';

/// [BrowserStorage] on the phones (2026-12-07): the app's own settings on
/// the device, so a choice such as the theme is still there when the app
/// is opened again. As in a browser, any read or write may fail, and a
/// failure reads as "nothing remembered".
class PhoneStorage implements BrowserStorage {
  PhoneStorage(this._preferences);

  final SharedPreferences _preferences;

  /// The device's settings, or null when they cannot be opened: the
  /// caller then keeps choices for the session only.
  static Future<PhoneStorage?> open() async {
    try {
      return PhoneStorage(await SharedPreferences.getInstance());
    } on Object {
      return null;
    }
  }

  @override
  String? read(String key) {
    try {
      return _preferences.getString(key);
    } on Object {
      return null;
    }
  }

  /// Seen by the next [read] at once; saved to the device in the
  /// background.
  @override
  void write(String key, String value) {
    try {
      unawaited(
        _preferences.setString(key, value).then<void>(
          (_) {},
          onError: (Object _) {},
        ),
      );
    } on Object {
      // Applies for this session; it simply will not be remembered.
    }
  }
}
