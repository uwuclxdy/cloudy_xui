// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPress pins for the two knobs non-button controls need: a control the
// web gives no jelly press keeps the plumbing without the transform, and a
// control that is a switch, a checkbox, a radio, a tab or a combobox announces
// its own state instead of a plain button.
import 'dart:ui' show CheckedState, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _press({
  required FocusNode focusNode,
  VoidCallback? onPressed,
  bool squash = true,
  bool button = true,
  bool? toggled,
  bool? checked,
  bool? mixed,
  bool? selected,
  bool? expanded,
  bool inMutuallyExclusiveGroup = false,
}) {
  return CloudyPress(
    onPressed: onPressed,
    focusNode: focusNode,
    semanticLabel: 'Control',
    squash: squash,
    button: button,
    toggled: toggled,
    checked: checked,
    mixed: mixed,
    selected: selected,
    expanded: expanded,
    inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
    builder: (
      context, {
      required hovered,
      required pressed,
      required focused,
    }) => const SizedBox(width: 80, height: 44),
  );
}

Matrix4 _transform(WidgetTester tester) {
  return tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(CloudyPress),
          matching: find.byType(Transform),
        ),
      )
      .transform;
}

void main() {
  late FocusNode node;
  setUp(() => node = FocusNode());
  tearDown(() => node.dispose());

  testWidgets('squash off: a held press and a hover keep the identity', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(_press(focusNode: node, onPressed: () => taps++, squash: false)),
    );
    final center = tester.getCenter(find.byType(CloudyPress));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(center);
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[0], 1.0);
    expect(_transform(tester).storage[5], 1.0);
    await mouse.removePointer();

    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[0], 1.0);
    expect(_transform(tester).storage[5], 1.0);
    await gesture.up();
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('squash on stays the default: a held press flattens', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_press(focusNode: node, onPressed: () {})));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CloudyPress)),
    );
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[0], closeTo(1.05, 0.001));
    expect(_transform(tester).storage[5], closeTo(0.90, 0.001));
    await gesture.up();
  });

  testWidgets('a mouse click that drifts inside the slop keeps the press', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(_press(focusNode: node, onPressed: () => taps++)),
    );
    final mouse = await tester.startGesture(
      tester.getCenter(find.byType(CloudyPress)),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    await mouse.moveBy(const Offset(6, 0));
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[0], closeTo(1.05, 0.001));
    expect(_transform(tester).storage[5], closeTo(0.90, 0.001));
    await mouse.up();
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('a scroll starting on the control releases the press', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: ListView(
          children: [
            const SizedBox(height: 200),
            Center(
              child: _press(focusNode: node, onPressed: () => taps++),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CloudyPress)),
    );
    await tester.pump();
    // Within the tap's own slop the press holds.
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, -4));
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[5], closeTo(0.90, 0.001));

    // Past it the list takes the pointer and the press lets go mid-drag.
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    expect(_transform(tester).storage[0], closeTo(1.0, 0.001));
    expect(_transform(tester).storage[5], closeTo(1.0, 0.001));
    await gesture.up();
    await tester.pump();
    expect(taps, 0);
  });

  testWidgets('a switch announces toggled and not a button', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _press(focusNode: node, onPressed: () {}, button: false, toggled: true),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.label, 'Control');
    handle.dispose();
  });

  testWidgets('a checkbox announces checked and mixed', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _press(focusNode: node, onPressed: () {}, button: false, checked: true),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);

    await tester.pumpWidget(
      _app(
        _press(
          focusNode: node,
          onPressed: () {},
          button: false,
          checked: false,
          mixed: true,
        ),
      ),
    );
    data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isChecked, CheckedState.mixed);
    handle.dispose();
  });

  testWidgets('a radio announces its exclusive group', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _press(
          focusNode: node,
          onPressed: () {},
          button: false,
          checked: false,
          inMutuallyExclusiveGroup: true,
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(data.flagsCollection.isChecked, CheckedState.isFalse);
    handle.dispose();
  });

  testWidgets('a tab announces selected; a trigger announces expanded', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _press(
          focusNode: node,
          onPressed: () {},
          button: false,
          selected: true,
        ),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isSelected, Tristate.isTrue);

    await tester.pumpWidget(
      _app(_press(focusNode: node, onPressed: () {}, expanded: false)),
    );
    data = tester.getSemantics(find.byType(CloudyPress));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isExpanded, Tristate.isFalse);
    handle.dispose();
  });

  // A pointer's hit path keeps the press's listener after the press leaves
  // the tree, so the rest of a held touch still reaches it.
  for (final (name, end) in <(String, Future<void> Function(TestGesture))>[
    ('lifted', (g) => g.up()),
    ('cancelled', (g) => g.cancel()),
    ('dragged past the slop', (g) => g.moveBy(const Offset(40, 0))),
  ]) {
    testWidgets('a held press removed from the tree, then $name, reports '
        'nothing', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(_press(focusNode: node, onPressed: () => taps++)),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(CloudyPress)),
      );
      await tester.pump();
      await tester.pumpWidget(_app(const SizedBox()));
      await end(gesture);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(taps, 0);
      if (name.startsWith('dragged')) {
        await gesture.up();
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
