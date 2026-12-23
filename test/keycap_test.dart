// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyKeycap pins: 11px mono 500 in text3, surface1 fill, a 1px line edge
// with a 2px bottom edge, r1, and the 2/6 padding.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the keycap label is 11px mono 500 in text3', (tester) async {
    await tester.pumpWidget(_app(const CloudyKeycap(label: '⌘')));
    final text = tester.widget<Text>(find.text('⌘'));
    expect(text.style!.fontSize, CloudyType.kbd.fontSize);
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.fontWeight, CloudyType.w500);
    expect(text.style!.color, cloudyMocha.text3);
  });

  testWidgets('the keycap draws a 1px line edge with a 2px bottom', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyKeycap(label: '⌘')));
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyKeycapBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface1);
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
    final border = deco.border! as Border;
    expect(border.top.width, 1);
    expect(border.top.color, cloudyMocha.line);
    expect(border.bottom.width, 2);
    expect(border.bottom.color, cloudyMocha.line);
    expect(
      container.padding,
      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    );
  });
}
