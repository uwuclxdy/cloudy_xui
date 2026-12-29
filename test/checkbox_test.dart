// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCheckbox behaviour pins: semantics (checked / mixed / the radio's
// exclusive group), the tap step, disabled, keys and the tap floor.
import 'dart:ui' show CheckedState, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

void _noop(bool value) {}

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

void main() {
  testWidgets('a checkbox announces checked and mixed, not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: true,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    expect(data.label, 'Auto-deploy');

    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: null,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isChecked, CheckedState.mixed);
    handle.dispose();
  });

  testWidgets('a radio announces its exclusive group', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          variant: CloudyCheckboxVariant.radio,
          value: true,
          onChanged: _noop,
          label: 'Production',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    handle.dispose();
  });

  testWidgets('a disabled checkbox announces disabled and ignores taps', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: (v) => calls++,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: false,
          onChanged: null,
          label: 'Auto-deploy',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, 0);
    handle.dispose();
  });

  testWidgets('in a block it is one row, pressed all over', (tester) async {
    final calls = <bool>[];
    final box = CloudyCheckbox(
      value: false,
      onChanged: calls.add,
      label: 'Auto-deploy',
    );
    for (final row in [
      box,
      CloudyBlockRow(child: box),
      CloudyBlockRow(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: SizedBox(width: double.infinity, child: box),
      ),
    ]) {
      calls.clear();
      await tester.pumpWidget(_app(CloudyBlock(children: [row])));
      final place = tester.getRect(find.byType(CloudyBlock));
      expect(place.height, CloudyControls.row);
      await tester.tapAt(place.centerRight - const Offset(1, 0));
      expect(calls, [true]);
    }
  });

  testWidgets('a trailing widget rides the row and is read after the label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final wrapped in [false, true]) {
      final calls = <bool>[];
      final box = CloudyCheckbox(
        label: 'Camera',
        value: false,
        onChanged: calls.add,
        trailing: const Text('2104'),
      );
      final row = wrapped
          ? CloudyBlockRow(
              child: SizedBox(width: double.infinity, child: box),
            )
          : box;
      await tester.pumpWidget(
        _app(SizedBox(width: 320, child: CloudyBlock(children: [row]))),
      );
      await tester.pumpAndSettle();
      final reason = 'wrapped $wrapped';
      final block = tester.getRect(find.byType(CloudyBlock));
      final trailing = tester.getRect(find.text('2104'));
      expect(trailing.right, closeTo(block.right - 12, 0.01), reason: reason);
      await tester.tap(find.text('2104'));
      await tester.pumpAndSettle();
      expect(calls, [true], reason: reason);
      final data = tester.getSemantics(find.byType(CloudyCheckbox));
      expect(data.label, 'Camera\n2104', reason: reason);
      expect(
        data.flagsCollection.isChecked,
        CheckedState.isFalse,
        reason: reason,
      );
      await tester.pumpWidget(const SizedBox());
    }
    // Straight in a Row it gets no width limit: it hugs its parts and throws
    // nothing.
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            CloudyCheckbox(
              label: 'Camera',
              value: false,
              onChanged: (_) {},
              trailing: const Text('2104'),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('2104'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a trailing widget shows only with a label', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: false,
          onChanged: _noop,
          semanticLabel: 'Auto-deploy',
          trailing: Text('2104'),
        ),
      ),
    );
    expect(find.text('2104'), findsNothing);
  });

  testWidgets('a checkbox tap steps false -> true -> false, null -> true', (
    tester,
  ) async {
    final calls = <bool>[];
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: calls.add,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true]);

    await tester.pumpWidget(
      _app(
        CloudyCheckbox(value: true, onChanged: calls.add, label: 'Auto-deploy'),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true, false]);

    await tester.pumpWidget(
      _app(
        CloudyCheckbox(value: null, onChanged: calls.add, label: 'Auto-deploy'),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true, false, true]);
  });

  testWidgets('a radio tap always selects', (tester) async {
    var last = false;
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          variant: CloudyCheckboxVariant.radio,
          value: false,
          onChanged: (v) => last = v,
          label: 'Production',
        ),
      ),
    );
    await tester.tap(find.text('Production'));
    expect(last, isTrue);
  });

  testWidgets('Enter and Space activate a focused checkbox', (tester) async {
    var calls = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: (v) => calls++,
          label: 'Auto-deploy',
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

  testWidgets('a finger reaches 48 on Android and 44 on iOS round it', (
    tester,
  ) async {
    var taps = 0;
    // A labelled one is a row high; the bare box is 20px.
    await expectPhoneRings(
      tester,
      build: () => CloudyCheckbox(
        value: false,
        onChanged: (_) => taps++,
        semanticLabel: 'Auto-deploy',
      ),
      box: find.byType(CloudyCheckbox),
      width: 20,
      height: 20,
      count: () => taps,
    );
  });
}
