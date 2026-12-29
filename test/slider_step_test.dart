// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider's step: a drag, a tap and a key land on a multiple of `step`
// from `min` (1 unless the app picks finer or coarser), the default readout
// and the slider's node show the step's decimals (the min's too when it is the
// finer), and a step from a bound off the grid lands on the grid value beside
// it. The readout reserves the widest string the step can draw, so the track
// keeps its length through a drag. Apple's slider snaps the values it reports
// and its steps the same.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const String _control = 'cloudy_xui/control';

const Map<String, Object?> _iOSGlass = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'slider': {'width': null, 'height': 34.0},
  },
};

final Finder _track = find.byKey(const ValueKey('cloudySliderTrack'));
final Finder _value = find.byKey(const ValueKey('cloudySliderValue'));
final Finder _slider = find.byType(CloudySlider);

typedef _StepCase = ({
  double min,
  double max,
  double step,
  double value,
  double? drawnUp,
  double? drawnDown,
  double? nativeUp,
  double? nativeDown,
});

// UIKit steps a tenth of the range and the drawn slider one step; a grid
// coarser than a tenth snaps that tenth back onto the value, and then the
// step is one grid value in that direction. Bound legs lose the action that
// would leave the range.
const List<_StepCase> _stepCases = [
  (
    min: 1,
    max: 5,
    step: 1,
    value: 3,
    drawnUp: 4,
    drawnDown: 2,
    nativeUp: 4,
    nativeDown: 2,
  ),
  (
    min: 0,
    max: 4,
    step: 1,
    value: 2,
    drawnUp: 3,
    drawnDown: 1,
    nativeUp: 3,
    nativeDown: 1,
  ),
  (
    min: 0,
    max: 100,
    step: 25,
    value: 50,
    drawnUp: 75,
    drawnDown: 25,
    nativeUp: 75,
    nativeDown: 25,
  ),
  (
    min: 0,
    max: 10,
    step: 3,
    value: 6,
    drawnUp: 9,
    drawnDown: 3,
    nativeUp: 9,
    nativeDown: 3,
  ),
  (
    min: 0,
    max: 100,
    step: 1,
    value: 30,
    drawnUp: 31,
    drawnDown: 29,
    nativeUp: 40,
    nativeDown: 20,
  ),
  (
    min: 0,
    max: 4,
    step: 1,
    value: 0,
    drawnUp: 1,
    drawnDown: null,
    nativeUp: 1,
    nativeDown: null,
  ),
  (
    min: 0,
    max: 4,
    step: 1,
    value: 4,
    drawnUp: null,
    drawnDown: 3,
    nativeUp: null,
    nativeDown: 3,
  ),
];

/// A min and a step read at 15 significant digits: the string the readout and
/// the slider's node draw, drawn and native.
typedef _DecimalsCase = ({
  String name,
  double min,
  double max,
  double step,
  double value,
  String text,
});

final List<_DecimalsCase> _decimalsCases = [
  // min 0 and -0.0 read no decimals of their own.
  (name: 'zero', min: 0, max: 10, step: 0.5, value: 0, text: '0.0'),
  (name: 'negative zero', min: -0.0, max: 10, step: 1, value: -0.0, text: '0'),
  // A negative fractional min keeps its own decimals, and its grid.
  (
    name: 'negative half',
    min: -0.5,
    max: 10,
    step: 1,
    value: -0.5,
    text: '-0.5',
  ),
  (
    name: 'negative half, on the grid',
    min: -0.5,
    max: 10,
    step: 1,
    value: 0.5,
    text: '0.5',
  ),
  (
    name: 'negative quarter',
    min: -0.25,
    max: 10,
    step: 0.5,
    value: -0.25,
    text: '-0.25',
  ),
  (
    name: 'negative quarter, on the grid',
    min: -0.25,
    max: 10,
    step: 0.5,
    value: 0.25,
    text: '0.25',
  ),
  // Float drift reads short: 0.1 * 3 is 0.3, not a seventeen-digit spelling.
  (
    name: 'drifted min',
    min: 0.1 * 3,
    max: 1,
    step: 0.1,
    value: 0.1 * 3,
    text: '0.3',
  ),
  (
    name: 'drifted step',
    min: 0,
    max: 1,
    step: 0.1 * 3,
    value: 0.6,
    text: '0.6',
  ),
  // An open bound reads no decimals, a subnormal caps at the 20 that
  // `toStringAsFixed` holds, and a bound past 1e21 spells its exponent form.
  (
    name: 'infinite min',
    min: double.negativeInfinity,
    max: double.infinity,
    step: 1,
    value: 3,
    text: '3',
  ),
  (
    name: 'subnormal min',
    min: double.minPositive,
    max: 10,
    step: 1,
    value: 5,
    text: '5.00000000000000000000',
  ),
  (name: 'huge min', min: 1e21, max: 1e22, step: 1, value: 1e21, text: '1e+21'),
  (
    name: 'huge value',
    min: 1e21,
    max: 1e22,
    step: 1,
    value: 2e21,
    text: '2e+21',
  ),
];

/// [v] as the default readout spells it, hand-written: the step's and the
/// min's decimals, whichever is finer.
String _spell(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

void _noSlide(double value) {}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 300, child: child)),
);

String _text(WidgetTester tester) => tester.widget<Text>(_value).data!;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets("a tap, a drag and a key land on the default step's grid", (
    tester,
  ) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            autofocus: true,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final track = tester.getRect(_track);
    // 37.3 of the track, a value no whole step holds.
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.373, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(value, 37);
    expect(_text(tester), '37');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(value, 38);
    expect(_text(tester), '38');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(value, 48);

    final gesture = await tester.startGesture(
      Offset(track.left + 11 + (track.width - 22) * 0.48, track.center.dy),
    );
    await tester.pumpAndSettle();
    await gesture.moveTo(
      Offset(track.left + 11 + (track.width - 22) * 0.6237, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(value, 62);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a fractional step (0.1) snaps and draws one decimal', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            step: 0.1,
            autofocus: true,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.373, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(value, 37.3);
    expect(_text(tester), '37.3');
    final node = tester.getSemantics(_slider);
    expect(node.value, '37.3');
    expect(node.increasedValue, '37.4');
    expect(node.decreasedValue, '37.2');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(value, 37.4);
    expect(_text(tester), '37.4');
    handle.dispose();
  });

  testWidgets('a half step (0.5) snaps to the half grid, one decimal drawn', (
    tester,
  ) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            step: 0.5,
            autofocus: true,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.373, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(value, 37.5);
    expect(_text(tester), '37.5');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(value, 38);
    expect(_text(tester), '38.0');
  });

  testWidgets('a coarse step (5) snaps to fives, a whole readout', (
    tester,
  ) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            step: 5,
            autofocus: true,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.373, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(value, 35);
    expect(_text(tester), '35');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(value, 40);
    expect(_text(tester), '40');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(value, 90);
  });

  testWidgets(
    'iOS 26+: the native slider snaps the values it reports, a drag included',
    (tester) async {
      final native = GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final heard = <double>[];
      var value = 30.0;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudySlider(
              value: value,
              onChanged: (next) {
                heard.add(next);
                setState(() => value = next);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'changed', {'value': 64.95747019425544});
      await tester.pumpAndSettle();
      expect(heard, [65]);
      expect(value, 65);
      expect(_text(tester), '65');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "iOS 26+: the native node's step lands on the slider's grid and announces "
    'what it delivers',
    (tester) async {
      GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final handle = tester.ensureSemantics();
      final heard = <double>[];
      await tester.pumpWidget(
        _app(CloudySlider(value: 1, min: 1, max: 8, onChanged: heard.add)),
      );
      await tester.pumpAndSettle();
      final node = find.semantics
          .byFlag(SemanticsFlag.isSlider)
          .evaluate()
          .single;
      // UIKit's tenth of the 1..8 range is 0.7; the step grid rounds it to 2.
      expect(node.increasedValue, '2');
      tester.semantics.increase(find.semantics.byFlag(SemanticsFlag.isSlider));
      await tester.pumpAndSettle();
      expect(heard, [2]);
      handle.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'the readout reserves the widest of the strings at the bounds and one '
    'step in, so the track keeps its length',
    (tester) async {
      // The formatter draws a one-step value wider than either bound.
      String format(double value) => value == 0
          ? '0'
          : value == 2
          ? '2'
          : '${value.toStringAsFixed(1)} units';
      var value = 0.0;
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudySlider(
                value: value,
                max: 2,
                step: 0.5,
                format: format,
                onChanged: _noSlide,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_text(tester), '0');
      final atMin = tester.getSize(_track).width;
      set(() => value = 0.5);
      await tester.pumpAndSettle();
      expect(_text(tester), '0.5 units');
      expect(tester.getSize(_track).width, atMin, reason: 'one step in');
      set(() => value = 2);
      await tester.pumpAndSettle();
      expect(tester.getSize(_track).width, atMin, reason: 'at max');
    },
  );

  testWidgets('the track keeps its length through a drag, whatever the '
      'pointer lands on', (tester) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    final track = tester.getRect(_track);
    final width = tester.getSize(_track).width;
    final gesture = await tester.startGesture(
      Offset(track.left + 11 + (track.width - 22) * 0.34, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_track).width, width, reason: 'after the press');
    for (final fraction in [0.37, 0.643, 0.999]) {
      await gesture.moveTo(
        Offset(track.left + track.width * fraction, track.center.dy),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(_track).width,
        width,
        reason: '$fraction of the track',
      );
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the drawn node keeps a step wherever one exists, and delivers '
      'the value it announces', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = <double>[];
    Future<void> show(_StepCase c) => tester.pumpWidget(
      _app(
        CloudySlider(
          value: c.value,
          min: c.min,
          max: c.max,
          step: c.step,
          onChanged: heard.add,
        ),
      ),
    );
    final node = find.semantics.byFlag(SemanticsFlag.isSlider);
    for (final c in _stepCases) {
      final reason = '${c.min}..${c.max} step ${c.step} at ${c.value}';
      await show(c);
      expect(
        tester.getSemantics(_slider),
        isSemantics(
          value: _spell(c.value),
          increasedValue: c.drawnUp == null ? '' : _spell(c.drawnUp!),
          decreasedValue: c.drawnDown == null ? '' : _spell(c.drawnDown!),
          hasIncreaseAction: c.drawnUp != null,
          hasDecreaseAction: c.drawnDown != null,
        ),
        reason: reason,
      );
      heard.clear();
      if (c.drawnUp case final up?) {
        tester.semantics.increase(node);
        await tester.pumpAndSettle();
        expect(heard, [up], reason: '$reason: increase');
      }
      await show(c);
      heard.clear();
      if (c.drawnDown case final down?) {
        tester.semantics.decrease(node);
        await tester.pumpAndSettle();
        expect(heard, [down], reason: '$reason: decrease');
      }
    }
    handle.dispose();
  });

  testWidgets(
    'iOS 26+: the native node keeps a step wherever one exists, and delivers '
    'the value it announces',
    (tester) async {
      GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final handle = tester.ensureSemantics();
      final heard = <double>[];
      Future<void> show(_StepCase c) async {
        await tester.pumpWidget(
          _app(
            CloudySlider(
              value: c.value,
              min: c.min,
              max: c.max,
              step: c.step,
              onChanged: heard.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final node = find.semantics.byFlag(SemanticsFlag.isSlider);
      for (final c in _stepCases) {
        final reason = '${c.min}..${c.max} step ${c.step} at ${c.value}';
        await show(c);
        expect(
          find.semantics.byFlag(SemanticsFlag.isSlider).evaluate().single,
          isSemantics(
            value: _spell(c.value),
            increasedValue: c.nativeUp == null ? '' : _spell(c.nativeUp!),
            decreasedValue: c.nativeDown == null ? '' : _spell(c.nativeDown!),
            hasIncreaseAction: c.nativeUp != null,
            hasDecreaseAction: c.nativeDown != null,
          ),
          reason: reason,
        );
        heard.clear();
        if (c.nativeUp case final up?) {
          tester.semantics.increase(node);
          await tester.pumpAndSettle();
          expect(heard, [up], reason: '$reason: increase');
        }
        await show(c);
        heard.clear();
        if (c.nativeDown case final down?) {
          tester.semantics.decrease(node);
          await tester.pumpAndSettle();
          expect(heard, [down], reason: '$reason: decrease');
        }
      }
      handle.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a min finer than the step keeps its own grid, and the readout '
      'draws the value the app heard', (tester) async {
    final handle = tester.ensureSemantics();
    var value = 0.5;
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            min: 0.5,
            max: 10.5,
            onChanged: (next) {
              heard.add(next);
              setState(() => value = next);
            },
          ),
        ),
      ),
    );
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.1, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(heard, [1.5]);
    expect(_text(tester), '1.5');
    expect(tester.getSemantics(_slider).value, '1.5');
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.3, track.center.dy),
    );
    await tester.pumpAndSettle();
    expect(heard, [1.5, 3.5]);
    expect(_text(tester), '3.5');
    expect(tester.getSemantics(_slider).value, '3.5');
    handle.dispose();
  });

  testWidgets('a step down from an off-grid max lands on the grid value below, '
      "and a step up from a min off the step's decimals on the one above", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = <double>[];
    var value = 10.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            max: 10,
            step: 3,
            autofocus: true,
            onChanged: (next) {
              heard.add(next);
              setState(() => value = next);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_slider),
      isSemantics(
        value: '10',
        decreasedValue: '9',
        hasDecreaseAction: true,
        hasIncreaseAction: false,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(heard, [9]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(heard, [9, 6]);

    heard.clear();
    value = 0.5;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySlider(
            value: value,
            min: 0.5,
            max: 10.5,
            autofocus: true,
            onChanged: (next) {
              heard.add(next);
              setState(() => value = next);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_slider),
      isSemantics(
        value: '0.5',
        increasedValue: '1.5',
        hasIncreaseAction: true,
        hasDecreaseAction: false,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(heard, [1.5]);
    expect(_text(tester), '1.5');
    handle.dispose();
  });

  testWidgets(
    "iOS 26+: the native node's step down from an off-grid max announces and "
    'delivers the grid value below',
    (tester) async {
      GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final handle = tester.ensureSemantics();
      final heard = <double>[];
      var value = 10.0;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudySlider(
              value: value,
              max: 10,
              step: 3,
              onChanged: (next) {
                heard.add(next);
                setState(() => value = next);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = find.semantics.byFlag(SemanticsFlag.isSlider);
      expect(
        node.evaluate().single,
        isSemantics(
          value: '10',
          decreasedValue: '9',
          hasDecreaseAction: true,
          hasIncreaseAction: false,
        ),
      );
      tester.semantics.decrease(node);
      await tester.pumpAndSettle();
      expect(heard, [9]);
      expect(
        node.evaluate().single,
        isSemantics(value: '9', decreasedValue: '6'),
      );
      tester.semantics.decrease(node);
      await tester.pumpAndSettle();
      expect(heard, [9, 6]);

      heard.clear();
      value = 0.5;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudySlider(
              value: value,
              min: 0.5,
              max: 10.5,
              onChanged: (next) {
                heard.add(next);
                setState(() => value = next);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        node.evaluate().single,
        isSemantics(
          value: '0.5',
          increasedValue: '1.5',
          hasIncreaseAction: true,
          hasDecreaseAction: false,
        ),
      );
      tester.semantics.increase(node);
      await tester.pumpAndSettle();
      expect(heard, [1.5]);
      handle.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "the step's and the min's decimals are read at 15 significant digits, "
    'drawn and announced alike',
    (tester) async {
      final handle = tester.ensureSemantics();
      for (final c in _decimalsCases) {
        final reason = '${c.name}: min ${c.min} step ${c.step}';
        await tester.pumpWidget(
          _app(
            CloudySlider(
              value: c.value,
              min: c.min,
              max: c.max,
              step: c.step,
              onChanged: _noSlide,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_text(tester), c.text, reason: reason);
        expect(tester.getSemantics(_slider).value, c.text, reason: reason);
      }
      handle.dispose();
    },
  );

  testWidgets(
    'iOS 26+: the drawn and native readouts read the same decimals as the min '
    'and step spelled at 15 significant digits',
    (tester) async {
      GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final handle = tester.ensureSemantics();
      for (final c in _decimalsCases) {
        final reason = '${c.name}: min ${c.min} step ${c.step}';
        await tester.pumpWidget(
          _app(
            CloudySlider(
              value: c.value,
              min: c.min,
              max: c.max,
              step: c.step,
              onChanged: _noSlide,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_text(tester), c.text, reason: reason);
        expect(
          find.semantics.byFlag(SemanticsFlag.isSlider).evaluate().single,
          isSemantics(value: c.text),
          reason: '$reason (native node)',
        );
      }
      handle.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a negative fractional min keeps its own grid', (tester) async {
    // -0.5 + n is whole-half: 0.5 lies on it. -0.25 + n * 0.5 has quarters:
    // 0.25 lies on it. A tap there lands on the grid value, never one round.
    for (final (min, step, target) in [(-0.5, 1.0, 0.5), (-0.25, 0.5, 0.25)]) {
      final heard = <double>[];
      var value = min;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudySlider(
              value: value,
              min: min,
              max: 10,
              step: step,
              onChanged: (next) {
                heard.add(next);
                setState(() => value = next);
              },
            ),
          ),
        ),
      );
      final track = tester.getRect(_track);
      await tester.tapAt(
        Offset(
          track.left + 11 + (track.width - 22) * ((target - min) / (10 - min)),
          track.center.dy,
        ),
      );
      await tester.pumpAndSettle();
      final reason = 'min $min step $step aiming $target';
      expect(heard, [target], reason: reason);
      expect(_text(tester), _spell(target), reason: reason);
      expect(
        tester.getSemantics(_slider).value,
        _spell(target),
        reason: reason,
      );
    }
  });

  testWidgets(
    'iOS 26+: a native report from a negative fractional min lands on the '
    'grid',
    (tester) async {
      final native = GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      for (final (min, step, reported) in [
        (-0.5, 1.0, 0.5),
        (-0.25, 0.5, 0.25),
      ]) {
        final heard = <double>[];
        var value = min;
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) => CloudySlider(
                value: value,
                min: min,
                max: 10,
                step: step,
                onChanged: (next) {
                  heard.add(next);
                  setState(() => value = next);
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await native.barEvent(_control, 'changed', {'value': reported});
        await tester.pumpAndSettle();
        final reason = 'min $min step $step reporting $reported';
        expect(heard, [reported], reason: reason);
        expect(_text(tester), _spell(reported), reason: reason);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a min or step drifted by float arithmetic spells its short form, never '
    'seventeen digits',
    (tester) async {
      for (final (min, step, atMin) in [
        (0.1 * 3, 0.1, '0.3'),
        (0.0, 0.1 * 3, '0.0'),
      ]) {
        final heard = <double>[];
        var value = min;
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) => CloudySlider(
                value: value,
                min: min,
                max: 1,
                step: step,
                onChanged: (next) {
                  heard.add(next);
                  setState(() => value = next);
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_text(tester), atMin, reason: 'min $min');
        final track = tester.getRect(_track);
        await tester.tapAt(
          Offset(
            track.left + track.width * ((0.6 - min) / (1 - min)),
            track.center.dy,
          ),
        );
        await tester.pumpAndSettle();
        final reason = 'min $min step $step';
        expect(heard, [0.6], reason: reason);
        expect(_text(tester), '0.6', reason: reason);
        expect(tester.getSemantics(_slider).value, '0.6', reason: reason);
      }
    },
  );
}
