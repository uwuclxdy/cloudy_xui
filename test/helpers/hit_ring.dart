// The Android 48dp ring probes ("44 look, 48 hit"): a control keeps its box,
// and on Android, under the root hit area router, a tap anywhere in the 48x48
// rect centred on that box lands on it. The 48 is the Android guideline's own
// number, never the code's.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show MatrixUtils, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The Android touch target floor (`androidTapTargetGuideline`'s size).
const double androidTarget = 48;

/// One point 1px past each edge of [box] on an axis under [androidTarget]:
/// inside the ring.
List<Offset> ringPoints(Rect box) => [
  if (box.height < androidTarget) ...[
    Offset(box.center.dx, box.top - 1),
    Offset(box.center.dx, box.bottom + 1),
  ],
  if (box.width < androidTarget) ...[
    Offset(box.left - 1, box.center.dy),
    Offset(box.right + 1, box.center.dy),
  ],
];

/// One point 0.5px past each edge of the 48x48 rect centred on [box], on the
/// same axes as [ringPoints]: outside the ring.
List<Offset> pastRingPoints(Rect box) {
  final target = Rect.fromCenter(
    center: box.center,
    width: math.max(box.width, androidTarget),
    height: math.max(box.height, androidTarget),
  );
  return [
    if (box.height < androidTarget) ...[
      Offset(box.center.dx, target.top - 0.5),
      Offset(box.center.dx, target.bottom + 0.5),
    ],
    if (box.width < androidTarget) ...[
      Offset(target.left - 0.5, box.center.dy),
      Offset(target.right + 0.5, box.center.dy),
    ],
  ];
}

/// Pumps a fresh tree with [pump] before each tap at [points] and returns how
/// many of the taps moved [count].
Future<int> countTaps(
  WidgetTester tester,
  List<Offset> points, {
  required Future<void> Function() pump,
  required int Function() count,
}) async {
  var landed = 0;
  for (final point in points) {
    await pump();
    final before = count();
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    if (count() != before) landed++;
  }
  return landed;
}

/// [node]'s rect in logical view coordinates: its own rect through every
/// ancestor node's transform, the way the tap-target guideline measures it.
Rect semanticsRectInView(WidgetTester tester, SemanticsNode node) {
  var rect = node.rect;
  for (SemanticsNode? n = node; n != null; n = n.parent) {
    final transform = n.transform;
    if (transform != null) rect = MatrixUtils.transformRect(transform, rect);
  }
  final ratio = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    rect.left / ratio,
    rect.top / ratio,
    rect.right / ratio,
    rect.bottom / ratio,
  );
}

/// An app on [platform] with [child] centred, under the root hit area router
/// the way `MaterialApp.builder` installs it; [router] off leaves it out.
Widget routedApp(TargetPlatform platform, Widget child, {bool router = true}) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    builder: router
        ? (context, child) => CloudyHitAreaRouter(child: child!)
        : null,
    home: Center(child: child),
  );
}

/// Pins one control under the router: on Android its [box] keeps [height]
/// (and [width] when given),
/// `androidTapTargetGuideline` passes, a tap 1px past each edge under 48
/// fires it and one 0.5px past the 48 rect does not; on iOS the box is the
/// same and the 1px taps do nothing. [build] makes a fresh control per pump.
Future<void> expectAndroidRing(
  WidgetTester tester, {
  required Widget Function() build,
  required Finder box,
  required double height,
  required int Function() count,
  double? width,
}) async {
  final handle = tester.ensureSemantics();
  Future<void> pump(TargetPlatform platform) async {
    await tester.pumpWidget(
      routedApp(platform, KeyedSubtree(key: UniqueKey(), child: build())),
    );
    await tester.pumpAndSettle();
  }

  Future<void> android() => pump(TargetPlatform.android);
  Future<void> iOS() => pump(TargetPlatform.iOS);

  await android();
  final rect = tester.getRect(box);
  expect(rect.height, height, reason: 'android box height');
  if (width != null) expect(rect.width, width, reason: 'android box width');
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  final ring = ringPoints(rect);
  expect(ring, isNotEmpty, reason: 'the box is under 48 on some axis');
  expect(
    await countTaps(tester, ring, pump: android, count: count),
    ring.length,
    reason: 'android ring',
  );
  expect(
    await countTaps(tester, pastRingPoints(rect), pump: android, count: count),
    0,
    reason: 'android past the ring',
  );

  await iOS();
  expect(tester.getRect(box), rect, reason: 'iOS box');
  expect(
    await countTaps(tester, ring, pump: iOS, count: count),
    0,
    reason: 'iOS ring',
  );
  handle.dispose();
}
