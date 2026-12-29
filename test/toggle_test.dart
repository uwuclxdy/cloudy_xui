// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToggle behaviour pins: semantics (a switch, not a button), the track
// as its target, disabled, keys, the Android ring, and a finger that drags the
// knob, which never leaves it where the app does not have the switch.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/toggle.dart' show CloudyTogglePainter;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

void _noop(bool value) {}

Widget _app(Widget child) {
  // Centered so the tap-target guideline does not skip a control touching the
  // screen edge.
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));

/// How far the knob has gone from off to on.
double _on(WidgetTester tester) =>
    (tester.widget<CustomPaint>(_track).painter! as CloudyTogglePainter)
        .on
        .value;

void main() {
  testWidgets('semantics: a switch announces toggled, not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: true,
          onChanged: _noop,
          semanticLabel: 'Auto-scale',
        ),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.label, 'Auto-scale');
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: false,
          onChanged: null,
          semanticLabel: 'Auto-scale',
        ),
      ),
    );
    data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.flagsCollection.isToggled, Tristate.isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('the bare form announces its semantic label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: false,
          onChanged: _noop,
          semanticLabel: 'Telemetry',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.label, 'Telemetry');
    handle.dispose();
  });

  testWidgets('a tap on the track toggles', (tester) async {
    var calls = 0;
    var last = false;
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          semanticLabel: 'Auto-scale',
          onChanged: (v) {
            calls++;
            last = v;
          },
        ),
      ),
    );
    await tester.tap(_track);
    expect(calls, 1);
    expect(last, isTrue);
    // The value is controlled, so it stays false and a second tap fires
    // with true again.
    await tester.tap(_track);
    expect(calls, 2);
    expect(last, isTrue);
  });

  testWidgets('a disabled toggle neither calls back nor hovers', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          semanticLabel: 'Auto-scale',
          onChanged: (v) => calls++,
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: false,
          onChanged: null,
          semanticLabel: 'Auto-scale',
        ),
      ),
    );
    await tester.tap(_track, warnIfMissed: false);
    expect(calls, 0);
  });

  testWidgets('Enter and Space activate a focused toggle', (tester) async {
    var calls = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          onChanged: (v) => calls++,
          semanticLabel: 'Auto-scale',
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('the knob stands at a finger that drags it, flips the switch '
      'where it is let go past the middle, and goes home where the app keeps '
      'the state or the way was short', (tester) async {
    for (final takes in [true, false]) {
      var value = false;
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudyToggle(
              key: ValueKey(takes),
              value: value,
              semanticLabel: 'Auto-scale',
              onChanged: (v) {
                heard.add(v);
                if (takes) setState(() => value = v);
              },
            ),
          ),
        ),
      );
      final knob = tester.getTopLeft(_track) + const Offset(13, 13);
      Future<void> drag(List<double> to) async {
        final finger = await tester.startGesture(knob);
        for (final x in to) {
          await finger.moveTo(knob + Offset(x, 0));
          await tester.pump(const Duration(milliseconds: 100));
          // The knob goes 18px from off to on.
          expect(_on(tester), closeTo((x / 18).clamp(0, 1), 1e-9));
        }
        await finger.up();
        await tester.pumpAndSettle();
      }

      // Out and back again: nothing changes.
      await drag([3, 20, 30, 12, 4]);
      expect(heard, isEmpty);
      expect(_on(tester), 0);
      await drag([2, 24, 14]);
      expect(heard, [true]);
      expect(_on(tester), takes ? 1 : 0, reason: 'the app takes it: $takes');
    }
  });

  testWidgets('a finger reaches 48 on Android and 44 on iOS round it', (
    tester,
  ) async {
    var taps = 0;
    // The switch is its 44x26 track.
    await expectPhoneRings(
      tester,
      build: () => CloudyToggle(
        value: false,
        onChanged: (_) => taps++,
        semanticLabel: 'Auto-scale',
      ),
      box: find.byType(CloudyToggle),
      width: 44,
      height: 26,
      count: () => taps,
    );
  });
}
