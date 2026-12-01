import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/di/repository_providers.dart';
import '../../../core/utils/result.dart';
import '../data/models/support_contact.dart';

/// The support contact saved in Settings, live (2026-12-02).
final supportContactStreamProvider = StreamProvider<Result<SupportContact>>(
  (ref) => ref.watch(configRepositoryProvider).watchSupportContact(),
);

/// The contact in force: the saved one, or empty while it loads or before
/// the migration that stores it has run.
final supportContactProvider = Provider<SupportContact>(
  (ref) => switch (ref.watch(supportContactStreamProvider)) {
    AsyncData(value: Success(:final value)) => value,
    _ => SupportContact.empty,
  },
);

/// The app's version as pubspec.yaml gives it, "1.2.0 (build 6)", or null
/// where it cannot be read (2026-12-02). On the web, Flutter's build
/// writes it to version.json beside the app, which this reads.
final appVersionProvider = FutureProvider<String?>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isEmpty) return null;
    return info.buildNumber.isEmpty
        ? info.version
        : '${info.version} (build ${info.buildNumber})';
  } on Object {
    // Tests, or a host that does not serve version.json: no version
    // rather than an error in the footer.
    return null;
  }
});
