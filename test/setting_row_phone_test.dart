// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A setting row on a phone reads as Android's own Settings: the label and
// description on the left, a switch at the row's right end centred on them,
// the whole row one target; a slider row draws its value at the label line's
// trailing end with the track under the text, a value too wide for the line
// dropping under the label on that same trailing edge, and on a wide window
// holds the slider at a fixed slot beside the text with the slider drawing the
// value beside its own track. Every row survives a large text size at a
// phone's width.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _label = 'Auto-scale instances';
const _desc = 'Add workers when queue depth passes 100.';
const _sliderLabel = 'Most instances in a spike';
const _sliderDesc = 'Workers added when traffic jumps.';

/// The probe's reply on an iOS 26+ that measured the switch and slider at
/// launch (the iOS 27.0 simulator's sizes).
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
  },
};

final Finder _row = find.byType(CloudySettingRow);
final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));
final Finder _rowValue = find.byKey(const ValueKey('cloudySettingValue'));
final Finder _sliderValue = find.byKey(const ValueKey('cloudySliderValue'));
final Finder _sliderTrack = find.byKey(const ValueKey('cloudySliderTrack'));

void _noop(bool value) {}

void _noSlide(double value) {}

String _instances(double value) => '${value.round()} instances';

/// [card] at the top of a [width]-wide window, as on a phone's page.
Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  double width = 390,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(child: card),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

CloudySettingRow _switchRow({
  String label = _label,
  String? description = _desc,
  ValueChanged<bool>? onChanged = _noop,
}) => CloudySettingRow(
  label: label,
  description: description,
  value: true,
  onChanged: onChanged,
);

CloudySettingRow _sliderRow({
  String label = _sliderLabel,
  String? description = _sliderDesc,
  double value = 6,
  String Function(double)? format = _instances,
}) => CloudySettingRow(
  label: label,
  description: description,
  slider: CloudySlider(
    value: value,
    min: 1,
    max: 20,
    format: format,
    onChanged: _noSlide,
  ),
);

/// The phone label line (private to `setting_row.dart`): the nearest render
/// object above both the label and the value texts.
RenderBox _labelLine(WidgetTester tester, String label) {
  final value = tester.renderObject(
    find.byKey(const ValueKey('cloudySettingValue')),
  );
  var node = tester.renderObject(find.text(label));
  while (node.parent != null && !_contains(node.parent!, value)) {
    node = node.parent!;
  }
  return node.parent! as RenderBox;
}

bool _contains(RenderObject ancestor, RenderObject node) {
  for (RenderObject? child = node; child != null; child = child.parent) {
    if (child == ancestor) return true;
  }
  return false;
}

/// The switch's right edge on the content edge, its centre on the text
/// block's, the label and description at the content start.
void _expectTrailingSwitch(WidgetTester tester, Rect control, String reason) {
  final row = tester.getRect(_row);
  final label = tester.getRect(find.text(_label));
  final desc = tester.getRect(find.text(_desc));
  expect(control.right, row.right - 20, reason: '$reason: right edge');
  expect(
    control.center.dy,
    closeTo((label.top + desc.bottom) / 2, 0.5),
    reason: '$reason: centred on the text',
  );
  expect(label.left, row.left + 20, reason: '$reason: label start');
  expect(desc.left, row.left + 20, reason: '$reason: description start');
  expect(
    desc.right,
    lessThanOrEqualTo(control.left),
    reason: '$reason: text clear of the switch',
  );
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'phone: the drawn switch trails at the content right edge, centred on '
    'the label and description, both brightnesses',
    (tester) async {
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      for (final brightness in Brightness.values) {
        await _pump(
          tester,
          CloudySettingsCard(rows: [_switchRow()]),
          brightness: brightness,
        );
        final reason = '${defaultTargetPlatform.name} $brightness';
        expect(tester.getSize(_track), const Size(44, 26), reason: reason);
        _expectTrailingSwitch(tester, tester.getRect(_track), reason);
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    "phone: Apple's switch trails at the content right edge, centred on the "
    'label and description, both brightnesses',
    (tester) async {
      GlassNative(tester)
        ..support = _measured
        ..install();
      for (final brightness in Brightness.values) {
        await _pump(
          tester,
          CloudySettingsCard(rows: [_switchRow()]),
          brightness: brightness,
        );
        final control = find.byType(UiKitView);
        expect(control, findsOneWidget);
        expect(tester.getSize(control), const Size(63, 28));
        _expectTrailingSwitch(tester, tester.getRect(control), '$brightness');
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a tap anywhere on a switch row flips it once, on a phone and '
      'on a wide window', (tester) async {
    for (final width in [390.0, 1280.0]) {
      final changes = <bool>[];
      await _pump(
        tester,
        CloudySettingsCard(rows: [_switchRow(onChanged: changes.add)]),
        width: width,
      );
      final row = tester.getRect(_row);
      await tester.tap(find.text(_label));
      await tester.tap(find.text(_desc));
      await tester.tapAt(row.topLeft + const Offset(4, 4));
      await tester.tapAt(row.bottomRight - const Offset(4, 4));
      await tester.tap(_track);
      await tester.pump();
      expect(changes, [false, false, false, false, false], reason: '$width');
    }
  });

  testWidgets('phone: a slider row draws its value at the label line end and '
      'the track across the content width under the text', (tester) async {
    await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
    final row = tester.getRect(_row);
    final label = tester.getRect(find.text('Most instances in a spike'));
    final desc = tester.getRect(find.text('Workers added when traffic jumps.'));
    final value = tester.getRect(_rowValue);
    final slider = tester.getRect(find.byType(CloudySlider));
    expect(find.text('6 instances'), findsOneWidget);
    expect(value.right, row.right - 20);
    expect(value.top, closeTo(label.top, 0.5));
    expect(label.left, row.left + 20);
    expect(slider.top, greaterThan(desc.bottom));
    expect(slider.left, row.left + 20);
    expect(slider.width, row.width - 40);
    final track = tester.getRect(_sliderTrack);
    expect(track.left, row.left + 20);
    expect(track.right, row.right - 20);
  });

  testWidgets('wide: a slider row holds the slider at 200 beside the text, '
      'the slider drawing its value beside its own track', (tester) async {
    // The reference card is the golden sample's 480px.
    await _pump(
      tester,
      SizedBox(width: 480, child: CloudySettingsCard(rows: [_sliderRow()])),
      width: 1280,
    );
    final row = tester.getRect(_row);
    final text = tester.getRect(
      find.byKey(const ValueKey('cloudySettingText')),
    );
    final slider = tester.getRect(find.byType(CloudySlider));
    expect(slider.width, 200);
    expect(slider.right, row.right - 20);
    expect(slider.left - text.right, 24);
    expect(text.left, row.left + 20);
    expect(text.width, row.width - 40 - 24 - 200);
    expect(slider.center.dy, closeTo(text.center.dy, 0.5));
    // The value takes no width from the text column: the label holds one
    // line in the real font (the test face is the package's) and the slider
    // draws the value past its track.
    expect(tester.getRect(find.text(_sliderLabel)).height, lessThan(30));
    expect(_rowValue, findsNothing);
    expect(_sliderValue, findsOneWidget);
    expect(tester.getRect(_sliderValue).right, slider.right);
    expect(
      tester.getRect(_sliderValue).left,
      greaterThan(tester.getRect(_sliderTrack).right),
    );
  });

  testWidgets('a slider in a setting row shows one value: the row draws it on '
      'a phone, the slider beside its track over 768px', (tester) async {
    for (final (width, rowDrawn) in [(390.0, true), (1280.0, false)]) {
      await _pump(
        tester,
        SizedBox(width: 640, child: CloudySettingsCard(rows: [_sliderRow()])),
        width: width,
      );
      final reason = '$width';
      expect(find.text('6 instances'), findsOneWidget, reason: reason);
      expect(
        _rowValue,
        rowDrawn ? findsOneWidget : findsNothing,
        reason: reason,
      );
      expect(
        _sliderValue,
        rowDrawn ? findsNothing : findsOneWidget,
        reason: reason,
      );
    }
  });

  testWidgets('a long value at 2x on 360 wraps or ellipsizes, never '
      'overflows', (tester) async {
    await _pump(
      tester,
      SizedBox(
        width: 320,
        child: CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: _sliderLabel,
              description: _sliderDesc,
              slider: CloudySlider(
                value: 6,
                min: 1,
                max: 20,
                format: (v) => '${v.round()} requests per second, at most',
                onChanged: _noSlide,
              ),
            ),
          ],
        ),
      ),
      width: 360,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final row = tester.getRect(_row);
    final readout = tester.getRect(_rowValue);
    expect(readout.left, greaterThanOrEqualTo(row.left + 20));
    expect(readout.right, row.right - 20);
  });

  testWidgets('wide: a long value at 2x ellipsizes inside the slider slot, '
      'never overflows', (tester) async {
    await _pump(
      tester,
      SizedBox(
        width: 480,
        child: CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: _sliderLabel,
              description: _sliderDesc,
              slider: CloudySlider(
                value: 6,
                min: 1,
                max: 20,
                format: (v) => '${v.round()} requests per second, at most',
                onChanged: _noSlide,
              ),
            ),
          ],
        ),
      ),
      width: 1280,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final slider = tester.getRect(find.byType(CloudySlider));
    final readout = tester.getRect(_sliderValue);
    final track = tester.getRect(_sliderTrack);
    expect(readout.right, slider.right);
    expect(readout.left, greaterThanOrEqualTo(slider.left));
    expect(track.right, lessThanOrEqualTo(readout.left));
  });

  testWidgets('a wrapped slider passed as control: is refused with a clear '
      'error', (tester) async {
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    await _pump(
      tester,
      SizedBox(
        width: 640,
        child: CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Volume',
              control: Semantics(
                label: 'Volume',
                child: const CloudySlider(value: 40, onChanged: _noSlide),
              ),
            ),
          ],
        ),
      ),
      width: 1280,
    );
    FlutterError.onError = previous;
    expect(
      reported.any((details) => '${details.exception}'.contains('slider slot')),
      isTrue,
      reason: 'the refusal names the slider slot',
    );
  });

  testWidgets(
    "iOS 26+: a slider row beside Apple's slider shows one value, the row's",
    (tester) async {
      GlassNative(tester)
        ..support = _measured
        ..install();
      await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
      expect(find.byType(UiKitView), findsOneWidget);
      expect(find.text('6 instances'), findsOneWidget);
      expect(_sliderValue, findsNothing);
      final row = tester.getRect(_row);
      expect(tester.getRect(find.byType(UiKitView)).width, row.width - 40);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets("the row's value stays out of the reading order: the slider "
      'node carries it', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
    final slider = tester.getSemantics(find.byType(CloudySlider));
    expect(slider.flagsCollection.isSlider, isTrue);
    expect(slider.value, '6 instances');
    final read = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.label)
        .where((label) => label.contains('6 instances'));
    expect(read, isEmpty);
    handle.dispose();
  });

  testWidgets('a slider row is one screen-reader element: it names the row, '
      'carries the value and steps', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
    final named = tester.semantics
        .simulatedAccessibilityTraversal()
        .where((node) => node.label.isNotEmpty)
        .toList();
    expect(named, hasLength(1));
    expect(
      named.single,
      isSemantics(
        label: '$_sliderLabel\n$_sliderDesc',
        value: '6 instances',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets("iOS 26+: a slider row stays one element over Apple's slider, "
      'naming the row and carrying the value and steps', (tester) async {
    GlassNative(tester)
      ..support = _measured
      ..install();
    final handle = tester.ensureSemantics();
    await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
    final named = tester.semantics
        .simulatedAccessibilityTraversal()
        .where((node) => node.label.isNotEmpty)
        .toList();
    expect(named, hasLength(1));
    expect(
      named.single,
      isSemantics(
        label: '$_sliderLabel\n$_sliderDesc',
        value: '6 instances',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a slider row with showValue off draws no value', (tester) async {
    await _pump(
      tester,
      const CloudySettingsCard(
        rows: [
          CloudySettingRow(
            label: 'Volume',
            slider: CloudySlider(
              value: 40,
              onChanged: _noSlide,
              showValue: false,
            ),
          ),
        ],
      ),
    );
    expect(_rowValue, findsNothing);
    expect(_sliderValue, findsNothing);
    expect(find.text('40'), findsNothing);
  });

  testWidgets('a disabled slider row steps its value to textDisabled', (
    tester,
  ) async {
    await _pump(
      tester,
      const CloudySettingsCard(
        rows: [
          CloudySettingRow(
            label: 'Volume',
            enabled: false,
            slider: CloudySlider(value: 40, onChanged: _noSlide),
          ),
        ],
      ),
    );
    final style = tester.widget<Text>(_rowValue).style!;
    expect(style.color, cloudyMocha.textDisabled);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  testWidgets('phone: a switch row and a slider row hold a long label at '
      'text scale 1.3 and 2.0 with no overflow', (tester) async {
    const long =
        'Deploy every merged branch to the staging cluster before production';
    for (final scale in [1.3, 2.0]) {
      await _pump(
        tester,
        CloudySettingsCard(
          rows: [
            _switchRow(label: long),
            _sliderRow(label: long),
          ],
        ),
        textScale: scale,
      );
      expect(tester.takeException(), isNull, reason: '$scale');
      final rows = [for (var i = 0; i < 2; i++) tester.getRect(_row.at(i))];
      final control = tester.getRect(_track);
      expect(control.right, rows[0].right - 20, reason: '$scale switch');
      expect(
        tester.getRect(find.text(long).at(0)).right,
        lessThanOrEqualTo(control.left),
        reason: '$scale label clear of the switch',
      );
      // A line too narrow for both drops the value under the label, in the
      // row's content box; where both fit, the value trails the label.
      final label = tester.getRect(find.text(long).at(1));
      final value = tester.getRect(_rowValue);
      expect(value.left, greaterThanOrEqualTo(rows[1].left + 20));
      expect(value.right, lessThanOrEqualTo(rows[1].right - 20));
      expect(label.left, rows[1].left + 20);
      expect(
        value.top >= label.bottom || label.right <= value.left,
        isTrue,
        reason: '$scale label clear of the value',
      );
    }
  });

  testWidgets('right to left on a phone: the text leads at the right, the '
      'switch trails at the left content edge', (tester) async {
    await _pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: CloudySettingsCard(rows: [_switchRow()]),
      ),
    );
    final row = tester.getRect(_row);
    final track = tester.getRect(_track);
    final desc = tester.getRect(find.text(_desc));
    expect(track.left, row.left + 20);
    expect(tester.getRect(find.text(_label)).right, row.right - 20);
    expect(desc.right, row.right - 20);
    expect(desc.left, greaterThanOrEqualTo(track.right));
  });

  testWidgets('right to left on a phone: a slider row keeps the value at the '
      'leading-in-RTL edge and the label on the right', (tester) async {
    for (final (scale, beside) in [(1.3, true), (2.0, false)]) {
      await _pump(
        tester,
        Directionality(
          textDirection: TextDirection.rtl,
          child: CloudySettingsCard(rows: [_sliderRow()]),
        ),
        textScale: scale,
      );
      final reason = 'x$scale';
      expect(tester.takeException(), isNull, reason: reason);
      final row = tester.getRect(_row);
      final label = tester.getRect(find.text(_sliderLabel));
      final value = tester.getRect(_rowValue);
      expect(
        value.left,
        closeTo(row.left + 20, 0.5),
        reason: '$reason: the value ends on the leading-in-RTL edge',
      );
      expect(
        label.right,
        closeTo(row.right - 20, 0.5),
        reason: '$reason: the label starts at the trailing-in-RTL edge',
      );
      if (beside) {
        expect(
          value.top,
          closeTo(label.top, 0.5),
          reason: '$reason: the value sits beside the label',
        );
        expect(value.right, lessThan(label.left), reason: '$reason: leading');
      } else {
        expect(
          value.top,
          greaterThanOrEqualTo(label.bottom),
          reason: '$reason: the value drops under the label',
        );
      }
    }
  });

  testWidgets("phone: a slider row's baseline is its label's, beside and "
      'stacked', (tester) async {
    // A 30px 'Ag' beside the row in a baseline-aligned Row: the row's baseline
    // is the label's, so the taller 'Ag' sits at the row's top, and a dry pass
    // over the card answers the label's baseline instead of throwing. The
    // expected dry baselines are the Wrap's answers (measured before the
    // label line replaced it).
    Future<void> measure({
      required String label,
      required double value,
      required double textScale,
      required bool beside,
      required double dryBaseline,
      String? description,
      double min = 0,
      double max = 100,
      String Function(double)? format,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('Ag', style: TextStyle(fontSize: 30)),
                    Expanded(
                      child: CloudySettingsCard(
                        rows: [
                          CloudySettingRow(
                            label: label,
                            description: description,
                            slider: CloudySlider(
                              value: value,
                              min: min,
                              max: max,
                              format: format,
                              onChanged: _noSlide,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reason = '$label x$textScale';
      expect(
        tester.getRect(find.text('Ag')).top,
        0.0,
        reason: '$reason: the row aligns on the label',
      );
      final labelRect = tester.getRect(find.text(label));
      final valueRect = tester.getRect(_rowValue);
      if (beside) {
        expect(
          valueRect.top,
          closeTo(labelRect.top, 0.5),
          reason: '$reason: the value sits beside the label',
        );
      } else {
        expect(
          valueRect.top,
          greaterThanOrEqualTo(labelRect.bottom),
          reason: '$reason: the value drops under the label',
        );
      }
      final card = tester.renderObject<RenderBox>(
        find.byType(CloudySettingsCard),
      );
      expect(
        card.getDryBaseline(
          const BoxConstraints(maxWidth: 300),
          TextBaseline.alphabetic,
        ),
        closeTo(dryBaseline, 0.01),
        reason: '$reason: a dry pass answers the label baseline',
      );
    }

    await measure(
      label: 'Workers',
      description: 'How many run at once.',
      value: 40,
      textScale: 1,
      beside: true,
      dryBaseline: 29.7549991607666,
    );
    await measure(
      label: _sliderLabel,
      description: _sliderDesc,
      value: 6,
      min: 1,
      max: 20,
      format: _instances,
      textScale: 2,
      beside: false,
      dryBaseline: 43.5099983215332,
    );
  });

  testWidgets("a dry layout at an unbounded width answers the runs' natural "
      'size, as the layout there does', (tester) async {
    await _pump(tester, CloudySettingsCard(rows: [_sliderRow()]));
    final line = _labelLine(tester, _sliderLabel);
    final label = tester.renderObject<RenderBox>(find.text(_sliderLabel));
    final value = find.ancestor(of: _rowValue, matching: find.byType(SizedBox));
    // The bounded width the row lays out at: the dry size is the laid-out one.
    expect(line.getDryLayout(line.constraints), line.size);
    // Unbounded, the runs sit beside each other at their natural size, as
    // `performLayout`'s own unbounded branch lays them.
    final natural = Size(
      label.size.width + CloudySpace.s3 + tester.getSize(value.first).width,
      label.size.height > tester.getSize(value.first).height
          ? label.size.height
          : tester.getSize(value.first).height,
    );
    expect(line.getDryLayout(const BoxConstraints()), natural);
  });

  testWidgets('a switch row on a phone still announces one switch node '
      'naming both lines', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, CloudySettingsCard(rows: [_switchRow()]));
    final data = tester.getSemantics(_row);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.label, '$_label\n$_desc');
    handle.dispose();
  });

  testWidgets('a value that drops under its label keeps the content trailing '
      'edge, never an indent between', (tester) async {
    for (final (width, scale) in [(360.0, 1.3), (390.0, 2.0)]) {
      final reason = '$width x$scale';
      await _pump(
        tester,
        CloudySettingsCard(rows: [_sliderRow()]),
        width: width,
        textScale: scale,
      );
      expect(tester.takeException(), isNull, reason: reason);
      final row = tester.getRect(_row);
      final label = tester.getRect(find.text(_sliderLabel));
      final value = tester.getRect(_rowValue);
      expect(
        value.top,
        greaterThanOrEqualTo(label.bottom),
        reason: '$reason: the value sits under the label',
      );
      expect(
        value.right,
        closeTo(row.right - 20, 0.5),
        reason: '$reason: the value ends on the content trailing edge',
      );
    }
  });

  testWidgets('a row whose slider is off on its own reads as a disabled row', (
    tester,
  ) async {
    await _pump(
      tester,
      const CloudySettingsCard(
        rows: [
          CloudySettingRow(
            label: 'Volume',
            description: 'System output.',
            slider: CloudySlider(
              value: 40,
              enabled: false,
              onChanged: _noSlide,
            ),
          ),
        ],
      ),
    );
    for (final text in ['Volume', 'System output.']) {
      expect(
        tester.widget<Text>(find.text(text)).style!.color,
        cloudyMocha.textDisabled,
        reason: text,
      );
    }
    expect(
      tester.widget<Text>(_rowValue).style!.color,
      cloudyMocha.textDisabled,
      reason: 'the phone value',
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Volume')));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    final surface = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudySettingSurface')),
    );
    expect(
      (surface.decoration! as BoxDecoration).color,
      const Color(0x00000000),
      reason: 'a disabled row takes no hover',
    );
  });
}
