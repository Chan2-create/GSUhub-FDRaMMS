import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/shells/admin/dashboard/dashboard_motion.dart';
import 'package:material_ui/material_ui.dart';

/// The dashboard's motion (2026-12-04): parts fade up once, the page in
/// under 400 ms, charts draw in once; none of it under reduced motion.
void main() {
  Widget host(Widget child, {bool reduced = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: child),
    ),
  );

  double opacityOf(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(of: find.text('part'), matching: find.byType(Opacity)),
      )
      .opacity;

  testWidgets('a part fades up, the last of many within 400 ms', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const DashboardEnter(index: 9, child: Text('part'))),
    );
    expect(opacityOf(tester), 0);
    await tester.pump(const Duration(milliseconds: 360));
    expect(opacityOf(tester), 1);
  });

  testWidgets('it arrives once: rebuilt, it stays', (tester) async {
    await tester.pumpWidget(
      host(const DashboardEnter(index: 0, child: Text('part'))),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      host(const DashboardEnter(index: 0, child: Text('part'))),
    );
    expect(opacityOf(tester), 1);
  });

  testWidgets('nothing moves under reduced motion', (tester) async {
    await tester.pumpWidget(
      host(const DashboardEnter(index: 3, child: Text('part')), reduced: true),
    );
    expect(find.byType(Opacity), findsNothing);
    expect(find.byType(Transform), findsNothing);

    double? seen;
    await tester.pumpWidget(
      host(
        ChartReveal(
          builder: (context, progress, _) {
            seen = progress;
            return const SizedBox();
          },
        ),
        reduced: true,
      ),
    );
    expect(seen, 1);
  });

  testWidgets('a chart draws in over 400 ms, its bar wiped, never squeezed', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 200,
          height: 12,
          child: ChartReveal(
            builder: (context, progress, child) =>
                BarWipe(progress: progress, child: child!),
            child: const Row(
              children: [
                Expanded(child: ColoredBox(color: Color(0xFF000000))),
                SizedBox(width: 2),
                Expanded(child: ColoredBox(color: Color(0xFF000000))),
              ],
            ),
          ),
        ),
      ),
    );
    // At the start the bar is laid out whole and clipped to nothing.
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Row)).width, 200);
    expect(tester.getSize(find.byType(ClipRect)).width, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getSize(find.byType(ClipRect)).width,
      inExclusiveRange(0, 200),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ClipRect), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
