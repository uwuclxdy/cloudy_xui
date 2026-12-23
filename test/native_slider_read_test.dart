// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the iOS 26+ native slider takes from native's `changed`: UIKit holds
// the range as float32, so a thumb at a bound reports that bound's float32
// rounding, which the app hears as its own bound; nothing past the app's
// range otherwise. Float32 roundings below come from Python's `struct`.
import 'package:cloudy_xui/src/native_control.dart' show CloudyNativeSlider;
import 'package:flutter_test/flutter_test.dart';

CloudyNativeSlider _slider(double min, double max) => CloudyNativeSlider(
  value: min,
  min: min,
  max: max,
  enabled: true,
  text: (value) => value.toString(),
);

void main() {
  test("a range of one point takes that point's float32 rounding", () {
    final slider = _slider(0.6, 0.6);
    expect(slider.read(0.6000000238418579), 0.6);
    expect(slider.read(0.6), 0.6);
    expect(slider.read(0.7), isNull);
  });

  test('a negative range takes the float32 rounding of its outer bound', () {
    final slider = _slider(-0.6, -0.1);
    expect(slider.read(-0.6000000238418579), -0.6);
    // float32(-0.1) rounds inward: a value inside the range, kept as sent.
    expect(slider.read(-0.10000000149011612), -0.10000000149011612);
    expect(slider.read(0.0), isNull);
  });

  test('a bound past float32 keeps its own double bound', () {
    // float32(1e40) is infinite; the app's bound still rejects past it.
    final up = _slider(0, 1e40);
    expect(up.read(5e39), 5e39);
    expect(up.read(1e45), isNull);
    final down = _slider(-1e40, 0);
    expect(down.read(-5e39), -5e39);
    expect(down.read(-1e45), isNull);
  });
}
