// The Android spring pins: the three M3 Expressive spatial springs as Flutter
// reads them, the clock each runs for, the curve against the closed-form
// oracle, and the move a duration token maps to per platform.
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

void main() {
  test('each spring is mass 1 with the ratio taken as a ratio', () {
    // damping = ratio * 2 * sqrt(stiffness), hand-computed.
    final cases = {
      CloudySpring.fast: (stiffness: 800.0, damping: 33.94112549695428),
      CloudySpring.standard: (stiffness: 380.0, damping: 31.189741903388683),
      CloudySpring.slow: (stiffness: 200.0, damping: 22.627416997969522),
    };
    for (final MapEntry(key: spring, value: want) in cases.entries) {
      final d = spring.description;
      expect(d.mass, 1, reason: spring.name);
      expect(d.stiffness, want.stiffness, reason: spring.name);
      expect(d.damping, closeTo(want.damping, 1e-9), reason: spring.name);
    }
  });

  test('a spring settles where its envelope crosses a thousandth', () {
    // ln(1 / (1e-3 * sqrt(1 - ζ²))) / (ζ sqrt(k)), hand-computed.
    final cases = {
      CloudySpring.fast: (oracle: m3Fast, ms: 420.193),
      CloudySpring.standard: (oracle: m3Default, ms: 475.707),
      CloudySpring.slow: (oracle: m3Slow, ms: 655.717),
    };
    for (final MapEntry(key: spring, value: want) in cases.entries) {
      final settle = spring.settle;
      expect(
        settle.inMicroseconds / 1000,
        closeTo(want.ms, 0.001),
        reason: spring.name,
      );
      // From the settle on, the oracle never strays a thousandth from 1.
      for (var ms = settle.inMilliseconds + 1; ms < 3000; ms += 3) {
        expect(
          (springAt(want.oracle, Duration(milliseconds: ms)) - 1).abs(),
          lessThanOrEqualTo(1e-3),
          reason: '${spring.name} at ${ms}ms',
        );
      }
    }
  });

  test('a spring curve is the closed-form response over its settle', () {
    final cases = {
      CloudySpring.fast: m3Fast,
      CloudySpring.standard: m3Default,
      CloudySpring.slow: m3Slow,
    };
    for (final MapEntry(key: spring, value: oracle) in cases.entries) {
      final total = spring.settle;
      for (final ms in [10, 40, 80, 120, 200, 300, 400]) {
        if (ms * 1000 >= total.inMicroseconds) continue;
        expect(
          spring.curve.transform(ms * 1000 / total.inMicroseconds),
          closeTo(springAt(oracle, Duration(milliseconds: ms)), 1e-9),
          reason: '${spring.name} at ${ms}ms',
        );
      }
      expect(spring.curve.transform(1), 1, reason: spring.name);
    }
    // Under-damped: the fast spring overshoots, about 9.5% (e^(-πζ/√(1-ζ²))).
    final peak = springAt(m3Fast, const Duration(milliseconds: 139));
    expect(peak, closeTo(1.0948, 0.001));
  });

  group('cloudyMove', () {
    test('Android maps each spatial token to its spring', () {
      final cases = {
        CloudyMotion.tint: (spring: CloudySpring.fast, oracle: m3Fast),
        CloudyMotion.near: (spring: CloudySpring.fast, oracle: m3Fast),
        CloudyMotion.far: (spring: CloudySpring.standard, oracle: m3Default),
        CloudyMotion.slide: (spring: CloudySpring.standard, oracle: m3Default),
        CloudyMotion.cross: (spring: CloudySpring.slow, oracle: m3Slow),
      };
      for (final MapEntry(key: token, value: want) in cases.entries) {
        final move = cloudyMove(
          TargetPlatform.android,
          token,
          CloudyMotion.easeOut,
        );
        final reason = '${token.inMilliseconds}ms';
        expect(move.duration, want.spring.settle, reason: reason);
        const at = Duration(milliseconds: 90);
        final t = at.inMicroseconds / move.duration.inMicroseconds;
        expect(
          move.move.transform(t),
          closeTo(springAt(want.oracle, at), 1e-9),
          reason: reason,
        );
        // The fade keeps the web's curve over the web's token, then holds.
        expect(
          move.fade.transform(t),
          closeTo(webEaseOut.transform(90 / token.inMilliseconds), 1e-9),
          reason: reason,
        );
        final atToken = token.inMicroseconds / move.duration.inMicroseconds;
        expect(move.fade.transform(atToken), closeTo(1, 1e-9), reason: reason);
        expect(move.fade.transform(0.99), 1, reason: reason);
      }
    });

    test('every other platform keeps the web token and curve', () {
      for (final platform in [
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.fuchsia,
        TargetPlatform.linux,
        TargetPlatform.windows,
      ]) {
        final move = cloudyMove(platform, CloudyMotion.near, webEaseOut);
        expect(move.duration, CloudyMotion.near, reason: platform.name);
        expect(move.move, same(webEaseOut), reason: platform.name);
        expect(move.fade, same(webEaseOut), reason: platform.name);
      }
    });

    test('reduced motion keeps the web clock on Android', () {
      final move = cloudyMove(
        TargetPlatform.android,
        CloudyMotion.near,
        webStandard,
        reduce: true,
      );
      expect(move.duration, CloudyMotion.near);
      expect(move.move, same(webStandard));
      expect(move.fade, same(webStandard));
    });

    test('an exit token keeps its cubic on Android too', () {
      for (final token in [
        CloudyMotion.outTint,
        CloudyMotion.outNear,
        CloudyMotion.outFar,
      ]) {
        final move = cloudyMove(
          TargetPlatform.android,
          token,
          CloudyMotion.standard,
        );
        expect(move.duration, token);
        expect(move.move, same(CloudyMotion.standard));
        expect(move.fade, same(CloudyMotion.standard));
      }
    });
  });
}
