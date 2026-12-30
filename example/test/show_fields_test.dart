// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pages of the text fields, for whoever reads large text on a small phone,
// and the way through them: what is wrong is said, and a draft lives through
// the box closing over it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_fields.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _address = 'my-desktop.home-net.example.net:8443';

Future<void> _open(
  WidgetTester tester,
  Widget page, {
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
      builder: (context, theme) => MaterialApp(theme: theme, home: page),
    ),
  );
  await tester.pumpAndSettle();
}

/// The texts whose box is lower than their lines: words cut in half.
List<String> _cut(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byWidgetPredicate((widget) => widget is RichText),
  ))
    if (text.size.height + 0.5 < text.getMinIntrinsicHeight(text.size.width))
      text.text.toPlainText(),
];

void main() {
  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('at $scale on ${size.width} no page overflows or cuts a line, '
        'with everything wrong that can be', (tester) async {
      await _open(tester, const ShowFields(), size: size, scale: scale);
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Enter all 8 characters.'), findsOneWidget);
      expect(_cut(tester), isEmpty);

      await _open(
        tester,
        const NotesPage(address: _address),
        size: size,
        scale: scale,
      );
      expect(_cut(tester), isEmpty);

      await _open(
        tester,
        const NotePage(note: 'Return the drill'),
        size: size,
        scale: scale,
      );
      await tester.enterText(find.byType(EditableText).first, '');
      await tester.pumpAndSettle();
      expect(find.text('Enter a title.'), findsOneWidget);
      expect(_cut(tester), isEmpty);

      await _open(
        tester,
        const ComputerPage(address: _address),
        size: size,
        scale: scale,
      );
      await tester.enterText(find.byType(EditableText).at(1), '101');
      await tester.pumpAndSettle();
      expect(find.text('Enter a percentage from 0 to 100.'), findsOneWidget);
      expect(_cut(tester), isEmpty);
    });
  }

  testWidgets('a draft closes to its first line and opens again whole', (
    tester,
  ) async {
    await _open(tester, const NotesPage(address: _address));
    final field = find.byType(EditableText).last;
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'one\ntwo\nthree');
    await tester.pumpAndSettle();
    final open = tester.getSize(field).height;
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, open / 3);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, open);
    expect(find.text('one\ntwo\nthree'), findsOneWidget);
  });

  testWidgets('a tap on the note of Stop at, in percent writes in its field', (
    tester,
  ) async {
    await _open(tester, const ComputerPage(address: _address));
    final limit = find.byType(EditableText).at(1);
    await tester.enterText(limit, '101');
    await tester.pumpAndSettle();
    final note = find.text('Enter a percentage from 0 to 100.');
    expect(note, findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(note));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(limit).focusNode.hasFocus, isTrue);
  });
}
