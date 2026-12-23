// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The disclosure golden sample and the hover interaction that settles before
// the golden captures.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A [CloudyDisclosure] on a 280px column holding the web's own example
/// (components.md "Disclosure").
Widget cloudyDisclosureSample({bool open = true, bool autofocus = false}) {
  return SizedBox(
    width: 280,
    child: CloudyDisclosure(
      title: 'Edge regions',
      initiallyOpen: open,
      autofocus: autofocus,
      child: const Text('eu-west-2, us-east-1, ap-south-1'),
    ),
  );
}

/// Hovers [finder] with a mouse pointer and settles the frame. The summary's
/// hover has no fade; the extra pump is for any clock a later change adds.
Interaction hoverSummary(Finder finder) => (tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 40));
  return () async {
    await gesture.removePointer();
  };
};
