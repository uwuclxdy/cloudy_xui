// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyType.scaled pins: tracking is an em value, so under a text scale a
// tracked style tracks at em x the size it renders at. The styles below are
// written by hand, never read back from CloudyType.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Adds 4px to every size: not a linear factor, so a helper multiplying the
/// raw px by one scale factor lands off the expected value.
class _Plus4 extends TextScaler {
  /// Constructs the scaler.
  // ignore: unnecessary_type_name_in_constructor
  const _Plus4();

  @override
  double scale(double fontSize) => fontSize + 4;

  @override
  double get textScaleFactor => 1;

  @override
  TextScaler clamp({double minScaleFactor = 0, double maxScaleFactor = 1e9}) =>
      this;
}

void main() {
  // (name, style, em, px)
  const cases = <(String, TextStyle, double, double)>[
    ('tight', TextStyle(fontSize: 20, letterSpacing: -0.2), -0.01, 20.0),
    ('loose', TextStyle(fontSize: 16, letterSpacing: 0.32), 0.02, 16.0),
  ];

  for (final (name, style, em, px) in cases) {
    test('$name tracks at ${em}em of the size at 1.3x', () {
      final out = CloudyType.scaled(style, const TextScaler.linear(1.3));
      expect(out.letterSpacing, closeTo(em * 1.3 * px, 1e-9));
      expect(out.fontSize, px);
    });

    test("$name tracks at ${em}em of a nonlinear scaler's size", () {
      final out = CloudyType.scaled(style, const _Plus4());
      expect(out.letterSpacing, closeTo(em * (px + 4), 1e-9));
    });

    test('$name keeps its declared tracking at 1.0x', () {
      final out = CloudyType.scaled(style, TextScaler.noScaling);
      expect(out.letterSpacing, closeTo(em * px, 1e-9));
    });
  }

  test('a style with no tracking or no size comes back unchanged', () {
    const scaler = TextScaler.linear(1.3);
    const noTracking = TextStyle(fontSize: 14);
    expect(CloudyType.scaled(noTracking, scaler), same(noTracking));
    const noSize = TextStyle(letterSpacing: 1);
    expect(CloudyType.scaled(noSize, scaler), same(noSize));
    const zeroSize = TextStyle(fontSize: 0, letterSpacing: 1);
    expect(CloudyType.scaled(zeroSize, scaler), same(zeroSize));
  });
}
