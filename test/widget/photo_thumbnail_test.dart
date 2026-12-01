import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/widgets/photo_thumbnail.dart';

/// Photos shown small and opened large (2026-12-01).
void main() {
  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PhotoThumbnail(
              url: 'https://example.test/photo.jpg',
              width: 160,
              height: 120,
              semanticLabel: 'Photo 1 of the damage',
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('decodes at the size it is drawn, not the file\'s', (
    tester,
  ) async {
    await pump(tester);
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    // 160 logical pixels on a 2x screen.
    expect((image.image as ResizeImage).width, 320);
  });

  testWidgets('is a labelled button that opens the full photo', (
    tester,
  ) async {
    await pump(tester);
    expect(find.bySemanticsLabel('Photo 1 of the damage'), findsOneWidget);
    expect(find.byTooltip('Open the full photo'), findsOneWidget);

    await tester.tap(find.byType(PhotoThumbnail));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Dialog), findsNothing);
  });
}
