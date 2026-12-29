// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider behaviour pins: semantics, keys (arrow +-1, page +-10, home and
// end the bounds), a tap, and the finger: the knob stands at it in the same
// frame, and a value changes only when the touch is the slider's and only as
// far as the app takes it. The geometry is read with the value readout off, so
// the slider's box is the line's; the readout's own pins:
// slider_value_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/painted.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

/// The knob's radius: its centre keeps this far from both ends.
const double _radius = 11;

/// Where the knob's centre is on [box] at [share] of its way.
double _x(Rect box, double share) =>
    box.left + _radius + share * (box.width - 2 * _radius);

/// The knob's centre as painted, from the slider's start.
double _knob(WidgetTester tester) => circlesOf(
  tester,
  find.byKey(const ValueKey('cloudySliderTrack')),
).first.centre.dx;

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
    await tester.tapAt(Offset(_x(rect, 0.75), rect.center.dy));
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
    await gesture.moveTo(Offset(_x(rect, 0.75), rect.center.dy));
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

  testWidgets('the knob stands at the finger in every frame, however fast it '
      'goes, and settles on the step when it lets go', (tester) async {
    var value = 50.0;
    var builds = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            builds++;
            return SizedBox(
              width: 200,
              child: CloudySlider(
                value: value,
                step: 10,
                onChanged: (v) => setState(() => value = v),
                showValue: false,
              ),
            );
          },
        ),
      ),
    );
    final box = tester.getRect(find.byType(CloudySlider));
    // Taken 6px off its centre, the knob keeps the finger's grip.
    final finger = await tester.startGesture(
      Offset(_x(box, 0.5) + 6, box.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(_knob(tester), closeTo(100, 1e-9));
    // The first pixels, before the touch is known for a drag.
    for (final way in [1.0, 4.0, 12.0, 30.0, -60.0, 45.0]) {
      await finger.moveTo(
        Offset(_x(box, 0.5) + 6 + way, box.center.dy),
        timeStamp: const Duration(milliseconds: 16),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(_knob(tester), closeTo(100 + way, 1e-9), reason: '$way');
    }
    // 145 of 200 is 75.3% of the way: the value is on its step, 80.
    expect(value, 80);
    // One build a step the value took, none for the frames between.
    final built = builds;
    await finger.moveTo(Offset(_x(box, 0.5) + 6 + 46, box.center.dy));
    await tester.pump(const Duration(milliseconds: 200));
    expect(builds, built);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_knob(tester), closeTo(_x(box, 0.8) - box.left, 0.2));
  });

  testWidgets('a drag that begins beside the knob sets the value under the '
      'finger, and the knob comes over instead of jumping', (tester) async {
    var value = 90.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => _sample(
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(CloudySlider));
    final from = _knob(tester);
    final finger = await tester.startGesture(
      Offset(_x(box, 0.1), box.center.dy),
    );
    await finger.moveTo(Offset(_x(box, 0.3), box.center.dy));
    await tester.pump();
    expect(value, closeTo(30, 1e-6));
    expect(_knob(tester), closeTo(from, 1e-6));
    await tester.pump(const Duration(milliseconds: 60));
    // The way to the finger is as quick as the finger's own push.
    final come = glideFrom(
      downSpring,
      0,
      1,
      0,
      const Duration(milliseconds: 60),
    );
    final there = _x(box, 0.3) - box.left;
    expect(
      _knob(tester),
      closeTo(there + (from - there) * (1 - come.at), 0.01),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(_knob(tester), closeTo(there, 0.05));
    await finger.up();
    await tester.pumpAndSettle();
    expect(value, closeTo(30, 1e-6));
  });

  testWidgets('a touch that scrolls the list changes no value, and the knob '
      'goes home', (tester) async {
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            for (var i = 0; i < 20; i++)
              CloudySlider(value: 50, onChanged: heard.add, showValue: false),
          ],
        ),
      ),
    );
    final box = tester.getRect(find.byType(CloudySlider).at(5));
    final from = Offset(_x(box, 0.2), box.center.dy);
    final finger = await tester.startGesture(from);
    // Sideways at first, then the list takes it.
    await finger.moveTo(from + const Offset(5, 2));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveTo(from + const Offset(8, -40));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveTo(from + const Offset(8, -140));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.up();
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(0),
    );
    expect(heard, isEmpty);
    for (final slider
        in find
            .byKey(const ValueKey('cloudySliderTrack'))
            .evaluate()
            .toList()) {
      final knob = circlesOf(
        tester,
        find.byElementPredicate((e) => e == slider),
      ).first.centre.dx;
      expect(knob, closeTo(_x(Offset.zero & slider.size!, 0.5), 1e-6));
    }
  });

  testWidgets('a value the app does not take leaves the knob where the app '
      'has it, after a drag and after a tap', (tester) async {
    final heard = <double>[];
    await tester.pumpWidget(_app(_sample(onChanged: heard.add)));
    final box = tester.getRect(find.byType(CloudySlider));
    await tester.dragFrom(
      Offset(_x(box, 0.5), box.center.dy),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(heard, isNotEmpty);
    expect(_knob(tester), closeTo(100, 1e-6));
    heard.clear();
    await tester.tapAt(Offset(_x(box, 0.9), box.center.dy));
    await tester.pumpAndSettle();
    expect(heard, [90]);
    expect(_knob(tester), closeTo(100, 1e-6));
  });

  testWidgets('a new value while the knob is still on its way goes on from '
      'its place at its speed', (tester) async {
    late StateSetter set;
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _sample(value: value);
          },
        ),
      ),
    );
    double share() => (_knob(tester) - _radius) / (200 - 2 * _radius);
    set(() => value = 100);
    await tester.pump();
    const turn = Duration(milliseconds: 80);
    await tester.pump(turn);
    final out = glideFrom(travelSpring, 0, 1, 0, turn);
    expect(share(), closeTo(out.at, 1e-6));
    set(() => value = 20);
    await tester.pump();
    for (final ms in [16, 48, 96]) {
      await tester.pump(Duration(milliseconds: ms));
    }
    final back = glideFrom(
      travelSpring,
      out.at,
      0.2,
      out.speed,
      const Duration(milliseconds: 160),
    );
    expect(share(), closeTo(back.at, 1e-6));
  });
}
