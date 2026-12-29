// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Rows and tabs an app adds or takes out while a person uses the others.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);

void main() {
  testWidgets('a row that goes takes no press on its way out, and the one '
      'under it keeps its words and the keyboard, there and back', (
    tester,
  ) async {
    late StateSetter set;
    var rows = ['a', 'b', 'c'];
    final pressed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudyGroup(
                'Computers',
                children: [
                  for (final id in rows)
                    if (id == 'c')
                      const CloudySettingRow(
                        key: ValueKey('c'),
                        label: 'Name',
                        control: CloudyInput(semanticLabel: 'Name'),
                      )
                    else
                      CloudyRow(
                        id,
                        key: ValueKey(id),
                        onPressed: () => pressed.add(id),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'attic');
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    final rest = tester.getTopLeft(find.byType(EditableText)).dy;
    for (final now in [
      ['a', 'c'],
      ['a', 'b', 'c'],
    ]) {
      final b = now.length == 2
          ? tester.getCenter(find.text('b'))
          : Offset.zero;
      final before = tester.getTopLeft(find.byType(EditableText)).dy;
      set(() => rows = now);
      await tester.pump();
      await tester.pump(_frame * 2);
      if (now.length == 2) {
        await tester.tapAt(b);
        expect(pressed, isEmpty);
      }
      final after = tester.getTopLeft(find.byType(EditableText)).dy;
      expect((after - before).abs(), inExclusiveRange(0, 40));
      await tester.pumpAndSettle();
      expect(
        tester.state<EditableTextState>(find.byType(EditableText)),
        same(field),
      );
      expect(field.textEditingValue.text, 'attic');
      expect(field.widget.focusNode.hasFocus, isTrue);
    }
    expect(tester.getTopLeft(find.byType(EditableText)).dy, rest);
    await tester.tap(find.text('b'));
    expect(pressed, ['b']);
  });

  testWidgets('a tab that goes takes no press on its way out, and the others '
      'answer with their own place', (tester) async {
    late StateSetter set;
    var tabs = ['One', 'Two', 'Three'];
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudyTabs(
                tabs: [for (final tab in tabs) CloudyTab(tab)],
                selectedIndex: 0,
                onSelected: picked.add,
              );
            },
          ),
        ),
      ),
    );
    set(() => tabs = ['One', 'Three']);
    await tester.pump();
    await tester.pump(_frame * 2);
    await tester.tap(find.text('Two'), warnIfMissed: false);
    expect(picked, isEmpty);
    await tester.tap(find.text('Three'));
    expect(picked, [1]);
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsNothing);
  });
}
