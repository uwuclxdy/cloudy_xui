// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwatch pins: the 48px r1 chip with the 2px transparent border, the
// hover edge + 2px lift, the button role + label, the optional mono label, and
// the chip as the one tap target and screen-reader button (the web's `.swatch`
// `<button>`; its `.swatch-label` is a sibling text).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the chip is 48px on r1 with a transparent 2px border', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySwatch(color: Color(0xFF123456))));
    final body = tester.getSize(find.byKey(const ValueKey('cloudySwatchBody')));
    expect(body.width, 48);
    expect(body.height, 48);
    final container = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudySwatchBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, const Color(0xFF123456));
    expect((deco.border! as Border).top.width, 2);
    expect((deco.border! as Border).top.color, Colors.transparent);
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
  });

  testWidgets('hover takes the text3 edge and lifts 2px', (tester) async {
    await tester.pumpWidget(_app(const CloudySwatch(color: Color(0xFF68BBEF))));
    final body = find.byKey(const ValueKey('cloudySwatchBody'));
    final center = tester.getCenter(body);
    final rest = tester.getRect(body).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final container = tester.widget<AnimatedContainer>(body);
    final deco = container.decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, cloudyMocha.text3);
    expect(tester.getRect(body).top, closeTo(rest - 2, 0.001));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('under reduced motion hover takes the edge but never lifts', (
    tester,
  ) async {
    // components.css's reduced-motion block: `.swatch:hover { transform:
    // none }`; the hover edge is a colour, which the block keeps.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Center(child: CloudySwatch(color: Color(0xFF68BBEF))),
      ),
    );
    final body = find.byKey(const ValueKey('cloudySwatchBody'));
    final rest = tester.getRect(body).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    expect(tester.getRect(body).top, rest);
    await tester.pumpAndSettle();
    final deco =
        tester.widget<AnimatedContainer>(body).decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, cloudyMocha.text3);
    expect(tester.getRect(body).top, rest);
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('android: the lift rides the fast spring, the edge keeps '
      'dur-tint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Center(child: CloudySwatch(color: Color(0xFF68BBEF))),
      ),
    );
    final body = find.byKey(const ValueKey('cloudySwatchBody'));
    final rest = tester.getRect(body).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    final container = tester.widget<AnimatedContainer>(body);
    expect(container.duration, CloudyMotion.tint);
    expect(container.curve, CloudyMotion.standard);
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        tester.getRect(body).top,
        closeTo(springLerp(m3Fast, rest, rest - 2, elapsed), 1e-6),
        reason: 'lift at ${elapsed.inMilliseconds}ms',
      );
    }
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('the swatch carries the button role and label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySwatch(
          color: Color(0xFF68BBEF),
          onTap: _noop,
          semanticLabel: 'pick --accent',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudySwatch));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'pick --accent');
    handle.dispose();
  });

  test('a tappable swatch needs a name; a static one does not', () {
    // A button with no name reads as "button" alone: the web's swatch
    // `<button>` always carries its `aria-label`.
    void pick() {}
    const color = Color(0xFF68BBEF);
    expect(() => CloudySwatch(color: color, onTap: pick), throwsAssertionError);
    expect(
      () => CloudySwatch(color: color, onTap: pick, label: '--accent'),
      throwsAssertionError,
    );
    expect(
      () => CloudySwatch(color: color, onTap: pick, semanticLabel: 'pick'),
      returnsNormally,
    );
    expect(() => const CloudySwatch(color: color), returnsNormally);
  });

  testWidgets('the optional label is 10px mono text3', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySwatch(color: Color(0xFF68BBEF), label: '--accent')),
    );
    final text = tester.widget<Text>(find.text('--accent'));
    expect(text.style!.fontSize, 10);
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.color, cloudyMocha.text3);
  });

  testWidgets('only the chip takes the tap: the label and the strip beside '
      'the chip do not', (tester) async {
    // The web's `.swatch` is the `<button>`; `.swatch-label` is a sibling
    // span, neither a tap target nor a click hand (reference/index.html).
    var taps = 0;
    await tester.pumpWidget(
      _app(
        CloudySwatch(
          color: const Color(0xFF123456),
          label: '--accent-2-long-name',
          onTap: () => taps++,
          semanticLabel: 'pick --accent-2',
        ),
      ),
    );
    final chip = tester.getRect(find.byKey(const ValueKey('cloudySwatchBody')));
    final label = tester.getRect(find.text('--accent-2-long-name'));
    // The label is wider than the chip, so the column has a strip beside it.
    expect(label.width, greaterThan(chip.width + 8));
    await tester.tapAt(label.center);
    await tester.tapAt(Offset(chip.left - 4, chip.center.dy));
    // The 4px gap between the chip and its label.
    await tester.tapAt(Offset(chip.center.dx, chip.bottom + 2));
    await tester.pump();
    expect(taps, 0);
    await tester.tapAt(chip.center);
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('a screen reader meets the chip as one named button, then the '
      'label as text', (tester) async {
    // The web: `<button class="swatch" aria-label="pick --accent">` then the
    // sibling `<span class="swatch-label">--accent</span>`.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySwatch(
          color: Color(0xFF68BBEF),
          onTap: _noop,
          semanticLabel: 'pick --accent',
          label: '--accent',
        ),
      ),
    );
    final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
    expect(nodes.map((n) => n.label).toList(), ['pick --accent', '--accent']);
    final button = nodes.first.getSemanticsData();
    expect(button.flagsCollection.isButton, isTrue);
    expect(button.hasAction(SemanticsAction.tap), isTrue);
    final label = nodes.last.getSemanticsData();
    expect(label.flagsCollection.isButton, isFalse);
    expect(label.hasAction(SemanticsAction.tap), isFalse);
    expect(
      nodes.first.rect.size,
      tester.getSize(find.byKey(const ValueKey('cloudySwatchBody'))),
    );
    handle.dispose();
  });

  testWidgets('hovering the label does not hover the chip', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySwatch(color: Color(0xFF123456), label: '--accent')),
    );
    final center = tester.getCenter(find.text('--accent'));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final container = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudySwatchBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, Colors.transparent);
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });
}

void _noop() {}
