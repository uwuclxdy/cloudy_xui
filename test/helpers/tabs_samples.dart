// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The underline-tabs golden sample and the hover interaction that settles its
// tint before the golden captures.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The fixed tabs every golden renders: one carries the count chip.
const List<CloudyTab> cloudyTabsFixture = [
  CloudyTab('Overview'),
  CloudyTab('Activity', badge: '12'),
  CloudyTab('Settings'),
];

/// A [CloudyTabs] on a 360px row (wider than its tabs, so the hairline shows
/// past the last tab), tab [selectedIndex] selected.
Widget cloudyTabsSample({int selectedIndex = 0, bool autofocus = false}) {
  return SizedBox(
    width: 360,
    child: CloudyTabs(
      tabs: cloudyTabsFixture,
      selectedIndex: selectedIndex,
      onSelected: (_) {},
      autofocus: autofocus,
    ),
  );
}

/// Hovers [finder] with a mouse pointer and settles the label's tint, so the
/// golden pins the hover colour, not the rest frame.
Interaction hoverTab(Finder finder) => (tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 40));
  return () async {
    await gesture.removePointer();
  };
};
