// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The segmented-control golden sample and the state interactions that settle
// their own animation before the golden captures.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show ValueChanged;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

/// The fixed segment labels every golden renders.
const List<String> cloudySegments = ['7d', '30d', '90d'];

/// A [CloudySegmented] with [cloudySegments], segment [selectedIndex] selected.
CloudySegmented cloudySegmentedSample({
  int selectedIndex = 0,
  ValueChanged<int>? onSelected,
  bool autofocus = false,
}) {
  return CloudySegmented(
    segments: cloudySegments,
    selectedIndex: selectedIndex,
    onSelected: onSelected ?? (_) {},
    autofocus: autofocus,
  );
}

/// Hovers [finder] with a mouse pointer and settles both the tint fade and the
/// hover grow (the grow runs on the press spring, longer than the tint), so
/// the golden pins the settled hover, not a mid-spring frame.
Interaction hoverSegment(Finder finder) => (tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
  return () async {
    await gesture.removePointer();
  };
};

/// Presses [finder] with a touch and settles the press spring, so the golden
/// pins the held squash, not a mid-spring frame.
Interaction pressSegment(Finder finder) => (tester) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
  return () async {
    await gesture.up();
  };
};
