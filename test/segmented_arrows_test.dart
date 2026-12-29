// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySegmented's keyboard model, on the drawn path and on Apple's: the
// control is one Tab stop (the selected segment), the arrows select and move
// focus together and wrap at the ends, Home and End take the ends, and
// ArrowRight always goes to the segment drawn on the right, under
// right-to-left text too (ArrowLeft the one drawn on the left). ArrowDown and
// ArrowUp step by index, as the web's radio pattern does. A held arrow's
// repeats keep moving, as the browser's repeated keydown does.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _segments = ['Day', 'Week', 'Month'];

/// The harness: a button before and after the control, the selection held
/// by the app and taken on every pick.
class _Harness {
  /// Constructs the harness.
  // ignore: unnecessary_type_name_in_constructor
  _Harness({required this.native, required this.direction});

  final bool native;
  final TextDirection direction;
  final picks = <int>[];
  int selected = 1;

  Widget build() => MaterialApp(
    theme: buildCloudyTheme(),
    home: Directionality(
      textDirection: direction,
      child: Center(
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                key: const ValueKey('before'),
                onPressed: () {},
                child: const Text('before'),
              ),
              CloudySegmented(
                segments: _segments,
                selectedIndex: selected,
                onSelected: (i) => setState(() {
                  picks.add(i);
                  selected = i;
                }),
              ),
              TextButton(
                key: const ValueKey('after'),
                onPressed: () {},
                child: const Text('after'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// Segment [i]'s box, in index order on either path.
  Finder segment(int i) => native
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
}

Future<_Harness> _mount(
  WidgetTester tester, {
  required bool native,
  TextDirection direction = TextDirection.ltr,
}) async {
  if (native) GlassNative(tester).install();
  final h = _Harness(native: native, direction: direction);
  await tester.pumpWidget(h.build());
  await tester.pumpAndSettle();
  if (native) expect(find.byType(UiKitView), findsOneWidget);
  return h;
}

Rect _focusRect() => FocusManager.instance.primaryFocus!.rect;

/// Focuses the selected segment through Tab from the button before the
/// control.
Future<void> _tabIn(WidgetTester tester) async {
  Focus.of(tester.element(find.text('before'))).requestFocus();
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

/// Sends [key] and checks the pick and that focus sits on the picked segment.
Future<void> _press(
  WidgetTester tester,
  _Harness h,
  LogicalKeyboardKey key,
  int expected,
) async {
  final before = h.picks.length;
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
  expect(h.picks.length, before + 1, reason: '$key picks once');
  expect(h.picks.last, expected, reason: '$key picks segment $expected');
  expect(
    _focusRect(),
    tester.getRect(h.segment(expected)),
    reason: '$key moves focus onto segment $expected',
  );
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final native in [false, true]) {
    final path = native ? "Apple's" : 'drawn';
    final variant = native
        ? TargetPlatformVariant.only(TargetPlatform.iOS)
        : TargetPlatformVariant.only(TargetPlatform.android);

    testWidgets('$path: the control is one Tab stop, the selected segment', (
      tester,
    ) async {
      final h = await _mount(tester, native: native);
      await _tabIn(tester);
      expect(_focusRect(), tester.getRect(h.segment(1)));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        _focusRect(),
        Focus.of(tester.element(find.text('after'))).rect,
        reason: 'Tab leaves the control from the selected segment',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(
        _focusRect(),
        tester.getRect(h.segment(1)),
        reason: 'Shift+Tab comes back to the selected segment',
      );
      expect(h.picks, isEmpty, reason: 'Tab picks nothing');
    }, variant: variant);

    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      final dir = rtl ? 'RTL' : 'LTR';

      testWidgets(
        '$path $dir: ArrowRight picks the segment drawn right, ArrowLeft '
        'the one drawn left, each wrapping',
        (tester) async {
          final h = await _mount(tester, native: native, direction: direction);
          await _tabIn(tester);
          // Index order runs right to left under RTL.
          final right = rtl ? 0 : 2;
          final left = rtl ? 2 : 0;
          final from = _focusRect();
          await _press(tester, h, LogicalKeyboardKey.arrowRight, right);
          expect(
            _focusRect().center.dx,
            greaterThan(from.center.dx),
            reason: 'ArrowRight lands on the segment drawn right',
          );
          // At the right end, ArrowRight wraps to the left end.
          await _press(tester, h, LogicalKeyboardKey.arrowRight, left);
          expect(
            _focusRect().center.dx,
            lessThan(from.center.dx),
            reason: 'the wrap lands on the segment drawn leftmost',
          );
          // At the left end, ArrowLeft wraps to the right end.
          await _press(tester, h, LogicalKeyboardKey.arrowLeft, right);
          await _press(tester, h, LogicalKeyboardKey.arrowLeft, 1);
          expect(_focusRect(), from);
        },
        variant: variant,
      );

      testWidgets('$path $dir: Home and End take the first and last segment, '
          'ArrowDown and ArrowUp step by index and wrap', (tester) async {
        final h = await _mount(tester, native: native, direction: direction);
        await _tabIn(tester);
        await _press(tester, h, LogicalKeyboardKey.end, 2);
        await _press(tester, h, LogicalKeyboardKey.home, 0);
        await _press(tester, h, LogicalKeyboardKey.arrowUp, 2);
        await _press(tester, h, LogicalKeyboardKey.arrowDown, 0);
        await _press(tester, h, LogicalKeyboardKey.arrowDown, 1);
      }, variant: variant);
    }

    testWidgets("$path: a held arrow's repeats keep moving", (tester) async {
      final h = await _mount(tester, native: native);
      await _tabIn(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(h.picks, [2, 0, 1]);
      expect(_focusRect(), tester.getRect(h.segment(1)));
    }, variant: variant);

    testWidgets(
      '$path: an arrow with Alt, Control or Meta held picks nothing and '
      'passes up',
      (tester) async {
        final h = await _mount(tester, native: native);
        await _tabIn(tester);
        final from = _focusRect();
        for (final modifier in [
          LogicalKeyboardKey.altLeft,
          LogicalKeyboardKey.controlLeft,
          LogicalKeyboardKey.metaLeft,
        ]) {
          await tester.sendKeyDownEvent(modifier);
          final handled = await tester.sendKeyEvent(
            LogicalKeyboardKey.arrowRight,
          );
          await tester.sendKeyUpEvent(modifier);
          await tester.pumpAndSettle();
          expect(handled, isFalse, reason: '$modifier+ArrowRight passes up');
        }
        expect(h.picks, isEmpty);
        expect(_focusRect(), from);
      },
      variant: variant,
    );
  }
}
