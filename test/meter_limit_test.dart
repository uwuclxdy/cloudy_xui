// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';
import 'helpers/painted.dart';

class _Plan {
  final changes = <double>[];
  final ends = <double>[];

  Widget page({
    double limit = 0.8,
    bool enabled = true,
    CloudyMeterVariant variant = CloudyMeterVariant.normal,
    TextDirection direction = TextDirection.ltr,
  }) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Directionality(
      textDirection: direction,
      child: Center(
        child: SizedBox(
          width: 322,
          child: ListView(
            children: [
              CloudyMeter(
                label: 'Plan',
                value: 0.4,
                valueText: '40%',
                limit: limit,
                enabled: enabled,
                variant: variant,
                limitLabel: 'Switch',
                onLimitChanged: changes.add,
                onLimitChangeEnd: ends.add,
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    ),
  );
}

final Finder _line = find.byKey(const ValueKey('cloudyMeterLine'));
final Finder _knob = find.bySemanticsLabel('Switch');

void main() {
  testWidgets('a fast drag reports every step and ends on the last one', (
    tester,
  ) async {
    final plan = _Plan();
    final played = recordHaptics(tester);
    await tester.pumpWidget(plan.page());
    final from = tester.getCenter(_line) + const Offset(90, 0);
    final finger = await tester.startGesture(from);
    await finger.moveBy(const Offset(-30, 0));
    await tester.pumpWidget(plan.page(limit: 0.9));
    await finger.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(plan.changes, [for (var i = 79; i >= 60; i--) i / 100]);
    expect(played, [tick, tick, tick, tick]);
    expect(plan.ends, isEmpty);
    expect(tester.getSemantics(_knob).value, '60%');
    await finger.up();
    await tester.pumpAndSettle();
    expect(plan.ends, [0.6]);
    expect(tester.getSemantics(_knob).value, '90%');
  });

  testWidgets('a vertical drag moves the list and leaves the limit alone', (
    tester,
  ) async {
    final plan = _Plan();
    await tester.pumpWidget(plan.page());
    final from = tester.getCenter(_line) + const Offset(90, 0);
    final finger = await tester.startGesture(from);
    await finger.moveBy(const Offset(-5, 1));
    await finger.moveBy(const Offset(-16, -40));
    await finger.moveBy(const Offset(10, -100));
    await finger.up();
    await tester.pump();
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(list.position.pixels, greaterThan(0));
    expect(plan.changes, isEmpty);
    expect(plan.ends, isEmpty);
  });

  testWidgets('losing a drag ends it once, including when the reading goes', (
    tester,
  ) async {
    for (final stop in ['cancel', 'off', 'loading', 'unknown']) {
      final plan = _Plan();
      await tester.pumpWidget(plan.page());
      final finger = await tester.startGesture(
        tester.getCenter(_line) + const Offset(90, 0),
      );
      await finger.moveBy(const Offset(30, 0));
      if (stop != 'cancel') {
        await tester.pumpWidget(
          plan.page(
            enabled: stop != 'off',
            variant: switch (stop) {
              'loading' => CloudyMeterVariant.loading,
              'unknown' => CloudyMeterVariant.unknown,
              _ => CloudyMeterVariant.normal,
            },
          ),
        );
        expect(_knob, findsNothing);
        expect(plan.ends, [0.9]);
      }
      await finger.cancel();
      await tester.pump();
      expect(plan.ends, [0.9]);
    }
  });

  testWidgets('the reader steps the limit and the horizontal keys turn', (
    tester,
  ) async {
    final plan = _Plan();
    await tester.pumpWidget(plan.page(direction: TextDirection.rtl));
    expect(tester.getSemantics(find.bySemanticsLabel('Plan')).value, '40%');
    final node = tester.getSemantics(_knob);
    expect(node.value, '80%');
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.increase,
        nodeId: node.id,
        viewId: tester.view.viewId,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(plan.changes, [0.81, 0.79, 0.05]);
    expect(plan.ends, plan.changes);
  });

  // The bar keeps 11 px from both ends of a line 322 px long: a hundredth is
  // 3 px, and a reading ends as far along as a limit of the same share stands.
  testWidgets('a reading close to the limit ends on its own side of the bar', (
    tester,
  ) async {
    for (final (limit, value, bar, end) in [
      (0.95, 0.93, 296.0, 290.0),
      (0.05, 0.07, 26.0, 32.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: SizedBox(
              width: 322,
              child: CloudyMeter(
                key: ValueKey(limit),
                label: 'Plan',
                value: value,
                valueText: '',
                limit: limit,
                limitLabel: 'Switch',
                onLimitChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      final boxes = boxesOf(tester, _line);
      final fill = buildCloudyTheme().colorScheme.primary;
      expect(boxes.last.box.center.dx, closeTo(bar, 1e-6));
      expect(
        [
          for (final box in boxes)
            if (box.color == fill) box.box.right,
        ],
        [closeTo(end, 1e-6), closeTo(end, 1e-6)],
        reason: 'before the bar and behind it',
      );
    }
  });
}
