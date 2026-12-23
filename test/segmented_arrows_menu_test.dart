// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySegmented's keyboard model where it meets other controls: under a
// CloudyMenu anchor the menu keeps the keys its anchor takes (ArrowDown and
// ArrowUp always, Home and End while open); a pick by pointer moves focus to
// the picked segment once the keyboard is in the control, so the next arrow
// steps from the pill, and leaves focus alone otherwise; every handled key
// with Alt, Control or Meta held passes up, Shift steps; a held ArrowDown
// keeps stepping.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';
const _segments = ['Day', 'Week', 'Month'];

final _android = TargetPlatformVariant.only(TargetPlatform.android);
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// A button before the control, the control, and the app's selection.
class _Page {
  final picks = <int>[];
  final opens = <bool>[];
  int selected = 1;
  bool open = false;

  Widget build({bool menu = false}) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(
      child: StatefulBuilder(
        builder: (context, setState) {
          final control = CloudySegmented(
            segments: _segments,
            selectedIndex: selected,
            onSelected: (i) => setState(() {
              picks.add(i);
              selected = i;
            }),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(onPressed: () {}, child: const Text('before')),
              if (menu)
                CloudyMenu(
                  open: open,
                  onOpenChanged: (value) => setState(() {
                    opens.add(value);
                    open = value;
                  }),
                  anchor: control,
                  items: [
                    CloudyMenuItem(label: 'Rename', onPressed: () {}),
                    CloudyMenuItem(label: 'Delete', onPressed: () {}),
                  ],
                )
              else
                control,
            ],
          );
        },
      ),
    ),
  );
}

Rect _focusRect() => FocusManager.instance.primaryFocus!.rect;

Future<void> _tabIn(WidgetTester tester) async {
  Focus.of(tester.element(find.text('before'))).requestFocus();
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

/// Segment [i]'s box on either path, in index order.
Finder _segment(int i, {required bool native}) => native
    ? find
          .descendant(
            of: find.descendant(
              of: find.byType(CloudySegmented),
              matching: find.byType(Row),
            ),
            matching: find.byType(Expanded),
          )
          .at(i)
    : find.byType(CloudyPress).at(i);

bool _rowFocused(WidgetTester tester, String label) =>
    Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'under a menu anchor ArrowDown opens the menu into its first row and '
    'picks no segment',
    (tester) async {
      final page = _Page();
      await tester.pumpWidget(page.build(menu: true));
      await tester.pumpAndSettle();
      await _tabIn(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(page.opens, [true]);
      expect(page.picks, isEmpty);
      expect(_rowFocused(tester, 'Rename'), isTrue);
    },
    variant: _android,
  );

  testWidgets(
    'under an open menu anchor ArrowUp, Home and End go to the rows; under a '
    'closed one Home and End pick segments and ArrowRight still picks',
    (tester) async {
      final page = _Page()..open = true;
      await tester.pumpWidget(page.build(menu: true));
      await tester.pumpAndSettle();
      for (final (key, row) in [
        (LogicalKeyboardKey.arrowUp, 'Delete'),
        (LogicalKeyboardKey.home, 'Rename'),
        (LogicalKeyboardKey.end, 'Delete'),
      ]) {
        await _tabIn(tester);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(_rowFocused(tester, row), isTrue, reason: '$key into $row');
      }
      expect(page.picks, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(page.open, isFalse);
      await _tabIn(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(page.picks, [0, 1, 2]);
    },
    variant: _android,
  );

  testWidgets(
    'nested menus: with the outer menu open and the inner one closed, Home '
    "and End go to the outer menu's rows",
    (tester) async {
      final picks = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: () {}, child: const Text('before')),
                CloudyMenu(
                  open: true,
                  onOpenChanged: (_) {},
                  items: [CloudyMenuItem(label: 'Outer', onPressed: () {})],
                  anchor: CloudyMenu(
                    open: false,
                    onOpenChanged: (_) {},
                    items: [CloudyMenuItem(label: 'Inner', onPressed: () {})],
                    anchor: CloudySegmented(
                      segments: _segments,
                      selectedIndex: 1,
                      onSelected: picks.add,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final key in [LogicalKeyboardKey.home, LogicalKeyboardKey.end]) {
        await _tabIn(tester);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(_rowFocused(tester, 'Outer'), isTrue, reason: '$key');
      }
      expect(picks, isEmpty);
    },
    variant: _android,
  );

  for (final native in [false, true]) {
    final path = native ? "Apple's" : 'drawn';

    testWidgets(
      '$path: a pointer pick moves focus to the picked segment once the '
      'keyboard is in the control, and the next arrow steps from it',
      (tester) async {
        final glass = native ? (GlassNative(tester)..install()) : null;
        final page = _Page();
        await tester.pumpWidget(page.build());
        await tester.pumpAndSettle();
        await _tabIn(tester);
        if (native) {
          await glass!.barEvent(_control, 'changed', {'value': 2});
        } else {
          await tester.tap(_segment(2, native: false));
        }
        await tester.pumpAndSettle();
        expect(page.picks, [2]);
        expect(_focusRect(), tester.getRect(_segment(2, native: native)));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(page.picks, [2, 0], reason: 'ArrowRight wraps from Month');
      },
      variant: native ? _iOS : _android,
    );

    testWidgets(
      '$path: a pointer pick with focus outside the control leaves focus '
      'where it is',
      (tester) async {
        final glass = native ? (GlassNative(tester)..install()) : null;
        final page = _Page();
        await tester.pumpWidget(page.build());
        await tester.pumpAndSettle();
        final before = Focus.of(tester.element(find.text('before')))
          ..requestFocus();
        await tester.pump();
        if (native) {
          await glass!.barEvent(_control, 'changed', {'value': 2});
        } else {
          await tester.tap(_segment(2, native: false));
        }
        await tester.pumpAndSettle();
        expect(page.picks, [2]);
        expect(before.hasPrimaryFocus, isTrue);
      },
      variant: native ? _iOS : _android,
    );

    testWidgets(
      '$path: every handled key with Alt, Control or Meta held passes up; '
      'Shift+ArrowRight steps; a held ArrowDown keeps stepping',
      (tester) async {
        if (native) GlassNative(tester).install();
        final page = _Page();
        await tester.pumpWidget(page.build());
        await tester.pumpAndSettle();
        await _tabIn(tester);
        for (final modifier in [
          LogicalKeyboardKey.altLeft,
          LogicalKeyboardKey.controlLeft,
          LogicalKeyboardKey.metaLeft,
        ]) {
          for (final key in [
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.home,
            LogicalKeyboardKey.end,
          ]) {
            await tester.sendKeyDownEvent(modifier);
            final handled = await tester.sendKeyEvent(key);
            await tester.sendKeyUpEvent(modifier);
            await tester.pump();
            expect(handled, isFalse, reason: '$modifier+$key passes up');
          }
        }
        expect(page.picks, isEmpty);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(page.picks, [2], reason: 'Shift+ArrowRight steps');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(page.picks, [2, 0, 1, 2]);
      },
      variant: native ? _iOS : _android,
    );
  }
}
