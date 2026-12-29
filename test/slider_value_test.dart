// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider's value readout: drawn by default at the trailing end of the
// track in tabular figures, re-drawn on every change, gone with showValue
// off, replaced by an app's formatter, and the same string the slider's
// screen-reader node reads; beside Apple's slider on iOS 26+ too, and its
// reserve measured once per build.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/painted.dart';

const Map<String, Object?> _iOSGlass = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'slider': {'width': null, 'height': 34.0},
  },
};

final Finder _value = find.byKey(const ValueKey('cloudySliderValue'));
final Finder _track = find.byKey(const ValueKey('cloudySliderTrack'));
final Finder _slider = find.byType(CloudySlider);

void _noSlide(double value) {}

Widget _app(Widget slider) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 300, child: slider)),
);

String _text(WidgetTester tester) => tester.widget<Text>(_value).data!;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the value draws at the trailing end, past the track, in '
      'tabular figures', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySlider(value: 50, onChanged: _noSlide)),
    );
    expect(_value, findsOneWidget);
    expect(_text(tester), '50');
    final slider = tester.getRect(_slider);
    final value = tester.getRect(_value);
    final track = tester.getRect(_track);
    expect(value.right, slider.right);
    expect(value.left, greaterThan(track.right));
    expect(track.left, slider.left);
    expect(value.center.dy, closeTo(track.center.dy, 0.5));
    final style = tester.widget<Text>(_value).style!;
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  testWidgets('the value re-draws on every change, and the track keeps its '
      'length across the range', (tester) async {
    var value = 5.0;
    late StateSetter set;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return CloudySlider(value: value, onChanged: _noSlide);
          },
        ),
      ),
    );
    expect(_text(tester), '5');
    final width = tester.getSize(_track).width;
    for (final next in [74.0, 100.0, 0.0]) {
      set(() => value = next);
      await tester.pumpAndSettle();
      expect(_text(tester), _whole(next));
      expect(tester.getSize(_track).width, width, reason: '$next');
    }
  });

  testWidgets('beside the value, a tap still lands at its place on the track', (
    tester,
  ) async {
    final heard = <double>[];
    await tester.pumpWidget(_app(CloudySlider(value: 0, onChanged: heard.add)));
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + 11 + (track.width - 22) * 0.75, track.center.dy),
    );
    await tester.pump();
    expect(heard, [closeTo(75, 0.001)]);
  });

  testWidgets('showValue off draws no value and gives the track the width', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudySlider(value: 50, onChanged: _noSlide, showValue: false),
      ),
    );
    expect(_value, findsNothing);
    expect(find.text('50'), findsNothing);
    expect(tester.getSize(_track).width, 300);
  });

  testWidgets('a value wider than the slider at 2x ellipsizes inside its box, '
      'never overflows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Center(
          child: SizedBox(
            width: 300,
            child: CloudySlider(
              value: 6,
              min: 1,
              max: 20,
              format: (v) => '${v.round()} requests per second, at most',
              onChanged: _noSlide,
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final slider = tester.getRect(_slider);
    final value = tester.getRect(_value);
    final track = tester.getRect(_track);
    expect(value.right, slider.right);
    expect(value.left, greaterThanOrEqualTo(slider.left));
    expect(track.right, lessThanOrEqualTo(value.left));
  });

  testWidgets('a formatter replaces the text, and the node reads the same '
      'string for the value and each step', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 6,
          min: 1,
          max: 20,
          format: (v) => '${v.round()} instances',
          onChanged: _noSlide,
        ),
      ),
    );
    expect(_text(tester), '6 instances');
    final data = tester.getSemantics(_slider);
    expect(data.value, '6 instances');
    expect(data.increasedValue, '7 instances');
    expect(data.decreasedValue, '5 instances');
    handle.dispose();
  });

  testWidgets('the default value and the node read the same string', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final v in [0.0, 42.0, 74.5]) {
      await tester.pumpWidget(
        _app(CloudySlider(value: v, onChanged: _noSlide)),
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_slider).value, _text(tester), reason: '$v');
    }
    handle.dispose();
  });

  testWidgets('the readout stays out of the reading order', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudySlider(value: 37, onChanged: _noSlide)),
    );
    final labels = tester.semantics.simulatedAccessibilityTraversal().map(
      (node) => node.label,
    );
    expect(labels.where((label) => label.contains('37')), isEmpty);
    handle.dispose();
  });

  testWidgets('an open range and a whole value past 2^63 draw their own '
      'spelling, never a saturated integer', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySlider(
          value: 0,
          min: double.negativeInfinity,
          max: double.infinity,
          onChanged: _noSlide,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_text(tester), '0');
    await tester.pumpWidget(
      _app(const CloudySlider(value: 1e20, max: 1e21, onChanged: _noSlide)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_text(tester), '100000000000000000000.0');
    expect(tester.getSemantics(_slider).value, _text(tester));
    handle.dispose();
  });

  testWidgets("an open range never hands an infinite bound to the app's "
      'formatter', (tester) async {
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 3,
          min: double.negativeInfinity,
          max: double.infinity,
          format: (v) {
            heard.add(v);
            return '${v.round()} instances';
          },
          onChanged: _noSlide,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_text(tester), '3 instances');
    expect(heard.where((v) => !v.isFinite), isEmpty);
  });

  for (final inRow in [false, true]) {
    testWidgets('a tap on the line: in every frame the number is the one the '
        'knob stands at, ${inRow ? 'in a row' : 'by itself'}', (tester) async {
      var value = 30.0;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              final slider = CloudySlider(
                value: value,
                step: 5,
                onChanged: (next) => setState(() => value = next),
              );
              return Material(
                child: inRow
                    ? CloudySettingRow(label: 'Keep for', slider: slider)
                    : slider,
              );
            },
          ),
        ),
      );
      final track = tester.getRect(_track);
      // The knob's centre keeps 11 px from both ends.
      double at(double value) => 11 + value / 100 * (track.width - 22);
      final number = inRow
          ? find.byKey(const ValueKey('cloudySettingValue'))
          : _value;
      double knob() => circlesOf(tester, _track).first.centre.dx;
      String written() => tester.widget<Text>(number).data!;

      await tester.tapAt(track.topLeft + Offset(at(80), track.height / 2));
      final seen = <String>{};
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        // The multiple of 5 nearest to the knob.
        final nearest = (knob() - 11) / (track.width - 22) * 100 / 5;
        expect(written(), '${nearest.round() * 5}', reason: 'frame $i');
        seen.add(written());
      }
      expect(value, 80);
      expect(written(), '80');
      expect(seen, containsAll(<String>['30', '50', '80']));
    });
  }

  testWidgets("iOS 26+: the value draws beside Apple's slider", (tester) async {
    GlassNative(tester)
      ..support = Map.of(_iOSGlass)
      ..install();
    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 75,
          format: (v) => '${v.round()}%',
          onChanged: _noSlide,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final view = tester.getRect(find.byType(UiKitView));
    final value = tester.getRect(_value);
    expect(_text(tester), '75%');
    expect(value.right, tester.getRect(_slider).right);
    expect(value.left, greaterThan(view.right));
    expect(value.center.dy, closeTo(view.center.dy, 0.5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("iOS 26+: the native slider's node reads the string the slider "
      'draws, and each step follows the same formatter', (tester) async {
    GlassNative(tester)
      ..support = Map.of(_iOSGlass)
      ..install();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 6,
          min: 1,
          max: 20,
          semanticLabel: 'Volume',
          format: (v) => '${v.round()} instances',
          onChanged: _noSlide,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = find.semantics
        .byFlag(SemanticsFlag.isSlider)
        .evaluate()
        .single;
    // The step is the native one, a tenth of the 19 range, formatted like the
    // drawn readout: 6 + 1.9 = 7.9 and 6 - 1.9 = 4.1.
    expect(
      node,
      isSemantics(
        label: 'Volume',
        value: '6 instances',
        increasedValue: '8 instances',
        decreasedValue: '4 instances',
      ),
    );
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('iOS 26+: with showValue off the native node still reads the '
      "slider's value", (tester) async {
    GlassNative(tester)
      ..support = Map.of(_iOSGlass)
      ..install();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySlider(value: 40, onChanged: _noSlide, showValue: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.semantics.byFlag(SemanticsFlag.isSlider).evaluate().single,
      isSemantics(value: '40'),
    );
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a bare slider takes a semanticLabel: its node carries it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySlider(
          value: 50,
          onChanged: _noSlide,
          semanticLabel: 'Volume',
        ),
      ),
    );
    expect(tester.getSemantics(_slider).label, 'Volume');
    handle.dispose();
  });

  testWidgets('the reserve is measured once per build: a formatter runs once '
      'per candidate and once for the value', (tester) async {
    final calls = <double>[];
    String format(double value) {
      calls.add(value);
      return '${value.round()} units';
    }

    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 6,
          min: 1,
          max: 20,
          format: format,
          onChanged: _noSlide,
        ),
      ),
    );
    // The reserve measures the min, the max and one step in once each; the
    // drawn value adds its own call.
    expect(calls.where((value) => value == 1.0), hasLength(1), reason: 'min');
    expect(calls.where((value) => value == 20.0), hasLength(1), reason: 'max');
    expect(
      calls.where((value) => value == 2.0),
      hasLength(1),
      reason: 'one step in',
    );
    expect(calls, contains(6.0));
  });
}

String _whole(double v) => v.round().toString();
