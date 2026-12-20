import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/notifications/presentation/push_coordinator.dart';
import '../../features/user_management/data/models/app_user.dart';
import '../config/session_policy.dart';
import '../di/repository_providers.dart';
import '../di/service_providers.dart';
import '../errors/failures.dart';
import '../routing/route_guards.dart';
import '../services/auth_service.dart';
import '../services/storage/browser_storage.dart';
import '../utils/result.dart';
import 'inactivity_monitor.dart';

/// Ends a sign-in that has gone unused (Chris, 2026-11-14), on the console
/// and on both phone apps: 15 minutes without the person doing anything,
/// a warning with a countdown for the last two, then signed out and back
/// on the sign-in page, which says why.
///
/// Two clocks agree on it. This one, through [InactivityMonitor], is for
/// warning and for signing out cleanly. The database's is the one that
/// counts: while the person is active the app tells it so through
/// `touch_session`, at most once a minute, and past the limit it refuses
/// every read and every change, whatever token the client holds
/// (supabase/migrations/*_session_inactivity.sql). A refusal (PT401)
/// reaching the app ends the session here too, through the monitor.
///
/// Activity is anything `SessionActivityListener` hears: pointer events,
/// mouse movement, scrolling, keys, and the page changing.
///
/// The device keeps when the person last did anything (2026-12-20), so an
/// app closed and opened again past the limit goes straight to the sign-in
/// page, rather than showing the page it was left on until the database
/// refused it. And a session that ends shows the sign-in page at once;
/// signing out follows behind it.
class SessionWatch {
  SessionWatch(this._ref, this._monitor);

  final Ref _ref;
  final InactivityMonitor _monitor;

  /// Where the device keeps the last activity: the account and the time,
  /// as `<uid>|<milliseconds since epoch>`; empty once signed out.
  static const String activityKey = 'session.last_activity';

  /// How often activity is written down, at most, while it goes on. Going
  /// out of sight writes it at once.
  static const Duration _saveEvery = Duration(seconds: 10);

  String Function()? _location;
  void Function(String location)? _go;
  DateTime? _lastTouch;
  bool _touching = false;
  bool _ending = false;

  /// Who is signed in, and when their activity was last written down.
  String? _uid;
  DateTime? _savedAt;

  /// The page the session ended on, noted the moment it ended, before the
  /// router moved the person off it.
  String? _endedOn;

  /// The signed-in person's own account, watched live (2026-11-17).
  StreamSubscription<Result<AppUser>>? _account;

  /// The router's whereabouts and its `go`, handed over by the app: where
  /// the person was, and how to put them on the sign-in page.
  void attach({
    required String Function() location,
    required void Function(String location) go,
  }) {
    _location = location;
    _go = go;
  }

  /// Who is signed in, on every change. Watching begins with a sign-in
  /// and ends with any sign-out, including the one this class makes.
  ///
  /// [restored]: signed in already when the app opened. Past the limit
  /// since the activity the device last kept, the session ends there and
  /// then, without asking the database (2026-12-20).
  void userChanged(AuthUser? user, {bool restored = false}) {
    unawaited(_account?.cancel());
    _account = null;
    if (user == null) {
      _monitor.stop();
      _lastTouch = null;
      _ending = false;
      if (_uid != null) _forgetActivity();
      _uid = null;
      return;
    }
    _uid = user.uid;
    if (restored && _idlePastLimit(user.uid)) {
      // In a microtask: this can be heard while the app is still being
      // built, when what the widgets watch may not change. No frame comes
      // in between, so the page it was left on is never drawn.
      scheduleMicrotask(() {
        if (_uid != user.uid || _monitor.isWatching) return;
        _monitor
          ..start()
          ..expire();
      });
      return;
    }
    _monitor.start();
    _saveActivity(force: true);
    unawaited(_touchBackend());
    _watchAccount(user.uid);
  }

  /// Ends the session the moment an administrator deactivates the account
  /// or changes its role (2026-11-17), on every device it is signed in on.
  ///
  /// The account's own row is watched live (it stays readable to its owner
  /// whatever happens to it), and every change to it asks the database
  /// where this session stands: the database compares this sign-in with
  /// when the account's sessions were ended, which the row alone cannot.
  /// Asking is not activity: it does not keep an idle session alive.
  void _watchAccount(String uid) {
    _account = _ref.read(userRepositoryProvider).watchById(uid).listen((
      result,
    ) {
      if (result.isSuccess) unawaited(checkAccount());
    });
  }

  /// Asks the database where the session stands, and ends it if it has.
  Future<void> checkAccount() async {
    if (!_monitor.isWatching || _ending) return;
    final result = await _ref.read(sessionRepositoryProvider).state();
    if (result case Success(value: final reason?)) {
      _monitor.expire(reason: reason);
    }
  }

  /// The person did something. Not once the session has ended: the move
  /// to the sign-in page is no sign of anyone there.
  void activity() {
    if (!_monitor.isWatching || _monitor.phase == SessionPhase.expired) {
      return;
    }
    _monitor.touch();
    _saveActivity();
    final last = _lastTouch;
    if (last == null ||
        _monitor.now().difference(last) >= SessionPolicy.touchInterval) {
      unawaited(_touchBackend());
    }
  }

  /// A phone app came back to the foreground: its timers may have slept
  /// with it, so the clock is read now.
  void resumed() => _monitor.check();

  /// The app went out of sight: what the person last did is written down
  /// now, in case it is not opened again until after it has been closed.
  void hidden() => _saveActivity(force: true);

  /// What the monitor reports. Expiry ends the session, in a microtask so
  /// the monitor finishes notifying before it is stopped.
  void monitorChanged() {
    if (_monitor.phase == SessionPhase.expired) {
      _endedOn ??= _location?.call();
      scheduleMicrotask(_endExpired);
    }
  }

  /// "Sign out now" on the warning: a chosen Logout, with no notice.
  Future<void> signOutNow() => _end(expired: false);

  Future<void> _touchBackend() async {
    if (_touching || _ending) return;
    _touching = true;
    _lastTouch = _monitor.now();
    try {
      final result = await _ref.read(sessionRepositoryProvider).touch();
      if (result case Error(failure: SessionExpiredFailure(:final reason))) {
        _monitor.expire(reason: reason);
      }
    } finally {
      _touching = false;
    }
  }

  Future<void> _endExpired() => _end(expired: true);

  Future<void> _end({required bool expired}) async {
    if (_ending) return;
    _ending = true;
    final location = _endedOn ?? _location?.call();
    _endedOn = null;
    final reason = _monitor.endReason;
    unawaited(_account?.cancel());
    _account = null;
    _monitor.stop();
    _forgetActivity();
    // The phone's push token goes first, while the account can still clear
    // it, as the Profile page's Logout does. Nothing for the console.
    final push = _ref.read(pushCoordinatorProvider);
    final auth = _ref.read(authControllerProvider.notifier);
    if (!expired) {
      await push.signOutDevice();
      await auth.signOut();
      if (location != null) _go?.call(AppRouteGuard.loginPageFor(location));
      return;
    }
    // An ended session is on the sign-in page at once (2026-12-20): the
    // router has taken the person as signed out since the monitor said so
    // (`InactivityMonitor.ended`). The token and the sign-out follow.
    final signingOut = auth.signOutExpired(
      reason: reason,
      first: push.signOutDevice,
    );
    if (location != null) {
      // Signing in again after an idle sign-out returns to the page the
      // session ended on. An account deactivated or given another role
      // starts over at the sign-in page: the page it was on may be none of
      // theirs now. So does a chosen Logout, above.
      _go?.call(
        reason == SessionEndReason.idle
            ? AppRouteGuard.signedOutLocationFor(
                location,
                showInactivityNotice: true,
              )
            : AppRouteGuard.loginPageFor(location),
      );
    }
    await signingOut;
  }

  /// Whether the device last saw [uid] do anything longer ago than the
  /// limit. Nothing kept, or kept for someone else, is not.
  bool _idlePastLimit(String uid) {
    final saved = _storage.read(activityKey) ?? '';
    final cut = saved.lastIndexOf('|');
    if (cut < 0 || saved.substring(0, cut) != uid) return false;
    final millis = int.tryParse(saved.substring(cut + 1));
    if (millis == null) return false;
    final last = DateTime.fromMillisecondsSinceEpoch(millis);
    return _monitor.now().difference(last) >= _monitor.limit;
  }

  void _saveActivity({bool force = false}) {
    final uid = _uid;
    final last = _monitor.lastActivity;
    if (uid == null || last == null) return;
    final saved = _savedAt;
    if (!force && saved != null && last.difference(saved) < _saveEvery) {
      return;
    }
    _savedAt = last;
    _storage.write(activityKey, '$uid|${last.millisecondsSinceEpoch}');
  }

  void _forgetActivity() {
    _savedAt = null;
    _storage.write(activityKey, '');
  }

  BrowserStorage get _storage => _ref.read(browserStorageProvider);
}

/// Lives as long as the app: watching whoever is signed in.
final sessionWatchProvider = Provider<SessionWatch>((ref) {
  final monitor = ref.watch(inactivityMonitorProvider);
  final watch = SessionWatch(ref, monitor);
  monitor.addListener(watch.monitorChanged);
  ref
    ..listen(authStateProvider, (previous, next) {
      // Still finding out who is signed in.
      if (next.isLoading && !next.hasValue) return;
      watch.userChanged(
        next.value,
        // Signed in already as the app opened, not just now.
        restored:
            previous == null || (previous.isLoading && !previous.hasValue),
      );
    }, fireImmediately: true)
    ..onDispose(() {
      monitor.removeListener(watch.monitorChanged);
      unawaited(watch._account?.cancel());
      // The app is going; the clock it drove stops with it.
      monitor.stop();
    });
  return watch;
});
