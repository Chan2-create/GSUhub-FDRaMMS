import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/account_status.dart';
import 'package:gsuhub/core/enums/user_role.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/routing/route_paths.dart';
import 'package:gsuhub/core/utils/result.dart';

import '../support/fake_requestor_app.dart';

/// Faculty and staff sign-in and sign-up (Figma `193:310`, `194:455`,
/// Objective 3.A) inside the real app and router.
void main() {
  Finder field(String hint) => find.widgetWithText(TextField, hint);

  /// Taps [link], a tappable span inside a paragraph. In place of
  /// tapOnText, which adds the span's position to the paragraph's without
  /// the transform between them, so it misses on the sign-up card, drawn
  /// smaller to fit the phone (2026-12-05).
  Future<void> tapLink(WidgetTester tester, String link) async {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains(link),
      ),
    );
    final text = paragraph.text.toPlainText();
    final start = text.indexOf(link);
    final box = paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + link.length),
        )
        .first;
    await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
  }

  group('sign-in', () {
    testWidgets("shows the design's card", (tester) async {
      await RequestorHarness(signedIn: null).pump(tester);

      expect(currentPath(tester), RoutePaths.staffLogin);
      expect(find.text('DAVAO ORIENTAL STATE UNIVERSITY'), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
      // "Username" in the design: Firebase signs in by email.
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('LOGIN TO DASHBOARD'), findsOneWidget);
      expect(find.text('CREATE ACCOUNT'), findsOneWidget);
    });

    testWidgets('an empty form says what is missing and signs nobody in', (
      tester,
    ) async {
      final app = RequestorHarness(signedIn: null);
      await app.pump(tester);

      await tester.tap(find.text('LOGIN TO DASHBOARD'));
      await tester.pumpAndSettle();

      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(app.auth.signInCalls, 0);
    });

    testWidgets('a requestor who signs in lands on their home screen', (
      tester,
    ) async {
      final app = RequestorHarness(signedIn: null);
      await app.pump(tester);

      await tester.enterText(
        field('e.g. juan.dc@dorsu.edu.ph'),
        'faculty@dorsu.edu.ph',
      );
      await tester.enterText(field('••••••••'), 'password123');
      await tester.tap(find.text('LOGIN TO DASHBOARD'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffHome);
      expect(find.textContaining('Madayaw, Maria!'), findsOneWidget);
    });

    testWidgets('an account awaiting approval is told so, and stays out', (
      tester,
    ) async {
      final app = RequestorHarness(signedIn: null);
      app.auth.signInResult = const Result.failure(
        PermissionFailure(
          'Your account is waiting for approval by the GSU administrator. '
          'You can sign in once it has been approved.',
        ),
      );
      await app.pump(tester);

      await tester.enterText(
        field('e.g. juan.dc@dorsu.edu.ph'),
        'new.faculty@dorsu.edu.ph',
      );
      await tester.enterText(field('••••••••'), 'password123');
      await tester.tap(find.text('LOGIN TO DASHBOARD'));
      await tester.pumpAndSettle();

      expect(find.textContaining('waiting for approval'), findsOneWidget);
      expect(currentPath(tester), RoutePaths.staffLogin);
    });

    testWidgets('a wrong password gets the deliberately vague message', (
      tester,
    ) async {
      final app = RequestorHarness(signedIn: null);
      app.auth.signInResult = const Result.failure(
        PermissionFailure('Incorrect email or password.'),
      );
      await app.pump(tester);

      await tester.enterText(
        field('e.g. juan.dc@dorsu.edu.ph'),
        'faculty@dorsu.edu.ph',
      );
      await tester.enterText(field('••••••••'), 'wrongpass');
      await tester.tap(find.text('LOGIN TO DASHBOARD'));
      await tester.pumpAndSettle();

      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('the password field has an eye that shows and hides it', (
      tester,
    ) async {
      await RequestorHarness(signedIn: null).pump(tester);
      await tester.enterText(field('••••••••'), 'Secret#2026');

      TextField password() => tester.widget<TextField>(field('••••••••'));
      expect(password().obscureText, isTrue);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(password().obscureText, isFalse);
      expect(find.byTooltip('Hide password'), findsOneWidget);
      // What was typed is still there, and nothing was submitted.
      expect(password().controller!.text, 'Secret#2026');

      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(password().obscureText, isTrue);
    });

    testWidgets('CREATE ACCOUNT opens the sign-up', (tester) async {
      await RequestorHarness(signedIn: null).pump(tester);

      await tester.tap(find.text('CREATE ACCOUNT'));
      await tester.pumpAndSettle();

      expect(currentPath(tester), RoutePaths.staffSignUp);
      expect(find.text('Create Account'), findsOneWidget);
    });
  });

  group('sign-up', () {
    Future<RequestorHarness> openSignUp(WidgetTester tester) async {
      final app = RequestorHarness(signedIn: null);
      await app.pump(tester, start: RoutePaths.staffSignUp);
      return app;
    }

    /// Faculty or Utility, from I AM A (2026-11-26).
    Future<void> chooseRole(WidgetTester tester, String name) async {
      final dropdown = find.byKey(const ValueKey('sign-up-role'));
      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    Future<void> fillIn(
      WidgetTester tester, {
      String name = 'Liza Mae Tan',
      String email = 'Liza.Tan@dorsu.edu.ph',
      String? role = 'Faculty',
      String password = 'Horse#Bat12',
      String? confirm,
      bool acceptTerms = true,
    }) async {
      await tester.enterText(field('e.g. Juan Dela Cruz'), name);
      await tester.enterText(field('juan.dc@dorsu.edu.ph'), email);
      if (role != null) await chooseRole(tester, role);
      await tester.enterText(field('••••••••').at(0), password);
      await tester.enterText(field('••••••••').at(1), confirm ?? password);
      if (acceptTerms) {
        final box = find.byKey(const ValueKey('sign-up-terms'));
        await tester.ensureVisible(box);
        await tester.pumpAndSettle();
        await tester.tap(box);
        await tester.pumpAndSettle();
      }
    }

    Future<void> register(WidgetTester tester) async {
      await tester.ensureVisible(find.text('REGISTER'));
      await tester.tap(find.text('REGISTER'));
      await tester.pumpAndSettle();
    }

    testWidgets("shows the design's fields", (tester) async {
      await openSignUp(tester);

      for (final label in [
        'Create Account',
        'Create An Account and Report',
        'FULL NAME',
        'EMAIL',
        'I AM A',
        'PASSWORD',
        'CONFIRM PASSWORD',
        'REGISTER',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // The department step is gone (2026-11-26).
      expect(find.text('DEPARTMENT / FACULTY'), findsNothing);
    });

    testWidgets('an incomplete form marks each problem and sends nothing', (
      tester,
    ) async {
      final app = await openSignUp(tester);

      await fillIn(
        tester,
        email: 'liza@dorsu',
        role: null,
        password: 'short',
        confirm: 'other',
        acceptTerms: false,
      );
      await register(tester);

      expect(
        find.text('Enter a valid email address, such as juan.dc@dorsu.edu.ph.'),
        findsOneWidget,
      );
      expect(find.text('Choose Faculty or Utility.'), findsOneWidget);
      expect(
        find.text(
          'Your password still needs: 8–12 characters, one uppercase '
          r'letter, one number, one special character (e.g., @ # $ ! % &).',
        ),
        findsOneWidget,
      );
      expect(find.text('The passwords do not match.'), findsOneWidget);
      expect(
        find.text(
          'Accept the Terms of Use and Privacy Notice to create an account.',
        ),
        findsOneWidget,
      );
      expect(app.auth.registered, isEmpty);
      expect(app.users.created, isEmpty);
    });

    testWidgets('a complete form files a request and returns to sign-in', (
      tester,
    ) async {
      final app = await openSignUp(tester);

      await fillIn(tester);
      await register(tester);

      expect(app.auth.registered, ['liza.tan@dorsu.edu.ph']);
      final profile = app.users.created.single;
      expect(profile.role, UserRole.requestor);
      expect(profile.accountStatus, AccountStatus.pending);
      expect(profile.department, isNull, reason: 'no department is asked for');
      expect(profile.contactNumber, isNull);

      expect(currentPath(tester), RoutePaths.staffLogin);
      expect(find.textContaining('must approve it'), findsOneWidget);
    });

    testWidgets('Utility signs up a maintenance account, waiting for approval '
        'like any sign-up (2026-11-26)', (tester) async {
      final app = await openSignUp(tester);

      await fillIn(tester, role: 'Utility');
      await register(tester);

      final profile = app.users.created.single;
      expect(profile.role, UserRole.maintenancePersonnel);
      expect(profile.accountStatus, AccountStatus.pending);
      expect(currentPath(tester), RoutePaths.staffLogin);
      expect(find.textContaining('must approve it'), findsOneWidget);
    });

    testWidgets('I AM A offers Faculty and Utility only, and no department '
        'list is read', (tester) async {
      final app = await openSignUp(tester);
      final dropdown = find.byKey(const ValueKey('sign-up-role'));
      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      expect(find.text('Faculty').last, findsOneWidget);
      expect(find.text('Utility').last, findsOneWidget);
      expect(find.text('Faculty and staff who report damage'), findsOneWidget);
      expect(find.text('Maintenance and utility staff of GSU'), findsOneWidget);
      expect(find.text('Administrator'), findsNothing);
      expect(app.departments.reads, 0);
    });

    testWidgets('the requirements under the password tick off as it is '
        'typed, and both password fields have the eye', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSignUp(tester);

      Finder met(String label) => find.bySemanticsLabel('$label: met');
      Finder notYet(String label) => find.bySemanticsLabel('$label: not yet');

      const rules = [
        '8–12 characters',
        'One uppercase letter',
        'One lowercase letter',
        'One number',
        r'One special character (e.g., @ # $ ! % &)',
      ];

      // At rest the form fits the phone; the list comes with the field.
      expect(notYet('8–12 characters'), findsNothing);

      // Entering the field shows every rule, none met yet.
      final password = field('••••••••').at(0);
      await tester.ensureVisible(password);
      await tester.pumpAndSettle();
      await tester.tap(password);
      await tester.pump();
      for (final rule in rules) {
        expect(notYet(rule), findsOneWidget, reason: rule);
      }

      await tester.enterText(password, 'g');
      await tester.pump();
      expect(notYet('8–12 characters'), findsOneWidget);
      expect(notYet('One uppercase letter'), findsOneWidget);
      expect(met('One lowercase letter'), findsOneWidget);

      await tester.enterText(password, 'Gsuhub');
      await tester.pump();
      expect(notYet('8–12 characters'), findsOneWidget);
      expect(met('One uppercase letter'), findsOneWidget);
      expect(met('One lowercase letter'), findsOneWidget);
      expect(notYet('One number'), findsOneWidget);

      // A hyphen is not one of the special characters Firebase counts.
      await tester.enterText(password, 'Gsuhub-2026');
      await tester.pump();
      expect(notYet(rules.last), findsOneWidget);

      await tester.enterText(password, 'Gsuhub#2026');
      await tester.pump();
      for (final rule in rules) {
        expect(met(rule), findsOneWidget, reason: rule);
      }

      expect(find.byTooltip('Show password'), findsNWidgets(2));
      semantics.dispose();
    });

    testWidgets('the password takes no spaces and no more than 12 '
        'characters, and counts them', (tester) async {
      await openSignUp(tester);
      final password = field('••••••••').at(0);
      String typed() => tester.widget<TextField>(password).controller!.text;

      expect(find.text('0/12'), findsOneWidget);

      await tester.enterText(password, 'Gsuhu');
      await tester.pump();
      expect(find.text('5/12'), findsOneWidget);

      // Spaces are not let in, typed or pasted.
      await tester.enterText(password, 'Gsu hub#20 26');
      await tester.pump();
      expect(typed(), 'Gsuhub#2026');
      expect(find.text('11/12'), findsOneWidget);

      // Nor a thirteenth character.
      await tester.enterText(password, 'Gsuhub#2026xyz');
      await tester.pump();
      expect(typed(), 'Gsuhub#2026x');
      expect(find.text('12/12'), findsOneWidget);

      // Confirm Password takes the same.
      final confirm = field('••••••••').at(1);
      await tester.enterText(confirm, 'Gsu hub#2026xyz');
      await tester.pump();
      expect(
        tester.widget<TextField>(confirm).controller!.text,
        'Gsuhub#2026x',
      );
    });

    testWidgets('the eye shows and hides each password without clearing '
        'it', (tester) async {
      await openSignUp(tester);
      bool hidden(int i) =>
          tester.widget<TextField>(field('••••••••').at(i)).obscureText;

      await tester.enterText(field('••••••••').at(0), 'Gsuhub#2026');
      await tester.enterText(field('••••••••').at(1), 'Gsuhub#2026');
      expect(hidden(0), isTrue);
      expect(hidden(1), isTrue);

      final eye = find.byTooltip('Show password').first;
      await tester.ensureVisible(eye);
      await tester.pumpAndSettle();
      await tester.tap(eye);
      await tester.pump();
      expect(hidden(0), isFalse);
      expect(hidden(1), isTrue, reason: 'each field has its own eye');
      expect(find.byTooltip('Hide password'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('••••••••').at(0)).controller!.text,
        'Gsuhub#2026',
      );

      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(hidden(0), isTrue);
      expect(
        tester.widget<TextField>(field('••••••••').at(0)).controller!.text,
        'Gsuhub#2026',
      );
    });

    testWidgets('Confirm Password says whether it matches as it is typed', (
      tester,
    ) async {
      await openSignUp(tester);
      final password = field('••••••••').at(0);
      final confirm = field('••••••••').at(1);

      await tester.enterText(password, 'Gsuhub#2026');
      await tester.pump();
      expect(find.text('Passwords match'), findsNothing);
      expect(find.text('The passwords do not match.'), findsNothing);

      await tester.enterText(confirm, 'Gsuhub#20');
      await tester.pump();
      expect(find.text('The passwords do not match.'), findsOneWidget);

      await tester.enterText(confirm, 'Gsuhub#2026');
      await tester.pump();
      expect(find.text('Passwords match'), findsOneWidget);
      expect(find.text('The passwords do not match.'), findsNothing);

      // A change to the password above is caught too.
      await tester.enterText(password, 'Gsuhub#2027');
      await tester.pump();
      expect(find.text('The passwords do not match.'), findsOneWidget);
    });

    testWidgets('a mismatched password creates nothing', (tester) async {
      final app = await openSignUp(tester);

      await fillIn(tester, confirm: 'Horse#Bat13');
      await register(tester);

      // Said once: the form's error takes the live line's place.
      expect(find.text('The passwords do not match.'), findsOneWidget);
      expect(app.auth.registered, isEmpty);
      expect(app.users.created, isEmpty);
    });

    testWidgets('without the terms accepted nothing is created; the notice '
        'opens from its name and I Agree ticks the box', (tester) async {
      final app = await openSignUp(tester);

      await fillIn(tester, acceptTerms: false);
      await register(tester);
      expect(
        find.text(
          'Accept the Terms of Use and Privacy Notice to create an account.',
        ),
        findsOneWidget,
      );
      expect(app.auth.registered, isEmpty);

      await tester.ensureVisible(find.textContaining('I agree to the'));
      await tester.pumpAndSettle();
      await tapLink(tester, 'Terms and Privacy Notice');
      await tester.pumpAndSettle();
      expect(find.text('Your rights'), findsOneWidget);
      await tester.tap(find.text('I Agree'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Checkbox>(find.byKey(const ValueKey('sign-up-terms')))
            .value,
        isTrue,
      );
      expect(
        find.text(
          'Accept the Terms of Use and Privacy Notice to create an account.',
        ),
        findsNothing,
      );
      await register(tester);
      expect(app.auth.registered, ['liza.tan@dorsu.edu.ph']);
    });

    testWidgets('an address already in use is reported', (tester) async {
      final app = await openSignUp(tester);
      app.auth.registerResult = const Result.failure(
        ValidationFailure('An account already exists for that email address.'),
      );

      await fillIn(tester);
      await register(tester);

      expect(
        find.text('An account already exists for that email address.'),
        findsOneWidget,
      );
      expect(currentPath(tester), RoutePaths.staffSignUp);
    });

    testWidgets('a signed-in requestor is moved past the sign-up', (
      tester,
    ) async {
      await RequestorHarness().pump(tester, start: RoutePaths.staffSignUp);

      expect(currentPath(tester), RoutePaths.staffHome);
    });
  });
}
