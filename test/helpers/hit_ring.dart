// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The touch ring probes: a control keeps its box, and under the root hit area
// router a tap anywhere in the rect a touch floor grows that box to, centred
// on it, lands on it: 48x48 on Android, 44x44 on iOS. Each floor is its
// guideline's own number, never the code's.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show MatrixUtils, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The Android touch target floor (`androidTapTargetGuideline`'s size).
const double androidTarget = 48;

/// The iOS touch target floor (`iOSTapTargetGuideline`'s size).
const double iosTarget = 44;

/// The rect a touch floor of [target] grows [box] to: centred on it, each
/// axis at least [target].
Rect targetRect(Rect box, double target) => Rect.fromCenter(
  center: box.center,
  width: math.max(box.width, target),
  height: math.max(box.height, target),
);

/// Points in the [target] rect around [box] and outside the box, on the axes
/// where the rect outgrows it: each edge's middle and each corner 0.5px in
/// (halfway, where it outgrows the box by under 1px a side), halfway
/// between the box and the rect's edge, and on an axis under 43 the band a
/// 44px box held around it.
List<Offset> insideTargetPoints(Rect box, double target) {
  final ring = targetRect(box, target);
  final c = box.center;
  double inset(double growth) => growth > 0 && growth < 1 ? growth / 2 : 0.5;
  final dy = inset(box.top - ring.top);
  final dx = inset(box.left - ring.left);
  return [
    if (ring.height > box.height) ...[
      Offset(c.dx, ring.top + dy),
      Offset(c.dx, ring.bottom - dy),
      Offset(c.dx, (ring.top + box.top) / 2),
      Offset(c.dx, (ring.bottom + box.bottom) / 2),
      if (box.height < 43) ...[
        Offset(c.dx, c.dy - 21.5),
        Offset(c.dx, c.dy + 21.5),
      ],
      for (final x in [ring.left + dx, ring.right - dx])
        for (final y in [ring.top + dy, ring.bottom - dy]) Offset(x, y),
    ],
    if (ring.width > box.width) ...[
      Offset(ring.left + dx, c.dy),
      Offset(ring.right - dx, c.dy),
      Offset((ring.left + box.left) / 2, c.dy),
      Offset((ring.right + box.right) / 2, c.dy),
    ],
  ];
}

/// One point 0.5px past each edge's middle and each corner of the [target]
/// rect around [box], on the axes where it outgrows the box.
List<Offset> pastTargetPoints(Rect box, double target) {
  final ring = targetRect(box, target);
  final c = box.center;
  return [
    if (ring.height > box.height) ...[
      Offset(c.dx, ring.top - 0.5),
      Offset(c.dx, ring.bottom + 0.5),
      for (final x in [ring.left - 0.5, ring.right + 0.5])
        for (final y in [ring.top - 0.5, ring.bottom + 0.5]) Offset(x, y),
    ],
    if (ring.width > box.width) ...[
      Offset(ring.left - 0.5, c.dy),
      Offset(ring.right + 0.5, c.dy),
    ],
  ];
}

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

/// Pins one control drawn under a touch floor, under the router on
/// [platform] (Android, 48, or iOS, 44): its [box] keeps [size] within a
/// hundredth, the platform's tap-target guideline passes, every point of
/// [insideTargetPoints] fires it once and none of [pastTargetPoints] fires
/// it. [build] makes a fresh control per pump.
Future<void> expectTouchRing(
  WidgetTester tester, {
  required TargetPlatform platform,
  required Widget Function() build,
  required Finder box,
  required Size size,
  required int Function() count,
}) async {
  final handle = tester.ensureSemantics();
  final (target, guideline) = platform == TargetPlatform.android
      ? (androidTarget, androidTapTargetGuideline)
      : (iosTarget, iOSTapTargetGuideline);
  Future<void> pump() async {
    await tester.pumpWidget(
      routedApp(platform, KeyedSubtree(key: UniqueKey(), child: build())),
    );
    await tester.pumpAndSettle();
  }

  await pump();
  final rect = tester.getRect(box);
  expect(rect.width, closeTo(size.width, 0.01), reason: platform.name);
  expect(rect.height, closeTo(size.height, 0.01), reason: platform.name);
  await expectLater(tester, meetsGuideline(guideline), reason: platform.name);
  final inside = insideTargetPoints(rect, target);
  expect(inside, isNotEmpty, reason: 'the box is under $target on an axis');
  for (final point in inside) {
    await pump();
    final before = count();
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(count(), before + 1, reason: '${platform.name} $point');
  }
  expect(
    await countTaps(
      tester,
      pastTargetPoints(rect, target),
      pump: pump,
      count: count,
    ),
    0,
    reason: '${platform.name} past the ring',
  );
  handle.dispose();
}

/// Pins one control a phone draws under the touch floor: on Android and on
/// iOS, under the router, its [box] is [height] tall ([width] wide when
/// given, else its own width) and [expectTouchRing] holds, the 48 ring on
/// Android and the 44 one on iOS. [build] makes a fresh control per pump.
Future<void> expectPhoneRings(
  WidgetTester tester, {
  required Widget Function() build,
  required Finder box,
  required int Function() count,
  double height = 36,
  double? width,
}) async {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    await tester.pumpWidget(
      routedApp(platform, KeyedSubtree(key: UniqueKey(), child: build())),
    );
    await tester.pumpAndSettle();
    await expectTouchRing(
      tester,
      platform: platform,
      build: build,
      box: box,
      size: Size(width ?? tester.getSize(box).width, height),
      count: count,
    );
  }
}
