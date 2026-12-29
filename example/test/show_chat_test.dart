// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The two chats hold what they say with large text and on a narrow phone, with
// their steps open and an answer on its way.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_chat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A running mark never settles, so every wait has an end.
Future<void> _run(WidgetTester tester, [int frames = 60]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  for (final (size, scale) in const [
    (Size(393, 852), 2.0),
    (Size(360, 740), 1.3),
  ]) {
    testWidgets('nothing overflows at $scale on ${size.width.round()}', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 36, bottom: 16);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        CloudyThemeBuilder(
          brightness: Brightness.dark,
          builder: (context, theme) =>
              MaterialApp(theme: theme, home: const ShowChat()),
        ),
      );
      await _run(tester);
      for (final name in ['Fix the login loop', 'Cabin weekend']) {
        await tester.tap(find.text(name).last);
        await _run(tester);
        for (final steps in find.byType(CloudySteps).evaluate().toList()) {
          if (!steps.mounted) continue;
          await tester.tapAt(
            tester.getTopLeft(find.byWidget(steps.widget)) +
                const Offset(120, 24),
          );
          await _run(tester, 30);
        }
        await tester.enterText(find.byType(TextField), 'Go on');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await _run(tester, 700);
        expect(tester.takeException(), isNull);
        // A tap may have opened the sheet of a long run over the chat.
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .popUntil((route) => route.isFirst);
        await _run(tester);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
