import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_typography.dart';

/// "← Work Order Reports" at the top of an inner page: back to its list.
///
/// In place of the page's own "Work Order Reports › #DR-2026-0012"
/// (2026-12-16): the bar above already shows that trail, so the number
/// stood on the page three times. The way back stays here, since the bar
/// shortens it on a laptop and leaves it out on a phone.
class BackLink extends StatelessWidget {
  const BackLink({required this.label, required this.path, super.key});

  final String label;
  final String path;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => context.go(path),
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: const Icon(Icons.arrow_back_rounded, size: 16),
    label: Text(label, style: AppType.label),
  );
}
