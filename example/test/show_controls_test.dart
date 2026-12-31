// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls' page holds what it says at every size, and a walk through it
// does what each control says.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_controls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double scale = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    CloudyThemeBuilder(
      brightness: Brightness.dark,
      builder: (context, theme) =>
          MaterialApp(theme: theme, home: const ShowControls()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final (size, scale) in const [
    (Size(360, 740), 1.3),
    (Size(393, 852), 2.0),
  ]) {
    testWidgets('nothing overflows at $scale on ${size.width.round()}', (
      tester,
    ) async {
      await _pump(tester, size: size, scale: scale);
      for (var i = 0; i < 6; i++) {
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a backup starts, runs and stops, says why it cannot start, and '
      'a question is answered until it is stopped', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Back up now'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Copying to desktop').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Connect to desktop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back up now'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('desktop is offline.'), findsOneWidget);
    expect(find.text('Back up now'), findsOneWidget);

    await tester.enterText(find.byType(CloudyInput), 'How many are of cats?');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('Send'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Stop'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Send'), findsOneWidget);
  });

  testWidgets('the reason under the button goes once it no longer holds', (
    tester,
  ) async {
    double shown(String words) {
      final found = find.text(words);
      if (found.evaluate().isEmpty) return 0;
      final op = find.ancestor(of: found.first, matching: find.byType(Opacity));
      if (op.evaluate().isEmpty) return 1;
      return tester.widget<Opacity>(op.first).opacity;
    }

    await _pump(tester);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Screenshots'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    expect(shown('Pick a folder first.'), 1);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    expect(shown('Pick a folder first.'), 0);
    await tester.tap(find.text('Back up now'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(shown('Pick a folder first.'), 0);
  });
}
