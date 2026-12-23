// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider behaviour pins: semantics, the coarse tap floor, the web
// keyboard contract (arrow +-1, page +-10, home/end bounds), tap-to-jump,
// drag tracking, bounds clamping, and the track/fill/thumb geometry. The
// track's geometry is pinned with the value readout off, so the slider's box
// is the track's; the readout's own pins: slider_value_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Center(child: child),
  );
}

Widget _sample({
  double value = 50,
  ValueChanged<double>? onChanged,
  FocusNode? focusNode,
  bool autofocus = false,
}) {
  return SizedBox(
    width: 200,
    child: CloudySlider(
      value: value,
      onChanged: onChanged ?? (_) {},
      showValue: false,
      focusNode: focusNode,
      autofocus: autofocus,
    ),
  );
}

void main() {
  testWidgets('announces a slider with its value and step actions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample()));
    final data = tester.getSemantics(find.byType(CloudySlider));
    expect(data.flagsCollection.isSlider, isTrue);
    expect(data.value, '50');
    expect(data.increasedValue, '51');
    expect(data.decreasedValue, '49');
    handle.dispose();
  });

  testWidgets('the box is 36 on coarse, its ring the target, and 14 on fine', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      // Under the router an app holds, the 36 box's ring is its target.
      await tester.pumpWidget(routedApp(platform, _sample()));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(CloudySlider)).height,
        CloudyControls.md,
        reason: platform.name,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    await tester.pumpWidget(_appPlatform(TargetPlatform.macOS, _sample()));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudySlider)).height, 14);
    handle.dispose();
  });

  testWidgets('tapping the track jumps to that position', (tester) async {
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 200,
            child: CloudySlider(
              value: value,
              onChanged: (v) => setState(() => value = v),
              showValue: false,
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byType(CloudySlider));
    await tester.tapAt(Offset(rect.left + 150, rect.center.dy));
    await tester.pump();
    expect(value, closeTo(75, 0.001));
  });

  testWidgets('dragging tracks the pointer', (tester) async {
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 200,
            child: CloudySlider(
              value: value,
              onChanged: (v) => setState(() => value = v),
              showValue: false,
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byType(CloudySlider));
    final gesture = await tester.startGesture(
      Offset(rect.left + 100, rect.center.dy),
    );
    await tester.pump();
    await gesture.moveTo(Offset(rect.left + 150, rect.center.dy));
    await tester.pump();
    expect(value, closeTo(75, 0.001));
    await gesture.up();
    await tester.pump();
  });

  testWidgets('arrow keys step by 1 and page keys by 10', (tester) async {
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 200,
            child: CloudySlider(
              value: value,
              onChanged: (v) => setState(() => value = v),
              autofocus: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(value, 51);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(value, 50);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pump();
    expect(value, 60);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(value, 50);
  });

  testWidgets('home and end jump to the bounds', (tester) async {
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 200,
            child: CloudySlider(
              value: value,
              onChanged: (v) => setState(() => value = v),
              autofocus: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(value, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(value, 100);
  });

  testWidgets('steps clamp to the bounds', (tester) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 200,
            child: CloudySlider(
              value: value,
              onChanged: (v) => setState(() => value = v),
              autofocus: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(value, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(value, 100);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(value, 100);
  });

  testWidgets('the thumb centre rides the fill right edge at the bounds', (
    tester,
  ) async {
    for (final value in [0.0, 50.0, 100.0]) {
      await tester.pumpWidget(_app(_sample(value: value)));
      await tester.pumpAndSettle();
      final thumb = tester.getCenter(
        find.byKey(const ValueKey('cloudySliderThumb')),
      );
      final fill = tester.getRect(
        find.byKey(const ValueKey('cloudySliderFill')),
      );
      expect(thumb.dx, closeTo(fill.right, 0.01), reason: 'value $value');
    }
  });

  testWidgets('the step values are empty at their bounds', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample(value: 100)));
    var data = tester.getSemantics(find.byType(CloudySlider));
    expect(data.increasedValue, isEmpty);
    expect(data.decreasedValue, '99');
    await tester.pumpWidget(_app(_sample(value: 0)));
    data = tester.getSemantics(find.byType(CloudySlider));
    expect(data.increasedValue, '1');
    expect(data.decreasedValue, isEmpty);
    handle.dispose();
  });

  testWidgets('the focus ring is 2px at a 4px offset, square, over the '
      'keyline', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(_app(_sample(autofocus: true)));
    await tester.pumpAndSettle();
    final ring = find
        .ancestor(
          of: find.byKey(const ValueKey('cloudySliderTrack')),
          matching: find.byType(CustomPaint),
        )
        .first;
    final box = tester.getSize(ring);
    // `.slider:focus-visible`: outline 2px at a 4px offset on the square
    // box (Chrome paints square corners there), over the base 1px bg keyline.
    expect(
      tester.renderObject(ring),
      paints
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            Radius.zero,
          ),
          inner: RRect.fromRectAndRadius(Offset.zero & box, Radius.zero),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(6),
            Radius.zero,
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(4),
            Radius.zero,
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  testWidgets('the track, fill and thumb paint the web numbers', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sample()));
    await tester.pumpAndSettle();
    const p = cloudyMocha;

    final track = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySliderTrack')),
    );
    expect((track.decoration! as BoxDecoration).color, p.surface2);
    expect(
      tester.getSize(find.byKey(const ValueKey('cloudySliderTrack'))).height,
      4,
    );

    final fill = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySliderFill')),
    );
    expect((fill.decoration! as BoxDecoration).color, p.accent);
    final fillSize = tester.getSize(
      find.byKey(const ValueKey('cloudySliderFill')),
    );
    expect(fillSize.width, closeTo(100, 0.01));
    expect(fillSize.height, 4);

    final thumb = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySliderThumb')),
    );
    expect((thumb.decoration! as BoxDecoration).color, p.accent);
    final thumbSize = tester.getSize(
      find.byKey(const ValueKey('cloudySliderThumb')),
    );
    expect(thumbSize.width, 14);
    expect(thumbSize.height, 14);
    // The thumb centre rides the fill's right edge (half the 200px track).
    final thumbCenter = tester.getCenter(
      find.byKey(const ValueKey('cloudySliderThumb')),
    );
    final trackRect = tester.getRect(
      find.byKey(const ValueKey('cloudySliderTrack')),
    );
    expect(thumbCenter.dx, closeTo(trackRect.left + 100, 0.01));
  });

  testWidgets('the ring takes a tap at its true x under the router: 48 on '
      'Android, 44 on iOS', (tester) async {
    final values = <double>[];
    var gains = 0;
    // A tight 200px parent: only the router reaches past it. A pointer-down
    // focuses the slider, so each landed tap is one focus gain, whatever
    // value its x picks.
    Widget slider() {
      final node = FocusNode();
      addTearDown(node.dispose);
      node.addListener(() {
        if (node.hasFocus) gains++;
      });
      return SizedBox(
        width: 200,
        child: CloudySlider(
          value: 0,
          onChanged: values.add,
          showValue: false,
          focusNode: node,
        ),
      );
    }

    await expectPhoneRings(
      tester,
      build: slider,
      box: find.byType(CloudySlider),
      width: 200,
      count: () => gains,
    );
    for (final (platform, reach) in [
      (TargetPlatform.android, 5.5),
      (TargetPlatform.iOS, 3.5),
    ]) {
      values.clear();
      await tester.pumpWidget(
        routedApp(platform, KeyedSubtree(key: UniqueKey(), child: slider())),
      );
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(CloudySlider));
      // 50px into a 200px track over 0..100 is 25; 150px is 75.
      await tester.tapAt(Offset(box.left + 50, box.top - reach));
      await tester.tapAt(Offset(box.left + 150, box.bottom + reach));
      await tester.pumpAndSettle();
      expect(values, [25, 75], reason: platform.name);
    }
  });

  testWidgets('a focused slider shows the card through its band, bg only on '
      'the square 1px rim', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: SizedBox(
            width: 200,
            child: CloudySlider(value: 50, onChanged: (_) {}, showValue: false),
          ),
        ),
      ),
    );
    final slider = find.byType(CloudySlider);
    cloudyProbeFocus(tester, find.byKey(const ValueKey('cloudySliderTrack')));
    await tester.pumpAndSettle();
    // The focus box is the 14px band the track and thumb ride, centred in
    // the slider's row.
    final band = Rect.fromCenter(
      center: tester.getCenter(slider),
      width: tester.getSize(slider).width,
      height: 14,
    );
    final [inside, rim, corner] = await cloudyProbePixels(tester, [
      // Above the 4px track, clear of the thumb at the middle.
      Offset(band.left + 20.5, band.top + 1.5),
      Offset(band.left + 20.5, band.top - 0.5),
      Offset(band.left - 0.5, band.top - 0.5),
    ]);
    expect(inside, cloudyArgb(cloudyMocha.surface1));
    expect(rim, cloudyArgb(cloudyMocha.bg));
    expect(corner, cloudyArgb(cloudyMocha.bg));
  });
}
