// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyGlide: a move that is turned round goes on from its place at its
// speed, a held number stands where the finger is, and reduced motion moves
// nothing.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/os_flags.dart';

/// Holds one glide under a context a test can reach.
class _Holder extends StatefulWidget {
  const _Holder();

  @override
  State<_Holder> createState() => _HolderState();
}

class _HolderState extends State<_Holder> with SingleTickerProviderStateMixin {
  late final CloudyGlide glide = CloudyGlide(vsync: this);

  @override
  void dispose() {
    glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

Future<_HolderState> _pump(WidgetTester tester, {bool reduce = false}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: const _Holder(),
    ),
  );
  return tester.state(find.byType(_Holder));
}

/// Pumps [steps] ms apart and expects [glide] on the closed form from [from]
/// at [speed] toward [to].
Future<({double at, double speed})> _expectRun(
  WidgetTester tester,
  CloudyGlide glide, {
  required double from,
  required double to,
  required double speed,
  Spring spring = travelSpring,
  List<int> steps = const [8, 16, 24, 40],
}) async {
  var elapsed = Duration.zero;
  late ({double at, double speed}) now;
  for (final step in steps) {
    final d = Duration(milliseconds: step);
    await tester.pump(d);
    elapsed += d;
    now = glideFrom(spring, from, to, speed, elapsed);
    expect(glide.value, closeTo(now.at, 1e-6), reason: '$elapsed');
    expect(glide.speed, closeTo(now.speed, 1e-4), reason: '$elapsed');
  }
  return now;
}

void main() {
  testWidgets('a move turned round goes on from its place at its speed', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.glide.go(s.context, 1);
    await tester.pump();
    final half = await _expectRun(tester, s.glide, from: 0, to: 1, speed: 0);
    expect(half.at, inExclusiveRange(0.2, 0.95));
    s.glide.go(s.context, 0);
    await tester.pump();
    expect(s.glide.value, closeTo(half.at, 1e-6), reason: 'the turn');
    await _expectRun(tester, s.glide, from: half.at, to: 0, speed: half.speed);
    await tester.pumpAndSettle();
    expect(s.glide.value, 0);
  });

  testWidgets('turned round between two frames it stands still in none', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.glide.go(s.context, 1);
    await tester.pump();
    final half = await _expectRun(
      tester,
      s.glide,
      from: 0,
      to: 1,
      speed: 0,
      steps: const [48],
    );
    s.glide.go(s.context, 0);
    expect(s.glide.value, half.at);
    await _expectRun(tester, s.glide, from: half.at, to: 0, speed: half.speed);
    await tester.pumpAndSettle();
  });

  testWidgets('sent somewhere else before every frame it gets on from rest', (
    tester,
  ) async {
    final s = await _pump(tester);
    const frame = Duration(milliseconds: 16);
    // Two at once, before the first frame, are one move.
    s.glide
      ..go(s.context, 2)
      ..go(s.context, 1);
    await tester.pump(frame);
    expect(s.glide.value, 0, reason: 'its first frame');
    var now = (at: 0.0, speed: 0.0);
    for (var i = 1; i <= 12; i++) {
      final to = 1 + i / 10;
      s.glide.go(s.context, to);
      await tester.pump(frame);
      now = glideFrom(travelSpring, now.at, to, now.speed, frame);
      expect(s.glide.value, closeTo(now.at, 1e-6), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(s.glide.value, 2.2);
  });

  testWidgets('a held number stands at the finger and leaves at its speed', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.glide.go(s.context, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    s.glide.hold(0.3);
    expect(s.glide.value, 0.3);
    await tester.pump(const Duration(milliseconds: 200));
    expect(s.glide.value, 0.3, reason: 'no spring runs under a finger');
    s.glide.go(s.context, 1, speed: 6);
    await tester.pump();
    await _expectRun(tester, s.glide, from: 0.3, to: 1, speed: 6);
    await tester.pumpAndSettle();
  });

  testWidgets('under reduced motion a move stands at its end, a tone runs', (
    tester,
  ) async {
    osRemoveAnimations(tester);
    final s = await _pump(tester, reduce: true);
    s.glide.go(s.context, 1);
    expect(s.glide.value, 1);
    s.glide.go(s.context, 0, moves: false);
    await tester.pump();
    await _expectRun(tester, s.glide, from: 1, to: 0, speed: 0);
    await tester.pumpAndSettle();
  });
}
