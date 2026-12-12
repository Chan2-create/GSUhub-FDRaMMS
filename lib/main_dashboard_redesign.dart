import 'package:flutter/material.dart';

import 'features/dashboard_redesign/app_theme.dart';
import 'features/dashboard_redesign/dashboard_screen.dart';

/// A preview of the dashboard redesign on its own, with sample data and no
/// sign-in or database:
///
///   flutter run -d edge -t lib/main_dashboard_redesign.dart
///
/// It follows the system's light or dark setting.
void main() => runApp(const DashboardRedesignPreview());

class DashboardRedesignPreview extends StatelessWidget {
  const DashboardRedesignPreview({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'GSUhub · Dashboard',
    debugShowCheckedModeBanner: false,
    theme: DashboardTheme.light,
    darkTheme: DashboardTheme.dark,
    home: const DashboardScreen(),
  );
}
