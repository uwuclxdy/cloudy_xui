// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySkeleton pins: the solid surface2 fill, r1 corners, and the exact
// width and height.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the skeleton is a surface2 block with r1 corners', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySkeleton(width: 200, height: 14)));
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySkeletonBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface2);
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
  });

  testWidgets('the skeleton holds its exact width and height', (tester) async {
    await tester.pumpWidget(_app(const CloudySkeleton(width: 200, height: 14)));
    final size = tester.getSize(find.byType(CloudySkeleton));
    expect(size.width, 200);
    expect(size.height, 14);
  });
}
