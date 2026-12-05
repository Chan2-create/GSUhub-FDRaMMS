import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/widgets/filter_select.dart';
import 'package:material_ui/material_ui.dart';

/// The "All …" option is how a filter is cleared, and it carries no value.
/// A popup menu treats a null selection as a cancel, so the option has to
/// reach [FilterSelect.onChanged] some other way.
void main() {
  testWidgets('rounded filter style uses a soft outlined chevron control', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FilterSelect<String>(
            placeholder: 'Action',
            style: FilterSelectStyle.rounded,
            value: null,
            onChanged: (_) {},
            options: const [FilterOption(value: null, label: 'All actions')],
          ),
        ),
      ),
    );

    final control = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.borderRadius == BorderRadius.circular(12) &&
          decoration.color == AppColors.surface;
    });
    expect(control, findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
  });

  testWidgets('choosing the "all" option clears the filter', (tester) async {
    String? selected = 'plumbing';
    final changes = <String?>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => FilterSelect<String>(
              placeholder: 'Damage Type',
              value: selected,
              onChanged: (value) => setState(() {
                changes.add(value);
                selected = value;
              }),
              options: const [
                FilterOption(value: null, label: 'All damage types'),
                FilterOption(value: 'plumbing', label: 'Plumbing'),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Plumbing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All damage types').last);
    await tester.pumpAndSettle();

    expect(changes, [null]);
    expect(find.text('Damage Type'), findsOneWidget);
  });
}
