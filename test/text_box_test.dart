// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTextBox: words that can be selected and copied and never changed.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(String words, {double scale = 1}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 300,
        child: CloudyTextBox(words, semanticLabel: 'Unsent message'),
      ),
    ),
  ),
);

void main() {
  testWidgets('its words are selected and copied with a finger, cannot be '
      'typed over, and stay selected when more arrive', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(_app('Rename the file'));
    final at = tester.getTopLeft(find.byType(EditableText));
    await tester.longPressAt(at + const Offset(20, 10));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app('Rename the file as well'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'Rename');
  });

  testWidgets('large text keeps every line whole up to its last one', (
    tester,
  ) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      await tester.pumpWidget(_app('one two three ' * 6, scale: scale));
      await tester.pumpAndSettle();
      final lines = tester.getSize(find.byType(EditableText)).height;
      final line = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable
          .preferredLineHeight;
      expect(lines / line, closeTo((lines / line).roundToDouble(), 0.01));
      expect(tester.takeException(), isNull);
    }
  });
}
