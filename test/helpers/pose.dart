import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import 'spring_oracle.dart';

/// Expects [actual] to hold every reading of [expected] within [tolerance]:
/// the pose on screen carried across a swap of a motion's direction, which
/// no time passing may move.
void expectSamePose(
  Map<String, double> actual,
  Map<String, double> expected, {
  required String when,
  double tolerance = 1e-6,
}) {
  expect(actual.keys, expected.keys, reason: when);
  for (final MapEntry(:key, :value) in expected.entries) {
    expect(actual[key], closeTo(value, tolerance), reason: '$key $when');
  }
}

/// The pose [share] of the way from [from] to [to], key by key: [share]
/// names each key's own curve, since a fade and a move run on different ones.
Map<String, double> lerpPose(
  Map<String, double> from,
  Map<String, double> to,
  double Function(String key) share,
) => {
  for (final MapEntry(:key, :value) in from.entries)
    key: value + (to[key]! - value) * share(key),
};

/// Pumps one frame per entry of [steps] (ms) and expects each to hold the
/// pose [share] of the way from [from] to [to] at the time elapsed since the
/// swap ([since] of it already gone), so a jump on any sampled frame after
/// it, or a phase run on a shorter clock, reds.
Future<void> expectPoseRun(
  WidgetTester tester,
  Map<String, double> Function() read, {
  required Map<String, double> from,
  required Map<String, double> to,
  required double Function(String key, Duration elapsed) share,
  required String phase,
  List<int> steps = const [16, 38, 53],
  Duration since = Duration.zero,
}) async {
  var elapsed = since;
  for (final step in steps) {
    final d = Duration(milliseconds: step);
    await tester.pump(d);
    elapsed += d;
    expectSamePose(
      read(),
      lerpPose(from, to, (key) => share(key, elapsed)),
      when: '${elapsed.inMilliseconds}ms into the $phase',
    );
  }
}

/// The web's exit: every reading on its standard curve over the full [exit]
/// duration, whatever the entrance had reached.
double Function(String key, Duration elapsed) exitShareOver(Duration exit) =>
    (key, elapsed) => webStandard.transform(
      math.min(1, elapsed.inMicroseconds / exit.inMicroseconds),
    );

/// [exitShareOver] the floating panels' --dur-near exit.
final double Function(String key, Duration elapsed) exitShare = exitShareOver(
  CloudyMotion.outNear,
);

/// An entrance off [platform]: the fade on the web's ease-out over
/// --dur-near; the keys in [standard] (a scrim) on its standard curve; the
/// move on the fade's curve, or on Android on the fast spring.
double Function(String key, Duration elapsed) entranceShare(
  TargetPlatform platform, {
  Set<String> standard = const {'scrim'},
}) => (key, elapsed) {
  final t = math.min<double>(
    1,
    elapsed.inMicroseconds / CloudyMotion.near.inMicroseconds,
  );
  if (standard.contains(key)) return webStandard.transform(t);
  if (key == 'opacity' || platform != TargetPlatform.android) {
    return webEaseOut.transform(t);
  }
  return springAt(m3Fast, elapsed);
};
