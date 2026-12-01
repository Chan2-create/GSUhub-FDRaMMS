import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/storage/browser_storage.dart';

/// Whether the administrator has folded the sidebar to its icons
/// (2026-12-01), remembered per browser. Only where the full sidebar
/// fits: narrower windows show the icon rail regardless.
class SidebarCollapsedController extends Notifier<bool> {
  static const String storageKey = 'sidebar.collapsed';

  @override
  bool build() {
    try {
      return ref.read(browserStorageProvider).read(storageKey) == '1';
    } on Object {
      return false;
    }
  }

  void toggle() {
    state = !state;
    try {
      ref.read(browserStorageProvider).write(storageKey, state ? '1' : '0');
    } on Object {
      // Applies now; it simply will not be remembered.
    }
  }
}

final sidebarCollapsedProvider =
    NotifierProvider<SidebarCollapsedController, bool>(
      SidebarCollapsedController.new,
    );
