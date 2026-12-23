// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The web-transition edges:
//  - a decoration rebuilt with an equal but fresh shadow list keeps its
//    running shadow transition: it neither restarts it nor misses the
//    reversal's shortening (the card, the input halo, the nav glow build
//    their lists fresh each build)
//  - the select's edge and halo are separate transitions: a hover moving only
//    the edge leaves the halo's blur-out to end on its own clock
//  - every drawn tint the web transitions runs a transition: the button's
//    fill, border and label (`.btn`), a menu row's label (`.menu-item`'s
//    `color`)
//  - a shadow changing hue mixes in Oklab (the input halo going invalid)
//  - reduced motion keeps the progress width's travel on Android too
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/oklab.dart';
import 'helpers/spring_oracle.dart' show webStandard;

const _tint = Duration(milliseconds: 120);

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: app!,
  ),
  home: Scaffold(body: Center(child: child)),
);

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

List<BoxDecoration> _boxes(WidgetTester tester, Finder of) => tester
    .widgetList<DecoratedBox>(
      find.descendant(of: of, matching: find.byType(DecoratedBox)),
    )
    .map((d) => d.decoration)
    .whereType<BoxDecoration>()
    .toList();

void main() {
  group('an equal fresh shadow list', () {
    Widget box(Color fill, Color shadow) => _app(
      AnimatedContainerPreserved(
        duration: _tint,
        decoration: BoxDecoration(
          color: fill,
          boxShadow: [BoxShadow(color: shadow, spreadRadius: 4)],
        ),
        child: const SizedBox(width: 20, height: 20),
      ),
    );
    const a = Color(0xFF102A44);
    const b = Color(0xFFE2B04C);

    testWidgets('never restarts the running shadow', (tester) async {
      await tester.pumpWidget(box(a, a));
      await tester.pumpWidget(box(a, b));
      await tester.pump(const Duration(milliseconds: 60));
      // the fill changes; the shadow list is rebuilt equal to its target
      await tester.pumpWidget(box(b, b));
      await tester.pump(const Duration(milliseconds: 61));
      final d =
          tester.widget<Container>(find.byType(Container).first).decoration!
              as BoxDecoration;
      expect(d.boxShadow!.single.color, b, reason: 'shadow restarted at 60ms');
    });

    testWidgets('the card coats, hovered then left 20ms in, rest by the '
        'shortened reversal', (tester) async {
      await tester.pumpWidget(
        _app(CloudyCard(onTap: () {}, child: const Text('Deploys'))),
      );
      await tester.pumpAndSettle();
      List<BoxShadow> coats() => _boxes(
        tester,
        find.byType(CloudyCard),
      ).firstWhere((d) => d.boxShadow != null).boxShadow!;
      final rest = coats();
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Deploys')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      final back = _tint * webStandard.transform(20 / 120); // 48.76ms
      await tester.pump(back + const Duration(milliseconds: 2));
      expect(
        coats(),
        rest,
        reason: 'coats not back at ${back.inMicroseconds}us',
      );
    });
  });

  testWidgets("the select's halo ends on its own clock after an edge-only "
      'change', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudySelect<String>(
          value: 'Production',
          options: const [
            CloudySelectOption(value: 'Production', label: 'Production'),
            CloudySelectOption(value: 'Staging', label: 'Staging'),
          ],
          onChanged: (_) {},
          focusNode: node,
          semanticLabel: 'Environment',
        ),
      ),
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    final box = find.byKey(const ValueKey('cloudySelectTriggerBox'));
    double spread() {
      final s = (tester.widget<Container>(box).decoration! as BoxDecoration)
          .boxShadow;
      return s == null || s.isEmpty ? 0 : s.single.spreadRadius;
    }

    expect(spread(), 3);
    node.unfocus();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(box));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 61));
    expect(spread(), 0, reason: 'halo still shrinking past 120ms');
  });

  group('drawn tints with no clock', () {
    testWidgets("a select option row's label runs a transition", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudySelect<int>(
            value: 0,
            options: const [
              CloudySelectOption(value: 0, label: 'Production'),
              CloudySelectOption(value: 1, label: 'Staging'),
            ],
            onChanged: (_) {},
            semanticLabel: 'Environment',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Production'));
      await tester.pumpAndSettle();
      Color label() => tester.widget<Text>(find.text('Staging')).style!.color!;
      final from = label();
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Staging')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = label();
      await tester.pumpAndSettle();
      final to = label();
      expect(from, isNot(to), reason: 'label colour never changed');
      expectWithinLevel(mid, oklabLerp(from, to, webStandard.transform(.5)));
    });

    for (final variant in [
      CloudyButtonVariant.primary,
      CloudyButtonVariant.secondary,
      CloudyButtonVariant.danger,
    ]) {
      testWidgets("a drawn ${variant.name} button's hover runs a transition", (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            CloudyButton(label: 'Deploy', variant: variant, onPressed: () {}),
          ),
        );
        await tester.pumpAndSettle();
        final button = find.byType(CloudyButton);
        final from = _boxes(tester, button);
        final mouse = await _mouse(tester);
        await mouse.moveTo(tester.getCenter(button));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final mid = _boxes(tester, button);
        await tester.pumpAndSettle();
        final to = _boxes(tester, button);
        var moved = 0;
        for (var i = 0; i < from.length; i++) {
          final (a, b, m) = (from[i].color, to[i].color, mid[i].color);
          if (a == null || b == null || m == null || a == b) continue;
          moved++;
          expectWithinLevel(
            m,
            oklabLerp(a, b, webStandard.transform(.5)),
            reason: 'fill $i',
          );
        }
        expect(moved, greaterThan(0), reason: 'no fill moved on hover');
      });
    }
  });

  testWidgets('an input halo going invalid mixes its colour in Oklab', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget input({required bool invalid}) => _app(
      SizedBox(
        width: 240,
        child: CloudyInput(
          focusNode: node,
          invalid: invalid,
          placeholder: 'checkout-api',
        ),
      ),
    );
    await tester.pumpWidget(input(invalid: false));
    node.requestFocus();
    await tester.pumpAndSettle();
    List<Color> halos() => [
      for (final d in _boxes(tester, find.byType(CloudyInput)))
        for (final s in d.boxShadow ?? const <BoxShadow>[]) s.color,
    ];
    final from = halos();
    await tester.pumpWidget(input(invalid: true));
    await tester.pump(const Duration(milliseconds: 60));
    final mid = halos();
    await tester.pumpAndSettle();
    final to = halos();
    expect(from, hasLength(to.length));
    var moved = 0;
    for (var i = 0; i < from.length; i++) {
      if (from[i] == to[i]) continue;
      moved++;
      expectWithinLevel(
        mid[i],
        oklabLerp(from[i], to[i], webStandard.transform(.5)),
        reason: 'halo $i',
      );
    }
    expect(moved, greaterThan(0), reason: 'the halo never changed colour');
  });

  testWidgets('reduced motion keeps the progress width travel on Android', (
    tester,
  ) async {
    Widget bar(double v) => _app(
      SizedBox(width: 300, child: CloudyProgress(value: v)),
      platform: TargetPlatform.android,
      reduce: true,
    );
    await tester.pumpWidget(bar(.2));
    await tester.pumpAndSettle();
    List<double> widths() => [
      for (final e
          in find
              .descendant(
                of: find.byType(CloudyProgress),
                matching: find.byType(DecoratedBox),
              )
              .evaluate())
        (e.renderObject! as RenderBox).size.width,
    ];
    final from = widths();
    await tester.pumpWidget(bar(.8));
    await tester.pump(const Duration(milliseconds: 130));
    final mid = widths();
    await tester.pumpAndSettle();
    final to = widths();
    var moved = 0;
    for (var i = 0; i < from.length; i++) {
      if (from[i] == to[i]) continue;
      moved++;
      // the web's cubic over --dur-far (260ms), half way: no spring
      expect(
        mid[i],
        closeTo(from[i] + (to[i] - from[i]) * webStandard.transform(.5), 0.5),
        reason: 'bar $i',
      );
    }
    expect(moved, greaterThan(0), reason: 'no width moved');
  });
}
