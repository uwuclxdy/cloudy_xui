// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The content pages hold with large text on narrow phones, and the answer that
// writes itself gets to its end.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _open(
  WidgetTester tester,
  Widget page, {
  required Size screen,
  required double text,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = screen;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    CloudyThemeBuilder(
      brightness: Brightness.dark,
      builder: (context, theme) =>
          MaterialApp(key: ValueKey((screen, text)), theme: theme, home: page),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('every page holds at 1.3 on 360 by 740 and at 2.0 on 393 by '
      '852', (tester) async {
    for (final (screen, text) in [
      (const Size(360, 740), 1.3),
      (const Size(393, 852), 2.0),
    ]) {
      for (final page in const [
        ServerPage(),
        AnswerPage(whole: true),
        SharesPage(),
      ]) {
        await _open(tester, page, screen: screen, text: text);
        for (var i = 0; i < 6; i++) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -500),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$page, $text');
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('the answer writes itself to its end', (tester) async {
    await _open(
      tester,
      const AnswerPage(),
      screen: const Size(393, 3000),
      text: 1,
    );
    expect(find.textContaining('put it in.'), findsNothing);
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.textContaining('put it in.'), findsOneWidget);
    expect(find.text('8.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
