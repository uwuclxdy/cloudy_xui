// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A Reduce Motion flip reaches a widget nothing else rebuilds: the spinner
// reads reduced motion in `didChangeDependencies`, so it stops and restarts
// only if the flip runs that, as a `MediaQuery` change would.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/painted.dart';

/// Whether a dot of the spinner leaves the line within a round.
Future<bool> _moves(WidgetTester tester) async {
  final mark = find.descendant(
    of: find.byType(CloudySpinner),
    matching: find.byType(CustomPaint),
  );
  var moves = false;
  for (var i = 0; i < 11; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    moves |= circlesOf(tester, mark).any((dot) => dot.centre.dy != 8);
  }
  return moves;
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
    expect(await _moves(tester), isTrue, reason: 'before the flip');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    await tester.pump();
    expect(await _moves(tester), isFalse, reason: 'with Reduce Motion on');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await tester.pump();
    expect(await _moves(tester), isTrue, reason: 'once it is off again');
    await tester.pumpWidget(const SizedBox());
  });
}
