// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pages of the typing box on a small phone with large text, and the ways
// through them: a session started from under the list, a message the computer
// refuses, words spoken into the box.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_typing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double scale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    CloudyThemeBuilder(
      brightness: Brightness.dark,
      builder: (context, theme) => MaterialApp(
        theme: theme,
        builder: (context, page) =>
            CloudyToastStack(child: CloudyFlight(child: page!)),
        home: const StartPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A page that is never still (something turns or listens) for [time].
Future<void> _wait(WidgetTester tester, int time) async {
  for (var i = 0; i < time; i += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$label(,|\$)')).last);
  await _wait(tester, 700);
}

void main() {
  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('at $scale on ${size.width} nothing overflows', (tester) async {
      await _open(tester, size: size, scale: scale);
      await tester.tap(find.byType(EditableText));
      // No keyboard comes here, which the box waits for first.
      await _wait(tester, 3000);
      await _press(tester, 'Account');
      await _press(tester, 'private');
      expect(tester.takeException(), isNull);
      FocusManager.instance.primaryFocus?.unfocus();
      await _press(tester, 'Fix the login loop, web-shop');
      for (var i = 0; i < 3; i++) {
        await _press(tester, 'Attach');
        await _press(tester, 'Files');
      }
      await _wait(tester, 1500);
      await tester.enterText(find.byType(EditableText).last, 'Look at these');
      await _press(tester, 'Opus');
      await _press(tester, 'Haiku');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'the line about files goes once the box or the account moves on',
    (tester) async {
      const line = 'Files can be added once the session runs.';
      await _open(tester);
      await tester.tap(find.byType(EditableText));
      await _wait(tester, 3000);
      await _press(tester, 'Attach');
      expect(find.text(line), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await _wait(tester, 700);
      expect(find.text(line), findsNothing);
      await tester.tap(find.byType(EditableText));
      await _wait(tester, 3000);
      await _press(tester, 'Attach');
      expect(find.text(line), findsOneWidget);
      await _press(tester, 'Account');
      await _press(tester, 'private');
      expect(find.text(line), findsNothing);
      expect(find.text('private has 9% left until 18:00.'), findsOneWidget);
    },
  );

  testWidgets('a session starts with the words from under the list', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(find.byType(EditableText), 'Clean the old logs');
    await _wait(tester, 300);
    await _press(tester, 'Send');
    expect(find.text('Clean the old logs'), findsNWidgets(2));
    await _wait(tester, 5000);
    expect(find.text('Found it. The old logs are gone.'), findsOneWidget);
    await _press(tester, 'Back');
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Clean the old logs'), findsNothing);
  });

  testWidgets(
    'what a busy computer refuses is back in the box, files and all',
    (tester) async {
      await _open(tester);
      await _press(tester, 'Fix the login loop, web-shop');
      await _press(tester, 'The computer');
      await _press(tester, 'The computer is busy');
      await tester.tapAt(const Offset(40, 400));
      await _wait(tester, 700);
      await _press(tester, 'Attach');
      await _press(tester, 'Photos');
      await _wait(tester, 1500);
      await tester.enterText(find.byType(EditableText).last, 'Look at this');
      await _press(tester, 'Send');
      expect(find.text('Not sent. desktop is busy.'), findsNothing);
      await _wait(tester, 1500);
      expect(find.text('Not sent. desktop is busy.'), findsOneWidget);
      expect(find.text('Look at this'), findsOneWidget);
      expect(find.byType(CloudyAttachmentTile), findsOneWidget);
    },
  );

  testWidgets('spoken words stand in the box once they are checked', (
    tester,
  ) async {
    await _open(tester);
    await _press(tester, 'Fix the login loop, web-shop');
    // The first time the phone has no voice model: it listens once one is there.
    await _press(tester, 'Speak');
    await _press(tester, 'Download Small');
    await _wait(tester, 6000);
    await _press(tester, 'Done');
    await _wait(tester, 1500);
    final words = tester
        .widget<EditableText>(find.byType(EditableText).last)
        .controller
        .text;
    expect(words, startsWith('Okay'));
    expect(words, endsWith('.'));
    await tester.pumpWidget(const SizedBox());
  });
}
