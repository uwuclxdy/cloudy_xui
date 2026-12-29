// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native slider while its range changes under a drag: a value is
// an absolute number, so one the new range still holds reaches the app, and
// only one outside it is dropped.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Native's drag value [sent] on a 0..[fromMax] slider, sent while the
/// update to 0..[toMax] is still on its way; returns what the app heard.
Future<List<double>> _race(
  WidgetTester tester, {
  required double fromMax,
  required double toMax,
  required double sent,
}) async {
  final native = GlassNative(tester)..install();
  final heard = <double>[];
  Widget ranged(double max) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(
      child: SizedBox(
        width: 300,
        child: CloudySlider(value: 5, max: max, onChanged: heard.add),
      ),
    ),
  );
  await tester.pumpWidget(ranged(fromMax));
  await tester.pumpAndSettle();
  final gate = Completer<void>();
  native.updateGate = gate;
  await tester.pumpWidget(ranged(toMax));
  await native.barEvent(_control, 'changed', {'value': sent});
  gate.complete();
  native.updateGate = null;
  await tester.pumpAndSettle();
  return heard;
}

/// Native's drag value [sent] on a [min]..[max] slider with no update in
/// flight; returns what the app heard and every error reported.
Future<(List<double>, List<FlutterErrorDetails>)> _drag(
  WidgetTester tester, {
  required double min,
  required double max,
  required double sent,
}) async {
  final native = GlassNative(tester)..install();
  final heard = <double>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Center(
        child: SizedBox(
          width: 300,
          child: CloudySlider(
            value: min,
            min: min,
            max: max,
            onChanged: heard.add,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);
  await native.barEvent(_control, 'changed', {'value': sent});
  await tester.pump();
  FlutterError.onError = previous;
  return (heard, errors);
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  // UIKit holds a slider's bounds as Float, so a drag to an end reports the
  // bound float32 rounded it to: 0.6 reads 0.6000000238418579, 0.7 reads
  // 0.699999988079071.
  testWidgets(
    "a drag to a max float32 rounds up reaches the app as the app's max",
    (tester) async {
      final (heard, errors) = await _drag(
        tester,
        min: 0,
        max: 0.6,
        sent: 0.6000000238418579,
      );
      expect(errors, isEmpty);
      expect(heard, [0.6]);
    },
    variant: _iOS,
  );

  testWidgets(
    "a drag to a min float32 rounds down reaches the app as the app's min",
    (tester) async {
      final (heard, errors) = await _drag(
        tester,
        min: 0.7,
        max: 1,
        sent: 0.699999988079071,
      );
      expect(errors, isEmpty);
      expect(heard, [0.7]);
    },
    variant: _iOS,
  );

  testWidgets('a value well outside the range is reported, never heard', (
    tester,
  ) async {
    final (heard, errors) = await _drag(tester, min: 0, max: 1, sent: 5);
    expect(heard, isEmpty);
    expect(errors, hasLength(1));
  }, variant: _iOS);

  testWidgets('a value the widened range still holds reaches the app', (
    tester,
  ) async {
    expect(await _race(tester, fromMax: 100, toMax: 200, sent: 80), [80.0]);
  }, variant: _iOS);

  testWidgets('a value on the new range bound reaches the app', (tester) async {
    expect(await _race(tester, fromMax: 100, toMax: 10, sent: 10), [10.0]);
  }, variant: _iOS);

  testWidgets('a value outside the narrowed range is dropped', (tester) async {
    expect(await _race(tester, fromMax: 100, toMax: 10, sent: 80), isEmpty);
  }, variant: _iOS);

  testWidgets('with the range unchanged, the value reaches the app', (
    tester,
  ) async {
    expect(await _race(tester, fromMax: 100, toMax: 100, sent: 80), [80.0]);
  }, variant: _iOS);
}
