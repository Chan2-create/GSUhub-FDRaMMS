import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/constants/app_colors.dart';
import 'package:gsuhub/core/widgets/app_data_table.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('striped rows use the clearer table stripe surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppDataTable<int>(
            columns: [
              AppTableColumn(label: 'Value', cell: (value) => Text('$value')),
            ],
            rows: const [1, 2],
          ),
        ),
      ),
    );

    final stripedRow = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.color == AppColors.tableStripe;
    });
    expect(stripedRow, findsOneWidget);
  });
}
