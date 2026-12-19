import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/theme/mobile_theme_choice.dart';
import 'package:gsuhub/shells/mobile/brand_header.dart';
import 'package:gsuhub/shells/mobile/mobile_title_row.dart';

import '../support/fake_personnel_app.dart';
import '../support/fake_requestor_app.dart';

/// The profile pages (2026-11-13): a header with the person's initials,
/// name and role, then what their account holds in sections. The same
/// cards on the phone, for faculty and staff and for maintenance
/// personnel, and in the console as the administrator's My Profile.
void main() {
  /// Brings [finder] into view in the profile's list.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.dragUntilVisible(
      finder,
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('faculty and staff see who they are and what the account holds', (
    tester,
  ) async {
    final app = RequestorHarness();
    await app.pump(tester, start: RoutePaths.staffProfile);

    // The header: initials, name, email, role and that the account works.
    // Twice: the page's own header and the app header's avatar.
    expect(find.text('MS'), findsNWidgets(2));
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('Active account'), findsOneWidget);
    expect(find.text('Faculty'), findsWidgets);

    // Details: what is on file, and plainly what is not. The email, the
    // role and the status are in the header only (2026-12-16).
    expect(find.text('Details'), findsOneWidget);
    expect(find.text(fakeRequestorProfile().email), findsOneWidget);
    for (final repeated in ['EMAIL', 'ROLE', 'STATUS']) {
      expect(find.text(repeated), findsNothing, reason: repeated);
    }
    expect(find.text('College of Engineering'), findsOneWidget);
    expect(find.text('Not on file'), findsOneWidget, reason: 'no number');

    // Theirs is not a maintenance account: no Work section.
    await reveal(tester, find.text('MEMBER SINCE'));
    expect(find.text('Work'), findsNothing);
    expect(find.text('January 1, 2026'), findsOneWidget);

    // No Edit button: accounts are changed by the GSU office, and the
    // page says so.
    await reveal(tester, find.textContaining('ask the GSU office'));
    expect(find.textContaining('ask the GSU office'), findsOneWidget);
    expect(find.textContaining('Edit'), findsNothing);

    // Opened from the header's avatar since 2026-12-08, it is the account
    // only: the theme and Logout are in Settings.
    expect(find.widgetWithText(OutlinedButton, 'Logout'), findsNothing);
    expect(find.text(MobileThemeChoice.light.label), findsNothing);
  });

  testWidgets('the header avatar opens the profile over the page, and '
      'Back returns to it (2026-12-08)', (tester) async {
    await RequestorHarness().pump(tester, start: RoutePaths.staffHistory);
    await tester.tap(find.byKey(BrandHeader.profileKey));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(MobileTitleRow, 'History'), findsOneWidget);
  });

  testWidgets('maintenance personnel also see their trade and their load', (
    tester,
  ) async {
    final app = PersonnelHarness();
    await app.data.addPersonnel(fakeTechnician.uid, activeTaskCount: 2);
    await app.pump(tester, start: RoutePaths.personnelProfile);

    expect(find.text('Marcus Wright'), findsOneWidget);
    expect(find.text('Utility Personnel'), findsWidgets);

    await reveal(tester, find.text('Work'));
    expect(find.text('Electrical'), findsOneWidget);
    expect(find.text('2 work orders'), findsOneWidget);
  });

  testWidgets(
    'the administrator\'s My Profile shows the same, in the console',
    (tester) async {
      final app = PersonnelHarness(signedIn: fakeAdministrator);
      await app.data.addPersonnel(
        fakeAdministrator.uid,
        role: UserRole.admin,
        fullName: 'Ramon Dela Cruz',
      );
      await app.pump(
        tester,
        start: RoutePaths.adminProfile,
        size: const Size(1536, 900),
      );

      expect(find.text('My profile'), findsWidgets);
      // The page's, and the sidebar footer's since 2026-12-01.
      final name = find.text('Ramon Dela Cruz').last;
      expect(find.text('Ramon Dela Cruz'), findsNWidgets(2));
      expect(find.text('GSU Administrator'), findsWidgets);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('MEMBER SINCE'), findsOneWidget);
      // On a wide window the sections sit beside the header card.
      expect(
        tester.getTopLeft(find.text('Details')).dx,
        greaterThan(tester.getTopRight(name).dx),
      );
    },
  );
}
