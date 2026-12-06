import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/storage/browser_storage.dart';

/// Light, dark, or as the phone is set: the mobile apps' theme choice,
/// independent of the console's choice (2026-12-05). Remembered per device
/// using local storage.
enum MobileThemeChoice {
  light('Light', Icons.light_mode_rounded),
  dark('Dark', Icons.dark_mode_rounded),
  system('System', Icons.brightness_auto_rounded);

  const MobileThemeChoice(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The brightness this choice draws in, given the phone's own.
  Brightness resolve(Brightness platform) => switch (this) {
    MobileThemeChoice.light => Brightness.light,
    MobileThemeChoice.dark => Brightness.dark,
    MobileThemeChoice.system => platform,
  };

  static MobileThemeChoice? fromName(String? name) {
    for (final choice in values) {
      if (choice.name == name) return choice;
    }
    return null;
  }
}

class MobileThemeChoiceController extends Notifier<MobileThemeChoice> {
  static const String storageKey = 'mobile_theme.choice';

  @override
  MobileThemeChoice build() {
    try {
      return MobileThemeChoice.fromName(
            ref.read(browserStorageProvider).read(storageKey),
          ) ??
          MobileThemeChoice.system;
    } on Object {
      return MobileThemeChoice.system;
    }
  }

  void choose(MobileThemeChoice choice) {
    state = choice;
    try {
      ref.read(browserStorageProvider).write(storageKey, choice.name);
    } on Object {
      // Applies now; it simply will not be remembered.
    }
  }
}

final mobileThemeChoiceProvider =
    NotifierProvider<MobileThemeChoiceController, MobileThemeChoice>(
      MobileThemeChoiceController.new,
    );
