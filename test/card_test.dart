// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCard behaviour pins: the surface tone + drawn line + r2 + s5 padding,
// the static card's stillness, and the interactive card's button role, hover
// lift, keyboard activation and focus outline. Expected values are written
// from the const palette/radii/space, never re-read off the widget.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/spring_oracle.dart';

void _noop() {}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appLight(Widget child) => MaterialApp(
  theme: buildCloudyTheme(brightness: Brightness.light),
  home: Center(child: child),
);

const _child = SizedBox(width: 120, height: 64);

void main() {
  testWidgets('a static card paints surface1, the drawn line, r2 and s5', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyCard(child: _child)));
    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainerPreserved),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface1);
    expect(deco.boxShadow, [cloudyMocha.cardLine]);
    expect(deco.borderRadius, CloudyRadii.allR2);
    expect(container.padding, const EdgeInsets.all(CloudySpace.s5));
  });

  testWidgets('the light theme paints the latte surface1', (tester) async {
    await tester.pumpWidget(_appLight(const CloudyCard(child: _child)));
    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainerPreserved),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyLatte.surface1);
    expect(deco.boxShadow, [cloudyLatte.cardLine]);
  });

  testWidgets('a static card stays still and keeps its line on hover', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyCard(child: _child)));
    final center = tester.getCenter(find.byType(CloudyCard));
    final rest = tester.getRect(find.byType(AnimatedContainerPreserved)).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainerPreserved),
    );
    expect((container.decoration! as BoxDecoration).boxShadow, [
      cloudyMocha.cardLine,
    ]);
    expect(tester.getRect(find.byType(AnimatedContainerPreserved)).top, rest);
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('an interactive card carries the button role and label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCard(
          onTap: _noop,
          semanticLabel: 'Open deployment',
          child: _child,
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyCard));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Open deployment');
    handle.dispose();
  });

  testWidgets(
    'an interactive card lifts 2px and swaps the line for the coats',
    (tester) async {
      await tester.pumpWidget(
        _app(const CloudyCard(onTap: _noop, child: _child)),
      );
      final center = tester.getCenter(find.byType(CloudyCard));
      final rest = tester.getRect(find.byType(AnimatedContainerPreserved)).top;
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      await gesture.moveTo(center);
      await tester.pumpAndSettle();
      final container = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainerPreserved),
      );
      expect(
        (container.decoration! as BoxDecoration).boxShadow,
        cloudyMocha.elev2,
      );
      expect(
        tester.getRect(find.byType(AnimatedContainerPreserved)).top,
        closeTo(rest - 2, 0.001),
      );
      await gesture.removePointer();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('android: the lift rides the fast spring, the coats keep '
      'dur-tint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Center(
          child: CloudyCard(onTap: _noop, child: _child),
        ),
      ),
    );
    final box = find.byType(AnimatedContainerPreserved);
    final rest = tester.getRect(box).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyCard)));
    await tester.pump();
    final container = tester.widget<AnimatedContainer>(box);
    expect(container.duration, CloudyMotion.tint);
    expect(container.curve, CloudyMotion.standard);
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        tester.getRect(box).top,
        closeTo(springLerp(m3Fast, rest, rest - 2, elapsed), 1e-6),
        reason: 'lift at ${elapsed.inMilliseconds}ms',
      );
    }
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('tapping an interactive card fires the callback', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyCard(
          onTap: () {
            calls++;
          },
          child: _child,
        ),
      ),
    );
    await tester.tap(find.byType(CloudyCard));
    await tester.pump();
    expect(calls, 1);
  });

  testWidgets('Enter and Space activate a focused interactive card', (
    tester,
  ) async {
    var calls = 0;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      _app(
        CloudyCard(
          onTap: () {
            calls++;
          },
          autofocus: true,
          child: _child,
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('focus draws the keyline plus a 2px accent ring at 3px offset', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _app(const CloudyCard(onTap: _noop, autofocus: true, child: _child)),
    );
    await tester.pumpAndSettle();
    // The box keeps its drawn line and nothing else: `.card`'s own
    // `box-shadow` outranks the base `:focus-visible` keyline.
    final box = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainerPreserved),
    );
    final shadows = (box.decoration! as BoxDecoration).boxShadow!;
    expect(shadows, [cloudyMocha.cardLine]);
    final ring = find
        .ancestor(
          of: find.byType(AnimatedContainerPreserved),
          matching: find.byType(CustomPaint),
        )
        .first;
    // The web's outline: 2px at a 3px offset, outside the box, no layout.
    final bounds = tester.getSize(find.byType(AnimatedContainerPreserved));
    expect(tester.getSize(find.byType(CloudyCard)), bounds);
    expect(
      tester.renderObject(ring),
      paints..drrect(
        outer: RRect.fromRectAndRadius(
          (Offset.zero & bounds).inflate(5),
          const Radius.circular(CloudyRadii.r2 + 5),
        ),
        inner: RRect.fromRectAndRadius(
          (Offset.zero & bounds).inflate(3),
          const Radius.circular(CloudyRadii.r2 + 3),
        ),
        color: cloudyMocha.accent,
      ),
    );
  });

  // The web's outline moves with the hovered card's `translateY(-2px)`: the
  // ring is part of the lifted box, so its rect is the card's, 2px up.
  testWidgets('a hovered focused card carries its ring up with the lift', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _app(const CloudyCard(onTap: _noop, autofocus: true, child: _child)),
    );
    await tester.pumpAndSettle();
    final ring = find
        .ancestor(
          of: find.byType(AnimatedContainerPreserved),
          matching: find.byType(CustomPaint),
        )
        .first;
    final rest = tester.getRect(find.byType(AnimatedContainerPreserved));
    expect(tester.getRect(ring), rest);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyCard)));
    await tester.pumpAndSettle();

    final lifted = tester.getRect(find.byType(AnimatedContainerPreserved));
    expect(lifted.top, rest.top - 2);
    expect(tester.getRect(ring), lifted);
  });

  // `@media (prefers-reduced-motion: reduce) { .card-interactive:hover
  // { transform: none } }`: the coats still swap, the card and its ring stay.
  testWidgets('reduced motion: a hovered focused card stays put, its ring '
      'with it', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudyCard(
              onTap: _noop,
              autofocus: true,
              child: _child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = find.byType(AnimatedContainerPreserved);
    final ring = find
        .ancestor(of: box, matching: find.byType(CustomPaint))
        .first;
    final rest = tester.getRect(box);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(CloudyCard)));
    await tester.pumpAndSettle();

    final deco = tester.widget<AnimatedContainer>(box).decoration!;
    expect((deco as BoxDecoration).boxShadow, cloudyMocha.elev2);
    expect(tester.getRect(box), rest);
    expect(tester.getRect(ring), rest);
  });

  testWidgets('an interactive card is the size of a static one', (
    tester,
  ) async {
    // The focus ring is the web's outline: it takes no layout, so the
    // interactive card keeps the static card's box.
    await tester.pumpWidget(_app(const CloudyCard(child: _child)));
    final still = tester.getSize(find.byType(CloudyCard));
    await tester.pumpWidget(
      _app(const CloudyCard(onTap: _noop, child: _child)),
    );
    expect(tester.getSize(find.byType(CloudyCard)), still);
  });

  // `.card`'s own `box-shadow` (the drawn line) outranks the base
  // `:focus-visible` keyline: equal specificity, components.css after
  // tokens.css. The focused card keeps its line and the ring alone.
  testWidgets('a focused card keeps its drawn line; no bg keyline over it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.bg,
          child: const CloudyCard(onTap: _noop, autofocus: true, child: _child),
        ),
      ),
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(AnimatedContainerPreserved));
    final [rim] = await cloudyProbePixels(tester, [
      Offset(box.left - 0.5, box.center.dy),
    ]);
    expect(rim, cloudyArgb(cloudyMocha.cardLine.color));
  });
}
