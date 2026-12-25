// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a render object draws, read off its own paint calls.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A drawn circle.
typedef PaintedCircle = ({Offset centre, double radius, Color color});

/// A drawn round rectangle.
typedef PaintedBox = ({RRect box, Color color});

// A paint holds its colour in floats: read back as the 8-bit one it was given.
Color _color(Object? paint) => Color((paint! as Paint).color.toARGB32());

List<(Symbol, List<dynamic>)> _calls(WidgetTester tester, Finder finder) {
  final calls = <(Symbol, List<dynamic>)>[];
  expect(
    tester.renderObject(finder),
    paints..everything((method, arguments) {
      calls.add((method, arguments));
      return true;
    }),
  );
  return calls;
}

/// The circles [finder]'s render object draws, in order, in its own space.
List<PaintedCircle> circlesOf(WidgetTester tester, Finder finder) => [
  for (final (method, arguments) in _calls(tester, finder))
    if (method == #drawCircle)
      (
        centre: arguments[0] as Offset,
        radius: arguments[1] as double,
        color: _color(arguments[2]),
      ),
];

/// The round rectangles [finder]'s render object draws, in order, in its own
/// space.
List<PaintedBox> boxesOf(WidgetTester tester, Finder finder) => [
  for (final (method, arguments) in _calls(tester, finder))
    if (method == #drawRRect)
      (box: arguments[0] as RRect, color: _color(arguments[1])),
];

/// The colours of the outlines [finder]'s render object draws, in order.
List<Color> ringsOf(WidgetTester tester, Finder finder) => [
  for (final (method, arguments) in _calls(tester, finder))
    if (method == #drawDRRect) _color(arguments[2]),
];
