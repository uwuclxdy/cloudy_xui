// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Things of one colour each, and a look at the picture for one that is cut: in
// every frame each of them is there from its first line of pixels to its last,
// or not at all.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The colours a [Thing] can have, told apart at any strength.
const List<Color> thingColours = [
  Color(0xFFFF0000),
  Color(0xFF00FF00),
  Color(0xFF0000FF),
  Color(0xFFFFFF00),
  Color(0xFF00FFFF),
  Color(0xFFFF00FF),
];

/// How high a [Thing] is.
const double thingHeight = 20;

/// A bar of the colour [index], as wide as it may be.
class Thing extends StatelessWidget {
  /// Draws the bar.
  const Thing(this.index, {super.key});

  /// Which of the [thingColours] it has.
  final int index;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: thingHeight,
    child: CustomPaint(painter: _Bar(thingColours[index]), size: Size.infinite),
  );
}

class _Bar extends CustomPainter {
  const _Bar(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = colour);

  @override
  bool shouldRepaint(_Bar oldDelegate) => oldDelegate.colour != colour;
}

/// The thickness of each [Thing] in the picture of [boundary], in lines of
/// pixels down its middle; those nearly invisible are left out.
Future<Map<int, int>> thingsSeen(WidgetTester tester, Finder boundary) async {
  final box = tester.renderObject<RenderRepaintBoundary>(boundary);
  final (bytes, width, height) = (await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    final result = (data!, image.width, image.height);
    image.dispose();
    return result;
  }))!;
  final seen = <int, int>{};
  for (var y = 0; y < height; y++) {
    final index = _thingAt(bytes, 4 * (y * width + width ~/ 2));
    if (index != null) seen[index] = (seen[index] ?? 0) + 1;
  }
  return seen;
}

// A channel is lit when it stands nearer to the brightest one than to the
// darkest, whatever ground shines through.
int? _thingAt(ByteData bytes, int at) {
  final rgb = [for (var i = 0; i < 3; i++) bytes.getUint8(at + i)];
  final darkest = rgb.reduce(math.min);
  final range = rgb.reduce(math.max) - darkest;
  if (range < 80) return null;
  final lit = [for (final channel in rgb) channel - darkest > range / 2];
  final index = thingColours.indexWhere((colour) {
    final own = [colour.r, colour.g, colour.b];
    return [for (final channel in own) channel > 0.5].toString() ==
        lit.toString();
  });
  return index < 0 ? null : index;
}

/// Pumps [frames] and expects every [Thing] in [boundary] whole or away in each
/// of them, at its own size; answers how many of the frames showed each.
Future<Map<int, int>> expectWholeThings(
  WidgetTester tester,
  Finder boundary, {
  int frames = 30,
}) async {
  final shown = <int, int>{};
  for (var frame = 0; frame < frames; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    final seen = await thingsSeen(tester, boundary);
    for (final MapEntry(key: index, value: lines) in seen.entries) {
      // Between two lines of pixels an edge takes a part of both.
      expect(
        lines,
        inInclusiveRange(thingHeight - 1.5, thingHeight + 1.5),
        reason: 'thing $index in frame $frame',
      );
      shown[index] = (shown[index] ?? 0) + 1;
    }
  }
  return shown;
}
