// CloudySona pins: the 2px rose brand ring, the r1 corners, the well ground,
// and the image placeholder's shared stripes painter (1px text-4 at 18
// percent, 9px period).
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/img_placeholder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the slot wears the 2px rose ring on r1 at its size', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySona()));
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySonaBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, cloudyMocha.brandRing);
    expect((deco.border! as Border).top.width, 2);
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
    expect(
      tester.getSize(find.byKey(const ValueKey('cloudySonaBody'))).width,
      32,
    );
  });

  testWidgets('the empty slot paints the shared placeholder stripes', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySona()));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byKey(const ValueKey('cloudySonaBody')),
        matching: find.byType(CustomPaint),
      ),
    );
    final stripes = paint.painter! as CloudyStripes;
    expect(stripes.ground, cloudyMocha.well);
    expect(stripes.stripe, cloudyMocha.text4.withValues(alpha: 0.18));
  });

  test('the placeholder stripes sit 9 * sqrt2 apart horizontally', () async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 64, 28));
    CloudyStripes(
      cloudyMocha.well,
      cloudyMocha.text4.withValues(alpha: 0.18),
    ).paint(canvas, const Size(64, 28));
    final image = await recorder.endRecording().toImage(64, 28);
    final data = (await image.toByteData())!;
    Color at(int x, int y) {
      final i = (y * 64 + x) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    // A gap pixel (off the stripe) reads the well.
    expect(at(6, 14).toARGB32(), cloudyMocha.well.toARGB32());
    // Two stripe crossings along y=14 sit 9 * sqrt2 ~= 12.73px apart (the
    // web's 9px is the period perpendicular to the 45-degree lines).
    final crossings = <int>[];
    for (var x = 0; x < 64; x++) {
      if (at(x, 14).toARGB32() != cloudyMocha.well.toARGB32()) {
        if (crossings.isEmpty || x - crossings.last > 1) crossings.add(x);
      }
    }
    expect(crossings.length, greaterThanOrEqualTo(2));
    expect(crossings[1] - crossings[0], closeTo(12.73, 1));
  });
}
