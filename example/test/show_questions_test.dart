// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The chats that ask hold what they say at large text and on a narrow phone,
// through every ask and every answer to one.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_questions.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 130; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Every paragraph in sight is as tall as its text, so no line is cut in half.
void _expectWhole(WidgetTester tester) {
  for (final element in find.byType(RichText).hitTestable().evaluate()) {
    final text = element.renderObject! as RenderParagraph;
    expect(
      text.size.height + 0.5,
      greaterThanOrEqualTo(
        text.getMaxIntrinsicHeight(text.constraints.maxWidth),
      ),
      reason: text.text.toPlainText(),
    );
  }
}

void main() {
  setUpAll(() async {
    for (final (family, file) in [
      ('packages/cloudy_xui/Onest', 'Onest-wght.ttf'),
      ('packages/cloudy_xui/JetBrainsMono', 'JetBrainsMono-wght.ttf'),
    ]) {
      final font = rootBundle.load('packages/cloudy_xui/fonts/$file');
      await (FontLoader(family)..addFont(font)).load();
    }
  });

  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('every ask at $scale on ${size.width.round()}', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 36, bottom: 16);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final friends in [false, true]) {
        final asks = friends ? friendAsks : agentAsks;
        for (var i = 0; i < asks.length; i++) {
          await tester.pumpWidget(
            CloudyThemeBuilder(
              brightness: Brightness.dark,
              builder: (context, theme) => MaterialApp(
                key: ValueKey((friends, i)),
                theme: theme,
                home: ShowQuestions(friends: friends, first: i),
              ),
            ),
          );
          await _run(tester);
          _expectWhole(tester);
          final list = find.byType(Scrollable).first;
          await tester.drag(list, const Offset(0, -500));
          await _run(tester);
          _expectWhole(tester);
          for (final word in ['Deny', 'Skip', 'Friday']) {
            final button = find.text(word).hitTestable();
            if (button.evaluate().isEmpty) continue;
            await tester.tap(button.first);
            await _run(tester);
            _expectWhole(tester);
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
