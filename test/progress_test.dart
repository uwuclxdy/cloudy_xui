// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProgress pins: the 3px surface2 pill track, the accent fill at the
// value fraction, and the label + value semantics.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _android(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: Center(child: SizedBox(width: 300, child: child)),
);

double _fillWidth(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('cloudyProgressFill'))).width;

void main() {
  testWidgets('the track is 3px tall on surface2 with pill corners', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyProgress(value: 0.64)));
    final track = tester.getSize(
      find.byKey(const ValueKey('cloudyProgressTrack')),
    );
    expect(track.height, 3);
    final colored = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(const ValueKey('cloudyProgressTrack')),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(colored.color, cloudyMocha.surface2);
  });

  testWidgets('the fill is accent at the value fraction of the track', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyProgress(value: 0.64)));
    await tester.pumpAndSettle();
    final trackWidth = tester
        .getSize(find.byKey(const ValueKey('cloudyProgressTrack')))
        .width;
    final fillWidth = tester
        .getSize(find.byKey(const ValueKey('cloudyProgressFill')))
        .width;
    expect(fillWidth, closeTo(trackWidth * 0.64, 0.5));
    final fill = tester.widget<SizedBox>(
      find.byKey(const ValueKey('cloudyProgressFill')),
    );
    final deco = (fill.child! as DecoratedBox).decoration as BoxDecoration;
    expect(deco.color, cloudyMocha.accent);
  });

  testWidgets('android: the fill travels on the default spring', (
    tester,
  ) async {
    await tester.pumpWidget(_android(const CloudyProgress(value: 0.2)));
    await tester.pumpWidget(_android(const CloudyProgress(value: 0.8)));
    var elapsed = Duration.zero;
    for (final step in const [45, 45, 90, 90]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        _fillWidth(tester),
        closeTo(300 * springLerp(m3Default, 0.2, 0.8, elapsed), 1e-6),
        reason: 'at ${elapsed.inMilliseconds}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(_fillWidth(tester), closeTo(240, 1e-6));
  });

  testWidgets('android: a spring dipping under empty holds the fill at 0', (
    tester,
  ) async {
    await tester.pumpWidget(_android(const CloudyProgress(value: 0.5)));
    await tester.pumpWidget(_android(const CloudyProgress(value: 0)));
    // The default spring's one undershoot peaks near 268ms, π / ω_d.
    await tester.pump(const Duration(milliseconds: 268));
    expect(
      springLerp(m3Default, 0.5, 0, const Duration(milliseconds: 268)),
      lessThan(0),
    );
    expect(tester.takeException(), isNull);
    expect(_fillWidth(tester), 0);
    await tester.pumpAndSettle();
    expect(_fillWidth(tester), 0);
  });

  testWidgets('the progress announces its label and value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyProgress(value: 0.64, semanticLabel: 'Uploading')),
    );
    final data = tester.getSemantics(find.byType(CloudyProgress));
    expect(data.label, 'Uploading');
    expect(data.value, '64%');
    handle.dispose();
  });
}
