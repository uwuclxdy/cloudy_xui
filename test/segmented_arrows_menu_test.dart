// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySegmented's keyboard model where it meets other controls: a pick by
// pointer moves focus to the picked segment once the keyboard is in the
// control, so the next arrow steps from the pill, and leaves focus alone
// otherwise; every handled key with Alt, Control or Meta held passes up, Shift
// steps; a held ArrowDown keeps stepping.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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
  int selected = 1;

  Widget build() => MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(
      child: StatefulBuilder(
        builder: (context, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: () {}, child: const Text('before')),
            CloudySegmented(
              segments: _segments,
              selectedIndex: selected,
              onSelected: (i) => setState(() {
                picks.add(i);
                selected = i;
              }),
            ),
          ],
        ),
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

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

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
