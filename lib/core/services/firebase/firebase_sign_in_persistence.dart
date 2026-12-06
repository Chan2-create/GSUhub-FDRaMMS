import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart' show kIsWeb;

import '../sign_in_persistence.dart';

/// [SignInPersistence] on Firebase Authentication: on the web, `LOCAL`
/// (the browser's storage, kept after it closes) or `SESSION` (the tab's,
/// gone when it closes). Elsewhere Firebase has no choice to make — the
/// phone apps always keep the sign-in — so it does nothing.
class FirebaseSignInPersistence implements SignInPersistence {
  FirebaseSignInPersistence(this._auth);

  final fb.FirebaseAuth _auth;

  @override
  Future<void> keepSignedIn({required bool remember}) async {
    if (!kIsWeb) return;
    try {
      await _auth.setPersistence(
        remember ? fb.Persistence.LOCAL : fb.Persistence.SESSION,
      );
    } on Object {
      // Storage blocked or private browsing: the sign-in goes ahead with
      // Firebase's default rather than not at all.
    }
  }
}
