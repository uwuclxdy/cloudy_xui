// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Everything a person picks from, opened once at the text sizes people set: a
// line that does not fit fails the test by itself.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_choosing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (size, scale) in const [
    (Size(360, 740), 1.3),
    (Size(393, 852), 2.0),
  ]) {
    testWidgets('every panel fits ${size.width} wide at $scale text', (
      tester,
    ) async {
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
              MaterialApp(theme: theme, home: const ChoosingPage()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> open(Finder button, String shows) async {
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.text(shows), findsWidgets);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
      }

      await open(
        find.bySemanticsLabel('More for Standup, Monday'),
        'Copy the text',
      );
      await open(find.byType(CloudySelect<Order>), 'By name');
      await open(find.bySemanticsLabel('Add'), 'A folder');
      await open(find.bySemanticsLabel('Sound quality'), 'Balanced');
      await open(find.bySemanticsLabel('Space left'), '3.1 GB left');

      await tester.tap(find.text('Tags'));
      await tester.pumpAndSettle();
      for (final tag in ['Work', 'Shared with others', 'Field recordings']) {
        await tester.tap(find.text(tag).last);
        await tester.pumpAndSettle();
      }
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.text('Tags 3'), findsOneWidget);
    });
  }
}
