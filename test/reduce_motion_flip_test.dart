// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A Reduce Motion flip reaches a widget nothing else rebuilds: the spinner
// reads reduced motion in `didChangeDependencies`, so it stops and restarts
// only if the flip runs that, as a `MediaQuery` change would.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/spinner.dart' show CloudyRingPainter;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How much of a round the spinner's ring stands turned.
double _turn(WidgetTester tester) =>
    (tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(CloudySpinner),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as CloudyRingPainter)
        .turn
        .value;

/// Whether the ring turns: its phase is the clock's, so only a change shows it.
Future<bool> _turns(WidgetTester tester) async {
  final before = _turn(tester);
  await tester.pump(const Duration(milliseconds: 100));
  return _turn(tester) != before;
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('an idle spinner stops and restarts on a Reduce Motion flip', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.iOS),
        home: const Scaffold(body: Center(child: CloudySpinner())),
      ),
    );
    expect(await _turns(tester), isTrue, reason: 'spins before the flip');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_turn(tester), 0, reason: 'rests unturned once Reduce Motion is on');
    expect(tester.binding.hasScheduledFrame, isFalse);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();
    expect(await _turns(tester), isTrue, reason: 'spins once it is off again');
    await tester.pumpWidget(const SizedBox());
  });
}
