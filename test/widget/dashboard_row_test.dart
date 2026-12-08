import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/theme/dashboard_tokens.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_row.dart';

/// Only one dashboard row is ever lit (2026-12-09): hovering one row in
/// Needs attention read as two, from a fade between rows and from a row
/// reached with Tab keeping its ring while the mouse lit another.
void main() {
  Future<Finder> pumpRows(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardRows(
            rows: [
              for (var i = 0; i < 3; i++)
                DashboardRow(
                  key: ValueKey('row-$i'),
                  semanticLabel: 'Row $i. Opens it.',
                  onTap: () {},
                  child: Text('Row $i'),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return find.byType(DashboardRow);
  }

  bool filled(WidgetTester tester, Finder row) => find
      .descendant(of: row, matching: find.byType(ColoredBox))
      .evaluate()
      .any((e) => (e.widget as ColoredBox).color == DashColors.hoverFill);

  bool ringed(WidgetTester tester, Finder row) => find
      .descendant(of: row, matching: find.byType(DecoratedBox))
      .evaluate()
      .any(
        (e) =>
            (e.widget as DecoratedBox).position ==
            DecorationPosition.foreground,
      );

  double chevron(WidgetTester tester, Finder row) => tester
      .widget<Opacity>(find.descendant(of: row, matching: find.byType(Opacity)))
      .opacity;

  List<int> lit(WidgetTester tester, Finder rows) => [
    for (var i = 0; i < 3; i++)
      if (filled(tester, rows.at(i)) ||
          ringed(tester, rows.at(i)) ||
          chevron(tester, rows.at(i)) > 0)
        i,
  ];

  testWidgets('moving between rows lights only the one under the mouse, '
      'on the very next frame', (tester) async {
    final rows = await pumpRows(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(rows.at(0)));
    await tester.pump();
    expect(lit(tester, rows), [0]);

    await mouse.moveTo(tester.getCenter(rows.at(1)));
    await tester.pump();
    expect(lit(tester, rows), [1]);

    await mouse.moveTo(tester.getCenter(rows.at(2)));
    await tester.pump();
    expect(lit(tester, rows), [2]);
  });

  testWidgets('a row reached with Tab is ringed, and the ring goes once the '
      'mouse moves onto another row', (tester) async {
    final rows = await pumpRows(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ringed(tester, rows.at(0)), isTrue);
    expect(chevron(tester, rows.at(0)), 1);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(rows.at(2)));
    await tester.pump();
    expect(lit(tester, rows), [2]);

    // Back on the keyboard, the focused row shows its ring again.
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(ringed(tester, rows.at(0)), isTrue);
  });
}
