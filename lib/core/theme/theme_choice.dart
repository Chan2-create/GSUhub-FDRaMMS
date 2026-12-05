import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/storage/browser_storage.dart';

/// Light, dark, or as the computer is set (2026-12-02): the console's
/// choice in the account menu, remembered per browser. The phone apps
/// follow the phone's own setting instead (2026-12-05).
enum ThemeChoice {
  light('Light', Icons.light_mode_rounded),
  dark('Dark', Icons.dark_mode_rounded),
  system('System', Icons.brightness_auto_rounded);

  const ThemeChoice(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The brightness this choice draws in, given the computer's own.
  Brightness resolve(Brightness platform) => switch (this) {
    ThemeChoice.light => Brightness.light,
    ThemeChoice.dark => Brightness.dark,
    ThemeChoice.system => platform,
  };

  static ThemeChoice? fromName(String? name) {
    for (final choice in values) {
      if (choice.name == name) return choice;
    }
    return null;
  }
}

class ThemeChoiceController extends Notifier<ThemeChoice> {
  static const String storageKey = 'theme.choice';

  @override
  ThemeChoice build() {
    try {
      return ThemeChoice.fromName(
            ref.read(browserStorageProvider).read(storageKey),
          ) ??
          ThemeChoice.light;
    } on Object {
      // Storage blocked or full: the default, as if nothing were saved.
      return ThemeChoice.light;
    }
  }

  void choose(ThemeChoice choice) {
    state = choice;
    try {
      ref.read(browserStorageProvider).write(storageKey, choice.name);
    } on Object {
      // Applies now; it simply will not be remembered.
    }
  }
}

final themeChoiceProvider =
    NotifierProvider<ThemeChoiceController, ThemeChoice>(
      ThemeChoiceController.new,
    );
