// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pages of rows, cards and menus hold what they say at large text and on a
// narrow phone, in every state a tap reaches.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_rows.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every paragraph in sight is as tall as its text, so no line is cut in half.
void _expectWhole(WidgetTester tester) {
  for (final element in find.byType(RichText).evaluate()) {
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
    (const Size(393, 852), 2.0),
    (const Size(360, 740), 1.3),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('at $scale on ${size.width.round()} wide every page holds and '
        'no line is cut', (tester) async {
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
              MaterialApp(theme: theme, home: const ShowRows()),
        ),
      );
      await tester.pumpAndSettle();
      _expectWhole(tester);

      Future<void> open(String card) async {
        await tester.scrollUntilVisible(
          find.text(card),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(card));
        await tester.pumpAndSettle();
        _expectWhole(tester);
      }

      Future<void> back() async {
        await tester.tap(find.bySemanticsLabel('Back').last);
        await tester.pumpAndSettle();
      }

      Future<void> press(Finder what) async {
        await tester.ensureVisible(what);
        await tester.pumpAndSettle();
        await tester.tap(what);
        await tester.pumpAndSettle();
        _expectWhole(tester);
      }

      await open('Backups');
      await press(find.text('The disk is full'));
      expect(find.textContaining('41 of 96 GB'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pumpAndSettle();
      _expectWhole(tester);
      await back();

      await open('Files');
      await press(find.text('Documents').first);
      await back();

      await open('Settings');
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -400));
        await tester.pumpAndSettle();
        _expectWhole(tester);
      }
      await press(find.text('Changes from this phone'));
      await back();
    });
  }
}
