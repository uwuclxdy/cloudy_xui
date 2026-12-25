// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pointer interactions a golden settles before it is taken: a mouse over,
// or a finger on, every widget a finder matches.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

/// Hovers every widget [finder] matches with its own mouse pointer, so a whole
/// row of hovered states renders in one golden.
Interaction hoverAll(Finder finder) => (tester) async {
  final gestures = <TestGesture>[];
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(finder.at(i)));
    gestures.add(gesture);
  }
  await tester.pump();
  return () async {
    for (final gesture in gestures) {
      await gesture.removePointer();
    }
  };
};

/// Presses every widget [finder] matches (touch: the squash without a hover).
Interaction pressAll(Finder finder) => (tester) async {
  final gestures = <TestGesture>[];
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    gestures.add(await tester.startGesture(tester.getCenter(finder.at(i))));
  }
  await tester.pump();
  // Hold past the spring settle so the golden pins the held squash, not a
  // mid-spring frame.
  await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
  return () async {
    for (final gesture in gestures) {
      await gesture.up();
    }
  };
};
