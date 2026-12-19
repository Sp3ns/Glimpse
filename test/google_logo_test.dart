import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/widgets/google_logo.dart';

void main() {
  testWidgets('Google logo renders the official multicoloured G', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: RepaintBoundary(
            key: ValueKey('logo'),
            child: GoogleLogo(size: 96),
          ),
        ),
      ),
    ));
    await expectLater(find.byKey(const ValueKey('logo')), matchesGoldenFile('goldens/google_logo.png'));
  });

  testWidgets('Google logo paints all four official brand colours', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: RepaintBoundary(
            key: ValueKey('logo'),
            child: GoogleLogo(size: 96),
          ),
        ),
      ),
    ));
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('logo')));
    // Rasterisation uses real async I/O, which the fake test clock does not drive.
    final pixels = (await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return data!.buffer.asUint8List();
    }))!;

    const brand = {
      'blue': Color(0xFF4285F4),
      'green': Color(0xFF34A853),
      'yellow': Color(0xFFFBBC05),
      'red': Color(0xFFEA4335),
    };
    final found = <String>{};
    for (var i = 0; i + 3 < pixels.length; i += 4) {
      if (pixels[i + 3] < 200) continue; // ignore blended edges
      final color = Color.fromARGB(pixels[i + 3], pixels[i], pixels[i + 1], pixels[i + 2]);
      for (final entry in brand.entries) {
        final d = (color.r - entry.value.r).abs() + (color.g - entry.value.g).abs() + (color.b - entry.value.b).abs();
        if (d < 0.06) found.add(entry.key);
      }
    }
    expect(found, containsAll(['blue', 'green', 'yellow', 'red']));
  });
}
