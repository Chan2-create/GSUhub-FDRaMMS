import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/config/env.dart';
import 'core/di/service_providers.dart';
import 'core/services/firebase/fcm_notification_service.dart';
import 'core/services/firebase/firebase_initializer.dart';
import 'core/services/storage/browser_storage.dart';
import 'core/services/storage/phone_storage.dart';
import 'core/widgets/startup_error_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _startApp();
}

/// Runs the startup sequence, rendering either the app or an error screen.
///
/// Firebase is initialized *before* the router mounts, because every route
/// guard and repository the app builds needs working handles. Starting the
/// UI first and initializing in the background would mean the first frame
/// renders against services that may not exist yet.
Future<void> _startApp() async {
  if (Env.hasConflictingBackendFlags) {
    runApp(
      const StartupErrorScreen(
        failure: FirebaseStartupFailure(
          summary: 'Conflicting backend flags.',
          detail:
              'USE_EMULATOR=true and USE_LIVE_FIREBASE=true were both '
              'supplied. Pass one or neither: development builds use the '
              'emulators by default.',
          isConfigurationFailure: true,
        ),
      ),
    );
    return;
  }

  final config = AppConfig.fromEnvironment();
  if (config.supabaseConfigProblem case final problem?) {
    runApp(
      StartupErrorScreen(
        failure: FirebaseStartupFailure(
          summary: 'The database connection is not configured.',
          detail: problem,
          isConfigurationFailure: true,
        ),
      ),
    );
    return;
  }

  final startup = await FirebaseInitializer.initialize(config);

  switch (startup) {
    case FirebaseStartupFailure():
      // Retry re-runs the whole sequence rather than only reconnecting:
      // the usual cause is "emulators were not running yet", and by the
      // time the user taps Retry they have started them.
      runApp(StartupErrorScreen(failure: startup, onRetry: _startApp));

    case FirebaseStartupSuccess():
      registerBackgroundMessageHandler();

      // The phones keep small choices (the theme) on the device, read
      // before the first frame so the app opens in the saved theme; the
      // web keeps them in the browser (2026-12-07).
      final phoneStorage = kIsWeb ? null : await PhoneStorage.open();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(config),
            firebaseStartupProvider.overrideWithValue(startup),
            if (phoneStorage != null)
              browserStorageProvider.overrideWithValue(phoneStorage),
          ],
          child: const GsuhubApp(),
        ),
      );
  }
}
