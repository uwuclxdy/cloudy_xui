// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a finger, a key and a screen reader get from the switch, the pick and
// the slider alike: a drag also in a row, the other way round under
// right-to-left text, nothing while the app is at the last change or the
// control is off, and nothing once the list has the finger.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/toggle.dart' show CloudyTogglePainter;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';
import 'helpers/painted.dart';

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Directionality(
        textDirection: direction,
        child: Center(child: SizedBox(width: 300, child: child)),
      ),
    );

final Finder _switch = find.byKey(const ValueKey('cloudyToggleTrack'));
final Finder _line = find.byKey(const ValueKey('cloudySliderTrack'));

double _on(WidgetTester tester) =>
    (tester.widget<CustomPaint>(_switch).painter! as CloudyTogglePainter)
        .on
        .value;

/// Past every spring; the dots of a busy control never rest.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Drags from [from] by [way], a step a frame, and rests before it lets go.
Future<void> _drag(WidgetTester tester, Offset from, Offset way) async {
  final finger = await tester.startGesture(from);
  for (var i = 1; i <= 10; i++) {
    await finger.moveTo(from + way * (i / 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await finger.moveTo(from + way + const Offset(0.01, 0));
  await finger.up();
  await _settle(tester);
}

void main() {
  testWidgets('a switch in a setting row goes with a finger that drags it, and '
      'a tap on the row flips it once', (tester) async {
    final heard = <bool>[];
    var value = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CloudySettingRow(
            label: 'Only while charging',
            value: value,
            onChanged: (on) {
              heard.add(on);
              setState(() => value = on);
            },
          ),
        ),
      ),
    );
    // It lands a little above the switch, where the row's words still are.
    final knob = tester.getTopLeft(_switch) + const Offset(13, -2);
    await _drag(tester, knob, const Offset(30, 0));
    expect(heard, [true]);
    expect(_on(tester), 1);
    await _drag(tester, knob + const Offset(18, 0), const Offset(-30, 0));
    expect(heard, [true, false]);
    await tester.tap(find.text('Only while charging'));
    await _settle(tester);
    expect(heard, [true, false, true]);
  });

  testWidgets('under right-to-left text on lies at the left, and a line runs '
      'from the right, for a finger and the arrows', (tester) async {
    var on = false;
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        direction: TextDirection.rtl,
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyToggle(
                value: on,
                semanticLabel: 'switch',
                onChanged: (next) => setState(() => on = next),
              ),
              CloudySlider(
                value: value,
                step: 10,
                showValue: false,
                semanticLabel: 'line',
                onChanged: (next) => setState(() => value = next),
              ),
            ],
          ),
        ),
      ),
    );
    final right = tester.getTopRight(_switch) + const Offset(-13, 13);
    await _drag(tester, right, const Offset(-30, 0));
    expect(on, isTrue);

    // The line's knob goes 278px, from 11px inside both ends.
    final line = tester.getRect(_line);
    await tester.tapAt(line.centerRight - const Offset(11 + 27.8, 0));
    await _settle(tester);
    expect(value, 10);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(value, 20);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(value, 0);
  });

  testWidgets('a pick and a line that are busy or off take no tap, no drag, no '
      'key and no reader; a busy one keeps its focus', (tester) async {
    final ticks = recordHaptics(tester);
    final handle = tester.ensureSemantics();
    for (final busy in [true, false]) {
      final heard = <Object>[];
      Widget controls({required bool live}) => _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudySegmented(
              segments: const ['One', 'Two', 'Three'],
              selectedIndex: 0,
              busy: !live && busy,
              onSelected: live || busy ? heard.add : null,
            ),
            CloudySlider(
              value: 50,
              showValue: false,
              semanticLabel: 'line',
              busy: !live && busy,
              enabled: live || busy,
              onChanged: heard.add,
            ),
          ],
        ),
      );
      await tester.pumpWidget(controls(live: true));
      await tester.tap(find.text('One'));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      heard.clear();
      ticks.clear();
      final focused = FocusManager.instance.primaryFocus;
      await tester.pumpWidget(controls(live: false));
      await _settle(tester);
      expect(focused!.hasFocus, busy);

      final line = tester.getRect(_line);
      await tester.tap(find.text('Three'));
      await tester.tapAt(line.centerRight - const Offset(20, 0));
      await _drag(
        tester,
        tester.getCenter(find.text('One')),
        const Offset(90, 0),
      );
      await _drag(tester, line.center, const Offset(90, 0));
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.enter,
      ]) {
        await tester.sendKeyEvent(key);
      }
      // From the pick to the line, where that is on.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.pageUp,
      ]) {
        await tester.sendKeyEvent(key);
      }
      for (final (label, action) in [
        ('Two', SemanticsAction.tap),
        ('line', SemanticsAction.increase),
      ]) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.getSemanticsData().hasAction(action), isFalse);
      }
      expect(heard, isEmpty, reason: 'busy: $busy');
      expect(ticks, isEmpty);
    }
    handle.dispose();
  });

  testWidgets('a finger the list has taken moves no knob, wherever it goes '
      'after that', (tester) async {
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            const SizedBox(height: 300),
            CloudySlider(value: 50, showValue: false, onChanged: heard.add),
            const SizedBox(height: 900),
          ],
        ),
      ),
    );
    final from = tester.getCenter(_line);
    final finger = await tester.startGesture(from);
    await finger.moveBy(const Offset(0, -40));
    await tester.pump();
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(12, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(circlesOf(tester, _line).first.centre.dx, closeTo(150, 1e-6));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(heard, isEmpty);
  });

  testWidgets(
    'a line lets go where a slow hand left it, and carries a fast one '
    'on without turning back',
    (tester) async {
      for (final fast in [false, true]) {
        var value = 20.0;
        final heard = <double>[];
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) => CloudySlider(
                key: ValueKey(fast),
                value: value,
                showValue: false,
                onChanged: (next) {
                  heard.add(next);
                  setState(() => value = next);
                },
              ),
            ),
          ),
        );
        final from =
            tester.getRect(_line).centerLeft + const Offset(11 + 278 * 0.2, 0);
        // 6px a frame is 375 a second, 18 is 1125.
        final step = fast ? 18.0 : 6.0;
        final finger = await tester.startGesture(from);
        var at = Duration.zero;
        for (var i = 1; i <= 8; i++) {
          at += const Duration(milliseconds: 16);
          await finger.moveTo(from + Offset(step * i, 0), timeStamp: at);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up(timeStamp: at + const Duration(milliseconds: 1));
        await tester.pumpAndSettle();
        final left = (20 + step * 8 / 278 * 100).roundToDouble();
        // The 525px a second it is too fast by, over the 20.5 the spring brakes
        // with, are 25.6px and so 9 of the 100.
        expect(value, closeTo(fast ? left + 9 : left, 1));
        expect(heard, [...heard]..sort());
      }
    },
  );
}
