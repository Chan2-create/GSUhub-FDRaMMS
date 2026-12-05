import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/app.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/errors/failures.dart';
import 'package:gsuhub/core/errors/supabase_error_mapper.dart';
import 'package:gsuhub/core/utils/result.dart';
import 'package:gsuhub/core/widgets/async_value_view.dart';
import 'package:material_ui/material_ui.dart';

/// Phase 6 of the console brief (2026-12-01): visible keyboard focus and
/// errors that say what to do next.
void main() {
  group('keyboard focus', () {
    final theme = GsuhubApp.theme();
    const focused = {WidgetState.focused};

    for (final (name, style) in [
      ('text', theme.textButtonTheme.style),
      ('filled', theme.filledButtonTheme.style),
      ('elevated', theme.elevatedButtonTheme.style),
      ('icon', theme.iconButtonTheme.style),
      ('outlined', theme.outlinedButtonTheme.style),
    ]) {
      test('a focused $name button draws a 2px primary ring', () {
        final side = style!.side!.resolve(focused);
        expect(side?.color, AppColors.primary);
        expect(side?.width, 2);
      });
    }

    test('an outlined button keeps its outline when not focused', () {
      final side = theme.outlinedButtonTheme.style!.side!.resolve({});
      expect(side, isNotNull);
      expect(side!.width, isNot(2));
    });

    test('rows and tiles get a stronger focus tint than Material\'s', () {
      expect(theme.focusColor.a, greaterThanOrEqualTo(0.16 - 0.001));
    });
  });

  group('friendly errors', () {
    test('an unexpected error maps to what to do next, not the exception', () {
      final failure = SupabaseErrorMapper.map(StateError('socket 42 closed'));
      expect(failure, isA<UnknownFailure>());
      expect(failure.message, UnknownFailure.defaultMessage);
      expect(failure.message, isNot(contains('socket')));
    });

    testWidgets('a thrown error shows the friendly message and Try again', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsyncValueView<int>(
              value: AsyncError<Result<int>>(
                StateError('Bad state: stream closed'),
                StackTrace.empty,
              ),
              data: (n) => Text('$n'),
              onRetry: () {},
            ),
          ),
        ),
      );

      expect(find.text(UnknownFailure.defaultMessage), findsOneWidget);
      expect(find.textContaining('Bad state'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('a thrown Failure shows its own message', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AsyncValueView<int>(
              value: AsyncError<Result<int>>(
                PermissionFailure('Only administrators can see this.'),
                StackTrace.empty,
              ),
              data: _number,
            ),
          ),
        ),
      );

      expect(find.text('Only administrators can see this.'), findsOneWidget);
    });
  });
}

Widget _number(int n) => Text('$n');
