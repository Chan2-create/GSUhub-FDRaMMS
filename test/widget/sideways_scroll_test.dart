import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/widgets/sideways_scroll.dart';

/// The sideways scroll of wide tables and the Kanban board (2026-12-13).
void main() {
  testWidgets(
    'scrolls on a computer without throwing, its scrollbar on the same '
    'controller',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: SidewaysScroll(child: SizedBox(width: 1600, height: 200)),
            ),
          ),
        ),
      );
      final scrollable = find.byType(Scrollable);

      await tester.drag(scrollable, const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.state<ScrollableState>(scrollable).position.pixels,
        greaterThan(0),
      );
      final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
      final view = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scrollbar.controller, isNotNull);
      expect(scrollbar.controller, same(view.controller));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
