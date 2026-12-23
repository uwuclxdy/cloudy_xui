// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyType.scaled pins: the web's tracking is an em value, so under a text
// scale every tracked style tracks at em x the size it renders at. Each em
// below is read off the web rule the style ports (tokens.css h1-h3 and --caps,
// components.css .page-title and .stat-value) and each size is typed by hand,
// never read back from CloudyType.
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
  // (name, style, web em, web px)
  final cases = [
    ('lg', CloudyType.lg, -0.01, 20.0), // h3, --t-5
    ('xl', CloudyType.xl, -0.02, 26.0), // h2, --t-6
    ('x2l', CloudyType.x2l, -0.025, 34.0), // .page-state-title, --t-7
    ('x3l', CloudyType.x3l, -0.03, 46.0), // h1, --t-8
    ('x4l', CloudyType.x4l, -0.045, 64.0), // .page-title, --t-9
    ('label', CloudyType.label, 0.09, 11.0), // .label, --caps
    ('statValue', CloudyType.statValue, -0.03, 34.0), // .stat-value, --t-7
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
    expect(CloudyType.scaled(CloudyType.base, scaler), same(CloudyType.base));
    const noSize = TextStyle(letterSpacing: 1);
    expect(CloudyType.scaled(noSize, scaler), same(noSize));
    const zeroSize = TextStyle(fontSize: 0, letterSpacing: 1);
    expect(CloudyType.scaled(zeroSize, scaler), same(zeroSize));
  });
}
