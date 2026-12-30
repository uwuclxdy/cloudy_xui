// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Android's handle under a lone caret: a tap that begins to write brings none,
// and whoever places the caret or selects by hand still has them.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The handles in sight.
int _handles(WidgetTester tester) => find
    .byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          '${w.painter.runtimeType}'.contains('SelectionHandle'),
    )
    .evaluate()
    .length;

void main() {
  testWidgets('a tap into a draft shows no handle, one that moves the caret or '
      'a finger that stays does, and typing takes it away', (tester) async {
    final text = TextEditingController(text: 'hello there');
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: Center(
            child: CloudyInput(
              controller: text,
              focusNode: focus,
              semanticLabel: 'Draft',
              variant: CloudyInputVariant.multiline,
            ),
          ),
        ),
      ),
    );
    final field = tester.getRect(find.byType(EditableText));
    // Past a double tap, which would select a word.
    Future<void> tap(Offset at) async {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tap(field.centerLeft + const Offset(40, 0));
    expect(focus.hasFocus, isTrue);
    expect(_handles(tester), 0, reason: 'a tap that begins to write');

    await tap(field.centerLeft + const Offset(2, 0));
    expect(_handles(tester), 1, reason: 'a tap that moves the caret');

    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Hhello there',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(_handles(tester), 0, reason: 'typing');

    await tester.longPressAt(field.centerLeft + const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 600));
    expect(text.selection.isCollapsed, isFalse);
    expect(_handles(tester), 2, reason: 'a word held');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
