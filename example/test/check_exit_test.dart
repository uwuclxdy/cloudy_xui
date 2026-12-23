// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The bars and glass checks only count their back presses, and a desktop has
// no system back or edge swipe: opened from the gallery, each leaves on
// Escape, while its own back still only counts, whatever holds focus on the
// route, and the key's focus target adds no node a screen reader meets.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(WidgetTester tester, String id) async {
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
  await tester.scrollUntilVisible(_entry(id), 200);
  await tester.tap(_entry(id));
  await _settle(tester);
  expect(_entry(id), findsNothing, reason: 'the $id check is open');
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

  testWidgets('Escape leaves the bars check for home', variant: desktop, (
    tester,
  ) async {
    await _open(tester, 'bars');
    // The check's own back only counts.
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settle(tester);
    expect(find.byType(CloudyTopBar), findsOneWidget);
    expect(_entry('bars'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(_entry('bars'), findsOneWidget);
  });

  testWidgets('Escape leaves the glass check for home', variant: desktop, (
    tester,
  ) async {
    await _open(tester, 'check');
    // The check's back capsule only counts.
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settle(tester);
    expect(find.text('1'), findsOneWidget);
    expect(_entry('check'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(_entry('check'), findsOneWidget);
  });

  for (final id in ['bars', 'check']) {
    testWidgets(
      'Escape still leaves the $id check once focus drops to the '
      'route',
      variant: desktop,
      (tester) async {
        await _open(tester, id);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pump();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _settle(tester);
        expect(_entry(id), findsOneWidget);
      },
    );

    testWidgets(
      'the $id check opened from the gallery adds no screen-sized '
      'focusable node',
      variant: desktop,
      (tester) async {
        await _open(tester, id);
        final view = tester.view.physicalSize / tester.view.devicePixelRatio;
        final big = <String>[];
        for (final node in tester.semantics.simulatedAccessibilityTraversal()) {
          final data = node.getSemanticsData();
          final size = node.rect.size;
          if (data.flagsCollection.isFocused != Tristate.none &&
              size.width >= view.width &&
              size.height >= view.height) {
            big.add('${node.id} "${data.label}"');
          }
        }
        expect(big, isEmpty);
      },
    );
  }
}
