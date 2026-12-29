// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Where CloudySegmented's one Tab stop sits as the app changes the control,
// on the drawn path and on Apple's: it follows an app-driven selection and a
// new segment list, and a pick the app leaves untaken keeps focus where the
// key moved it, the next arrow stepping on from there.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

FocusNode _nodeOf(WidgetTester tester, Finder finder) =>
    Focus.of(tester.element(finder));

Widget _app({
  required List<String> segments,
  required int selected,
  required ValueChanged<int> onSelected,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Focus(
          child: SizedBox(key: ValueKey('before'), width: 10, height: 10),
        ),
        CloudySegmented(
          segments: segments,
          selectedIndex: selected,
          onSelected: onSelected,
        ),
        const Focus(
          child: SizedBox(key: ValueKey('after'), width: 10, height: 10),
        ),
      ],
    ),
  ),
);

/// The index of the focused segment, or null when focus is outside them.
/// Each path's segment holds its focus node above its label (drawn) or its
/// ring (Apple's, which draws no label in Flutter).
int? _focusedSegment(WidgetTester tester, {required bool native}) {
  final inside = native
      ? find.descendant(
          of: find.descendant(
            of: find.byType(CloudySegmented),
            matching: find.byType(Row),
          ),
          matching: find.byType(CustomPaint),
        )
      : find.descendant(
          of: find.byType(CloudyPress),
          matching: find.byType(Text),
        );
  final node = FocusManager.instance.primaryFocus;
  final count = tester.elementList(inside).length;
  for (var i = 0; i < count; i++) {
    if (_nodeOf(tester, inside.at(i)) == node) return i;
  }
  return null;
}

Future<void> _tabInFromBefore(WidgetTester tester) async {
  _nodeOf(tester, find.byKey(const ValueKey('before'))).requestFocus();
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final native in [false, true]) {
    final path = native ? "Apple's" : 'drawn';
    final variant = native
        ? TargetPlatformVariant.only(TargetPlatform.iOS)
        : TargetPlatformVariant.only(TargetPlatform.android);

    testWidgets(
      '$path: the Tab stop follows an app-driven selection and a new segment '
      'list',
      (tester) async {
        if (native) GlassNative(tester).install();
        const three = ['Day', 'Week', 'Month'];
        const four = ['Day', 'Week', 'Month', 'Year'];
        await tester.pumpWidget(
          _app(segments: three, selected: 0, onSelected: (_) {}),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          _app(segments: three, selected: 2, onSelected: (_) {}),
        );
        await tester.pumpAndSettle();
        await _tabInFromBefore(tester);
        expect(_focusedSegment(tester, native: native), 2);

        await tester.pumpWidget(
          _app(segments: four, selected: 3, onSelected: (_) {}),
        );
        await tester.pumpAndSettle();
        await _tabInFromBefore(tester);
        expect(_focusedSegment(tester, native: native), 3);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus,
          _nodeOf(tester, find.byKey(const ValueKey('after'))),
          reason: 'Tab leaves the control from the selected segment',
        );
      },
      variant: variant,
    );

    testWidgets(
      '$path: a pick the app leaves untaken keeps focus where the arrow moved '
      'it; the next arrow steps on from there, and Tab leaves from there',
      (tester) async {
        if (native) GlassNative(tester).install();
        const three = ['Day', 'Week', 'Month'];
        final heard = <int>[];
        await tester.pumpWidget(
          _app(segments: three, selected: 1, onSelected: heard.add),
        );
        await tester.pumpAndSettle();
        await _tabInFromBefore(tester);
        expect(_focusedSegment(tester, native: native), 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(heard, [2]);
        expect(_focusedSegment(tester, native: native), 2);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(heard, [2, 0], reason: 'the step runs from the focused segment');
        expect(_focusedSegment(tester, native: native), 0);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _focusedSegment(tester, native: native),
          1,
          reason: 'Tab from a segment before the stop reaches the stop',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus,
          _nodeOf(tester, find.byKey(const ValueKey('after'))),
        );
      },
      variant: variant,
    );
  }
}
