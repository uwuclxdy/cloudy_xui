// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native button keeps the drawn one's keyboard reach (a
// control goes native only once the keyboard reaches it as it reaches ours):
// Enter and Space press it once, and each button is one Tab stop, its
// platform view's own focus node none.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() async {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    await CloudyGlassSupport.debugReset();
  });

  for (final (name, key) in [
    ('Enter', LogicalKeyboardKey.enter),
    ('Space', LogicalKeyboardKey.space),
  ]) {
    testWidgets('$name presses the focused native button once', (tester) async {
      GlassNative(tester).install();
      var pressed = 0;
      await tester.pumpWidget(
        _app(
          CloudyButton(
            label: 'Save',
            autofocus: true,
            onPressed: () => pressed++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(pressed, 1);
    }, variant: _iOS);
  }

  testWidgets('each native button is one Tab stop', (tester) async {
    GlassNative(tester).install();
    final first = FocusNode(debugLabel: 'first');
    final second = FocusNode(debugLabel: 'second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(label: 'Save', focusNode: first, onPressed: () {}),
            CloudyButton(label: 'Cancel', focusNode: second, onPressed: () {}),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsNWidgets(2));
    final stops = <String?>[];
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      stops.add(FocusManager.instance.primaryFocus?.debugLabel);
    }
    expect(stops, ['first', 'second', 'first', 'second']);
  }, variant: _iOS);
}
