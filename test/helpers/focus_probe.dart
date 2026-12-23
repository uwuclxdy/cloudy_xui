// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focus keyline probe: a control painted on a known ground inside a
// repaint boundary, read back pixel by pixel. The web's
// `box-shadow: 0 0 0 1px var(--bg)` paints only outside the box, so a focused
// box shows its own fill (or the ground through a clear one) inside and bg
// only on the 1px rim; the page ground hides the difference, a card does not.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('cloudyFocusProbe');

/// [child] on [ground], 16px in from the top left of the probe's boundary
/// (whole-pixel origins, room for a ring).
Widget cloudyProbeGround({required Color ground, required Widget child}) =>
    Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundary,
        child: ColoredBox(
          color: ground,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );

/// Requests keyboard focus on the control [of] sits in: the traditional
/// highlight mode, the web's `:focus-visible`. The strategy resets at the
/// test's end.
void cloudyProbeFocus(WidgetTester tester, Finder of) {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  Focus.of(tester.element(of)).requestFocus();
}

/// The probe's capture scale: a logical pixel is 4x4 device pixels, so a
/// point mid-way across a 1px rim reads it whole, on a curve or on a
/// fractional edge alike.
const double _scale = 4;

/// The colours the probe painted at each global logical point, read off one
/// capture at [_scale].
Future<List<Color>> cloudyProbePixels(
  WidgetTester tester,
  List<Offset> points,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final capture = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _scale);
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (data!, width);
  });
  final (bytes, width) = capture!;
  return [
    for (final point in points)
      () {
        final local = boundary.globalToLocal(point) * _scale;
        final i = (local.dy.floor() * width + local.dx.floor()) * 4;
        return Color.fromARGB(
          bytes.getUint8(i + 3),
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        );
      }(),
  ];
}

/// Matches a colour by its 8-bit ARGB, printed as hex.
Matcher cloudyArgb(Color want) => predicate<Color>(
  (got) => got.toARGB32() == want.toARGB32(),
  '0x${want.toARGB32().toRadixString(16)}',
);
