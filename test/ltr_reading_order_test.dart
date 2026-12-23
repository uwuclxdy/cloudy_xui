// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every site that orders its row by the ambient text direction (and the plain
// callouts around them) reads under left-to-right text exactly as it did
// before those sites gained a direction node: the same stops in the same
// order, each merged label whole. The expectations are `e2ba62a`'s own
// traversal of the same scenes (`test/fixtures/ltr_reading_order.json`).
import 'dart:convert';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/rtl.dart';
import 'helpers/rtl_scenes.dart';

final Map<String, Object?> _captured =
    (jsonDecode(File('test/fixtures/ltr_reading_order.json').readAsStringSync())
            as Map<String, Object?>)['scenes']!
        as Map<String, Object?>;

List<String> _expected(String scene) => [
  for (final label in _captured[scene]! as List<Object?>) label! as String,
];

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  test('the fixture holds one row per scene and no other', () {
    expect(_captured.keys.toSet(), {
      ...readingOrderScenes.keys,
      ...nativeReadingOrderScenes.keys,
    });
  });

  for (final MapEntry(key: name, value: build) in readingOrderScenes.entries) {
    testWidgets('$name reads under ltr as before', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        rtlSubtree(
          build(),
          platform: TargetPlatform.macOS,
          direction: TextDirection.ltr,
        ),
      );
      await tester.pumpAndSettle();
      expect(readOrder(tester), _expected(name));
      handle.dispose();
    });
  }

  for (final MapEntry(key: name, value: build)
      in nativeReadingOrderScenes.entries) {
    testWidgets('$name reads under ltr as before', (tester) async {
      final handle = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.runAsync(
        () => cloudyBarGlyphs([
          CloudyIcons.chevronLeft,
          CloudyIcons.chevronRight,
        ]),
      );
      await tester.pumpWidget(
        rtlSubtree(build(), direction: TextDirection.ltr),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsWidgets);
      expect(readOrder(tester), _expected(name));
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
