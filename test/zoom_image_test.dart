// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyZoomImage pins: the clipped box and the 1.02 scale on a fine pointer's
// hover.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

const _child = SizedBox(
  width: 160,
  height: 100,
  child: ColoredBox(color: Color(0xFF363847)),
);

void main() {
  testWidgets('the image is clipped and rests at 1x', (tester) async {
    await tester.pumpWidget(_app(const CloudyZoomImage(child: _child)));
    expect(find.byType(ClipRect), findsOneWidget);
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(CloudyZoomImage),
        matching: find.byType(Transform),
      ),
    );
    expect(transform.transform.storage[0], closeTo(1.0, 0.001));
  });

  testWidgets('a fine pointer hover scales the image to 1.02', (tester) async {
    await tester.pumpWidget(_app(const CloudyZoomImage(child: _child)));
    final center = tester.getCenter(find.byType(CloudyZoomImage));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(CloudyZoomImage),
        matching: find.byType(Transform),
      ),
    );
    expect(transform.transform.storage[0], closeTo(1.02, 0.001));
    expect(transform.transform.storage[5], closeTo(1.02, 0.001));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('android: the lean rides the default spring', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Center(child: CloudyZoomImage(child: _child)),
      ),
    );
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyZoomImage)));
    await tester.pump();
    var elapsed = Duration.zero;
    for (final step in const [45, 45, 90, 90]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final transform = tester.widget<Transform>(
        find.descendant(
          of: find.byType(CloudyZoomImage),
          matching: find.byType(Transform),
        ),
      );
      expect(
        transform.transform.storage[0],
        closeTo(springLerp(m3Default, 1, 1.02, elapsed), 1e-9),
        reason: 'at ${elapsed.inMilliseconds}ms',
      );
    }
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });
}
