// What the redesign's screenshot harnesses share (2026-12-05): the
// folder, the app's icon font, decoded images, real shadows.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where [name].png goes: [dir] as given if absolute, else from the repo
/// root.
Uri shotFile(String dir, String name) {
  final absolute = RegExp(r'^([A-Za-z]:|/)').hasMatch(dir);
  return Uri.file(
    absolute ? '$dir/$name.png' : '${Directory.current.path}/$dir/$name.png',
  );
}

/// Material's icon font, which a widget test does not load by itself.
Future<void> loadIconFont() async {
  final flutter = Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter';
  final font = File(
    '$flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (!font.existsSync()) return;
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
  await loader.load();
}

/// Every image in assets/images decoded, so photos and the logo are in
/// the picture: a widget test does not wait for images by itself.
Future<void> _images(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp));
  final files = Directory('assets/images')
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'\.(png|jpe?g)$').hasMatch(f.path))
      .map((f) => 'assets/images/${f.uri.pathSegments.last}');
  await tester.runAsync(() async {
    for (final path in files) {
      await precacheImage(AssetImage(path), context);
    }
  });
}

/// Draws the app as it stands into [dir]/[name].png.
Future<void> shoot(WidgetTester tester, String dir, String name) async {
  // Real shadows: a widget test draws elevation as a solid black outline
  // unless told otherwise. Put back before the test ends, as the test
  // framework checks.
  debugDisableShadows = false;
  try {
    for (final element in find.byType(Material).evaluate()) {
      element.markNeedsBuild();
    }
    await tester.pumpAndSettle();
    await _images(tester);
    // Rebuilt, so the decoded images are drawn.
    for (final element in find.byType(Image).evaluate()) {
      element.markNeedsBuild();
    }
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(shotFile(dir, name)),
    );
  } finally {
    debugDisableShadows = true;
  }
}

/// The window at [size], one pixel to one point, put back after.
void windowSize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}
