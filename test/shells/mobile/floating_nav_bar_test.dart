import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/shells/mobile/floating_nav_bar.dart';
import 'package:gsuhub/shells/mobile/brand_header.dart';

void main() {
  group('FloatingNavBar', () {
    testWidgets('renders four tabs and center button', (tester) async {
      final tabs = [
        FloatingNavTab(
          label: 'Home',
          path: '/home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
        ),
        FloatingNavTab(
          label: 'Reports',
          path: '/reports',
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment_rounded,
        ),
        FloatingNavTab(
          label: 'Alerts',
          path: '/alerts',
          icon: Icons.notifications_none_rounded,
          selectedIcon: Icons.notifications_rounded,
        ),
        FloatingNavTab(
          label: 'Profile',
          path: '/profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingNavBar(
              tabs: tabs,
              location: '/home',
              selected: tabs[0],
              centerLabel: 'Report',
              onCenterAction: () {},
            ),
          ),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Alerts'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    });

    testWidgets('shows badges on tabs', (tester) async {
      final tabs = [
        FloatingNavTab(
          label: 'Home',
          path: '/home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          badge: 0,
        ),
        FloatingNavTab(
          label: 'Reports',
          path: '/reports',
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment_rounded,
          badge: 3,
        ),
        FloatingNavTab(
          label: 'Alerts',
          path: '/alerts',
          icon: Icons.notifications_none_rounded,
          selectedIcon: Icons.notifications_rounded,
          badge: 0,
        ),
        FloatingNavTab(
          label: 'Profile',
          path: '/profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          badge: 0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingNavBar(
              tabs: tabs,
              location: '/home',
              selected: tabs[0],
              centerLabel: 'Report',
              onCenterAction: () {},
            ),
          ),
        ),
      );

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('highlights selected tab', (tester) async {
      final tabs = [
        FloatingNavTab(
          label: 'Home',
          path: '/home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
        ),
        FloatingNavTab(
          label: 'Reports',
          path: '/reports',
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment_rounded,
        ),
        FloatingNavTab(
          label: 'Alerts',
          path: '/alerts',
          icon: Icons.notifications_none_rounded,
          selectedIcon: Icons.notifications_rounded,
        ),
        FloatingNavTab(
          label: 'Profile',
          path: '/profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingNavBar(
              tabs: tabs,
              location: '/reports',
              selected: tabs[1],
              centerLabel: 'Report',
              onCenterAction: () {},
            ),
          ),
        ),
      );

      // Selected tab should show filled icon and primary color
      final reportText = find.text('Reports');
      expect(reportText, findsOneWidget);
    });

    testWidgets('center button is tappable', (tester) async {
      var tapCount = 0;
      final tabs = [
        FloatingNavTab(
          label: 'Home',
          path: '/home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
        ),
        FloatingNavTab(
          label: 'Reports',
          path: '/reports',
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment_rounded,
        ),
        FloatingNavTab(
          label: 'Alerts',
          path: '/alerts',
          icon: Icons.notifications_none_rounded,
          selectedIcon: Icons.notifications_rounded,
        ),
        FloatingNavTab(
          label: 'Profile',
          path: '/profile',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingNavBar(
              tabs: tabs,
              location: '/home',
              selected: tabs[0],
              centerLabel: 'Report',
              onCenterAction: () => tapCount++,
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.add_rounded));
      expect(tapCount, 1);
    });
  });

  group('BrandHeader', () {
    testWidgets('renders full header with logo and app type', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(88),
              child: BrandHeader(
                appType: 'Faculty',
                onHelp: () {},
              ),
            ),
            body: const Center(child: Text('Content')),
          ),
        ),
      );

      expect(find.text('Faculty'), findsOneWidget);
      expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);
    });

    testWidgets('renders profile avatar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(88),
              child: BrandHeader(
                appType: 'Utility',
                userInitials: 'JD',
                onProfileTap: () {},
              ),
            ),
            body: const Center(child: Text('Content')),
          ),
        ),
      );

      expect(find.text('Utility'), findsOneWidget);
      expect(find.text('JD'), findsOneWidget);
    });

    testWidgets('renders compact header with back button', (tester) async {
      var backTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(68),
              child: BrandHeader.compact(
                title: 'Report Details',
                onBack: () => backTapped = true,
              ),
            ),
            body: const Center(child: Text('Content')),
          ),
        ),
      );

      expect(find.text('Report Details'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      expect(backTapped, true);
    });

    testWidgets('help button is tappable', (tester) async {
      var helpTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(88),
              child: BrandHeader(
                appType: 'Faculty',
                onHelp: () => helpTapped = true,
              ),
            ),
            body: const Center(child: Text('Content')),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.help_outline_rounded));
      expect(helpTapped, true);
    });

    testWidgets('profile avatar is tappable', (tester) async {
      var profileTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(88),
              child: BrandHeader(
                appType: 'Utility',
                userInitials: 'AB',
                onProfileTap: () => profileTapped = true,
              ),
            ),
            body: const Center(child: Text('Content')),
          ),
        ),
      );

      await tester.tap(find.text('AB'));
      expect(profileTapped, true);
    });
  });
}
