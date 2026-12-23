// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTooltip pins, from the web: `.tooltip` / `.tooltip-wrap` in
// components.css, `initTooltip` in ui.js, overlays.md §Tooltip. The tip is
// opaque surface1 plus the float shadow and its --lit-2 edge (the locked
// override: never glass), r1,
// 5px / 10px padding, 400 12/1.4 in text2, max-content capped at 240px. Hover
// opens it after 300ms of intent, keyboard focus at once, the first touch at
// once; a press outside, blur or Escape closes it. Centred on the trigger,
// clamped 8px inside the viewport, 8px above it, flipped below when the top is
// too near and the bottom has room; the placement is read once at open and the
// tip rides the trigger after. Entrance out of the trigger's side (4px,
// scale 0.98) over 180ms decelerating; exit 4px back toward it (scale 0.99)
// over 108ms; reduced motion keeps the fades. The trigger keeps its label and
// the tip is its description.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const _short = 'Copy api key';
const _long =
    'Copies the api key to the clipboard so a deploy script can read it';

final Finder _tip = find.byKey(const ValueKey('cloudyTooltip'));
final Finder _trigger = find.byType(CloudyButton);

Widget _app({
  required FocusNode node,
  Offset at = const Offset(300, 300),
  String message = _short,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
  TargetPlatform platform = TargetPlatform.macOS,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Stack(
        children: [
          Positioned(
            left: at.dx,
            top: at.dy,
            child: CloudyTooltip(
              message: message,
              child: CloudyButton(
                label: 'Copy',
                focusNode: node,
                onPressed: () {},
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

Future<FocusNode> _pump(
  WidgetTester tester, {
  Offset at = const Offset(300, 300),
  String message = _short,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
  TargetPlatform platform = TargetPlatform.macOS,
}) async {
  final node = FocusNode();
  addTearDown(node.dispose);
  await tester.pumpWidget(
    _app(
      node: node,
      at: at,
      message: message,
      brightness: brightness,
      reduceMotion: reduceMotion,
      platform: platform,
    ),
  );
  return node;
}

/// Keyboard focus on [node]: opens the tip at once.
Future<void> _keyboardFocus(WidgetTester tester, FocusNode node) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  node.requestFocus();
  await tester.pump();
}

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: _tip, matching: find.byType(Opacity)).first,
    )
    .opacity;

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  testWidgets('the tip is opaque surface1, r1, the lit-2 edge, 5 / 10, text2 '
      'at 12/1.4', (tester) async {
    for (final (brightness, p, lit) in [
      // `.popover`'s `--elev-float` opens on `--lit-2`, by hand from
      // tokens.css: dark `inset 0 1px 0 0 oklch(1 0 0 / 0.100)`, a top edge;
      // light `inset 0 -1px 0 0 oklch(0.55 0.03 275 / 0.145)` = rgb(108 113
      // 132) at 37/255, a bottom edge.
      (
        Brightness.dark,
        cloudyMocha,
        const Border(top: BorderSide(color: Color(0x1AFFFFFF))),
      ),
      (
        Brightness.light,
        cloudyLatte,
        const Border(bottom: BorderSide(color: Color(0x256C7184))),
      ),
    ]) {
      final node = await _pump(tester, brightness: brightness);
      await _keyboardFocus(tester, node);
      await tester.pumpAndSettle();
      final box = tester.widget<Container>(_tip);
      final deco = box.decoration! as BoxDecoration;
      expect(deco.color, p.surface1);
      // `.tooltip { border-radius: var(--r-1) }`, `--r-1: 12px`.
      expect(deco.borderRadius, BorderRadius.circular(12));
      expect(deco.boxShadow, p.elevFloat);
      expect(deco.border, lit, reason: brightness.name);
      // An inset shadow takes no layout: the text sits 5px in and the tip is
      // 10px taller than it, edge or not.
      final text = find.text(_short);
      expect(
        tester.getTopLeft(text).dy - tester.getTopLeft(_tip).dy,
        5,
        reason: brightness.name,
      );
      expect(
        tester.getSize(_tip).height - tester.getSize(text).height,
        10,
        reason: brightness.name,
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        box.padding,
        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      );
      final style = tester.widget<Text>(find.text(_short)).style!;
      expect(style.fontSize, 12);
      expect(style.height, 1.4);
      expect(style.fontWeight, FontWeight.w400);
      expect(style.color, p.text2);
      node.unfocus();
      await tester.pumpAndSettle();
    }
  });

  test('the opaque pair clears 4.5:1 on surface1 in both themes', () {
    // components.css `.tooltip`: "7.30 / 8.36 where the material is opaque",
    // re-measured: node tools/contrast.mjs "oklch(0.800 0.030 280)"
    // "oklch(0.300 0.024 280)" -> 7.30:1; "oklch(0.420 0.020 275)"
    // "oklch(0.995 0.003 275)" -> 8.36:1.
    expect(
      _contrast(cloudyMocha.text2, cloudyMocha.surface1),
      closeTo(7.30, 0.06),
    );
    expect(
      _contrast(cloudyLatte.text2, cloudyLatte.surface1),
      closeTo(8.36, 0.06),
    );
    expect(
      _contrast(cloudyMocha.text2, cloudyMocha.surface1),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(cloudyLatte.text2, cloudyLatte.surface1),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('the tip sizes to its text, capped at 240px', (tester) async {
    var node = await _pump(tester);
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    final text = tester.getSize(find.text(_short));
    expect(tester.getSize(_tip), Size(text.width + 20, text.height + 10));
    expect(text.width, lessThan(220));
    node.unfocus();
    await tester.pumpAndSettle();
    node = await _pump(tester, message: _long);
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    expect(tester.getSize(_tip).width, 240);
    // Two lines at least: the sentence wraps inside the cap.
    expect(
      tester.getSize(find.text(_long)).height,
      greaterThan(12 * 1.4 * 1.5),
    );
  });

  testWidgets('hover opens it after 300ms of intent; leaving closes it', (
    tester,
  ) async {
    await _pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(_trigger));
    await tester.pump(const Duration(milliseconds: 299));
    expect(_tip, findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(_tip, findsOneWidget);
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    // The exit completes on the first frame past its 108ms.
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_tip, findsNothing);
  });

  testWidgets('a pass across the trigger under 300ms opens nothing', (
    tester,
  ) async {
    await _pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(_trigger));
    await tester.pump(const Duration(milliseconds: 200));
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_tip, findsNothing);
  });

  testWidgets('the first touch opens it; a press elsewhere closes it', (
    tester,
  ) async {
    await _pump(tester);
    final touch = await tester.startGesture(tester.getCenter(_trigger));
    await tester.pump();
    expect(_tip, findsOneWidget);
    await touch.up();
    await tester.pumpAndSettle();
    // A press on the tip itself keeps it.
    final onTip = await tester.startGesture(tester.getCenter(_tip));
    await onTip.up();
    await tester.pumpAndSettle();
    expect(_tip, findsOneWidget);
    await tester.tapAt(const Offset(20, 580));
    await tester.pumpAndSettle();
    expect(_tip, findsNothing);
  });

  testWidgets('keyboard focus opens it at once; blur and Escape close it', (
    tester,
  ) async {
    final node = await _pump(tester);
    await _keyboardFocus(tester, node);
    expect(_tip, findsOneWidget);
    await tester.pumpAndSettle();
    node.unfocus();
    await tester.pumpAndSettle();
    expect(_tip, findsNothing);
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(_tip, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_tip, findsNothing);
    expect(node.hasFocus, isTrue);
  });

  testWidgets('a pointer focus is not a show condition', (tester) async {
    final node = await _pump(tester);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    expect(_tip, findsNothing);
  });

  testWidgets('it centres 8px above the trigger', (tester) async {
    final node = await _pump(tester);
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    final trigger = tester.getRect(_trigger);
    final tip = tester.getRect(_tip);
    expect(tip.bottom, trigger.top - 8);
    expect(
      tip.left,
      // ui.js rounds with Math.round: half up, toward positive infinity.
      trigger.left + ((trigger.width - tip.width) / 2 + 0.5).floorToDouble(),
    );
  });

  testWidgets('it clamps 8px inside the viewport at both edges', (
    tester,
  ) async {
    // The default test window is 800x600.
    var node = await _pump(tester, at: const Offset(0, 300), message: _long);
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    expect(tester.getRect(_tip).left, 8);
    node.unfocus();
    await tester.pumpAndSettle();
    final width = tester.getSize(_trigger).width;
    node = await _pump(tester, at: Offset(800 - width, 300), message: _long);
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    // The clamp lands the tip's left at 800 - 8 - width from the trigger's
    // left, rounded to a whole pixel off the trigger as ui.js rounds it.
    final trigger = tester.getRect(_trigger);
    final tip = tester.getRect(_tip);
    expect(
      tip.left,
      trigger.left + (800 - 8 - tip.width - trigger.left + 0.5).floorToDouble(),
    );
    expect(tip.right, closeTo(800 - 8, 0.5));
  });

  testWidgets('it flips below when the top is too near', (tester) async {
    final node = await _pump(tester, at: const Offset(300, 10));
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    expect(tester.getRect(_tip).top, tester.getRect(_trigger).bottom + 8);
  });

  testWidgets('it stays above when the bottom has no room either', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 60);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final node = await _pump(tester, at: const Offset(300, 10));
    await _keyboardFocus(tester, node);
    await tester.pumpAndSettle();
    expect(tester.getRect(_tip).bottom, tester.getRect(_trigger).top - 8);
  });

  testWidgets('above, it rises in from the trigger and sinks back out', (
    tester,
  ) async {
    final node = await _pump(tester);
    await _keyboardFocus(tester, node);
    expect(_opacity(tester), 0);
    final first = tester.getRect(_tip);
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester), greaterThan(0.5));
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester), 1);
    final settled = tester.getRect(_tip);
    expect(first.center.dy - settled.center.dy, 4);
    expect(first.width / settled.width, closeTo(0.98, 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    expect(_opacity(tester), 0);
    final last = tester.getRect(_tip);
    expect(last.center.dy - settled.center.dy, 4);
    expect(last.width / settled.width, closeTo(0.99, 1e-9));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_tip, findsNothing);
  });

  testWidgets('android: the rise and the scale ride the fast spring, the fade '
      'keeps 180ms; the exit keeps the web curve', (tester) async {
    final node = await _pump(tester, platform: TargetPlatform.android);
    await _keyboardFocus(tester, node);
    final seen = <(Duration, Rect, double)>[];
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      seen.add((elapsed, tester.getRect(_tip), _opacity(tester)));
    }
    await tester.pumpAndSettle();
    final settled = tester.getRect(_tip);
    for (final (at, tip, opacity) in seen) {
      final x = springAt(m3Fast, at);
      final ms = at.inMilliseconds;
      expect(
        opacity,
        closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-6),
        reason: 'opacity at ${ms}ms',
      );
      expect(
        tip.center.dy - settled.center.dy,
        closeTo(4 * (1 - x), 1e-6),
        reason: 'rise at ${ms}ms',
      );
      expect(
        tip.width / settled.width,
        closeTo(0.98 + 0.02 * x, 1e-6),
        reason: 'scale at ${ms}ms',
      );
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 54));
    final e = webStandard.transform(0.5);
    expect(_opacity(tester), closeTo(1 - e, 1e-6));
    expect(
      tester.getRect(_tip).center.dy - settled.center.dy,
      closeTo(4 * e, 1e-6),
    );
  });

  testWidgets('below, it settles in from the trigger and lifts back out', (
    tester,
  ) async {
    final node = await _pump(tester, at: const Offset(300, 10));
    await _keyboardFocus(tester, node);
    final first = tester.getRect(_tip);
    await tester.pumpAndSettle();
    final settled = tester.getRect(_tip);
    expect(first.center.dy - settled.center.dy, closeTo(-4, 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear);
    expect(
      tester.getRect(_tip).center.dy - settled.center.dy,
      closeTo(-4, 1e-9),
    );
  });

  for (final os in [false, true]) {
    testWidgets('reduced motion keeps the fades and drops the moves'
        '${os ? ' (the OS flag)' : ''}', (tester) async {
      if (os) osRemoveAnimations(tester);
      final node = await _pump(tester, reduceMotion: true);
      await _keyboardFocus(tester, node);
      final first = tester.getRect(_tip);
      expect(_opacity(tester), 0);
      await tester.pump(const Duration(milliseconds: 90));
      expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
      expect(tester.getRect(_tip), first);
      await tester.pumpAndSettle();
      expect(tester.getRect(_tip), first);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
      expect(tester.getRect(_tip), first);
    });
  }

  // The tip against its settled rect: the travel off its rest (the tip sits
  // above the trigger, so down is toward it) and the scale about its centre.
  Map<String, double> pose(WidgetTester tester, Rect rest) {
    final rect = tester.getRect(_tip);
    return {
      'opacity': _opacity(tester),
      'dy': rect.center.dy - rest.center.dy,
      'scale': rect.width / rest.width,
    };
  }

  const atRest = {'opacity': 1.0, 'dy': 0.0, 'scale': 1.0};

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('a close 60ms into the entrance leaves from the pose on '
        'screen (${platform.name})', (tester) async {
      final node = await _pump(tester, platform: platform);
      await _keyboardFocus(tester, node);
      await tester.pumpAndSettle();
      final rest = tester.getRect(_tip);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_tip, findsNothing);
      // A fresh open, closed partway in.
      final touch = await tester.startGesture(tester.getCenter(_trigger));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final shown = pose(tester, rest);
      expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expectSamePose(pose(tester, rest), shown, when: 'on the close frame');
      // tooltip-out-top: 4px back toward the trigger at 0.99.
      await expectPoseRun(
        tester,
        () => pose(tester, rest),
        from: shown,
        to: const {'opacity': 0, 'dy': 4, 'scale': 0.99},
        share: exitShare,
        phase: 'exit',
      );
      expect(_tip, findsOneWidget);
      await touch.up();
      await tester.pumpAndSettle();
      expect(_tip, findsNothing);
    });

    testWidgets('a reopen 50ms into the exit carries on from the pose on '
        'screen (${platform.name})', (tester) async {
      final node = await _pump(tester, platform: platform);
      await _keyboardFocus(tester, node);
      await tester.pumpAndSettle();
      final rest = tester.getRect(_tip);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final shown = pose(tester, rest);
      expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
      final touch = await tester.startGesture(tester.getCenter(_trigger));
      await tester.pump();
      expectSamePose(pose(tester, rest), shown, when: 'on the reopen frame');
      await expectPoseRun(
        tester,
        () => pose(tester, rest),
        from: shown,
        to: atRest,
        share: entranceShare(platform),
        phase: 'entrance',
        steps: const [16, 44, 60],
      );
      await touch.up();
      await tester.pumpAndSettle();
      expectSamePose(pose(tester, rest), atRest, when: 'at rest');
    });
  }

  testWidgets('the tip rides the trigger when the page scrolls', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final node = FocusNode();
    addTearDown(node.dispose);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: ListView(
          controller: controller,
          children: [
            const SizedBox(height: 300),
            Center(
              child: CloudyTooltip(
                message: _short,
                child: CloudyButton(
                  label: 'Copy',
                  focusNode: node,
                  onPressed: () {},
                ),
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    final before = tester.getRect(_tip);
    controller.jumpTo(50);
    await tester.pump();
    expect(tester.getRect(_tip), before.shift(const Offset(0, -50)));
    expect(tester.getRect(_tip).bottom, tester.getRect(_trigger).top - 8);
  });

  testWidgets('the trigger keeps its label; the tip is its description', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    final data = tester.getSemantics(_trigger).getSemanticsData();
    expect(data.label, 'Copy');
    expect(data.tooltip, _short);
    handle.dispose();
  });

  testWidgets('the tooltip keeps the trigger at 44 on iOS and 48 on Android', (
    tester,
  ) async {
    // The coarse floor: the trigger draws 36 and the merged node keeps its
    // ring under the router, 44pt on iOS and 48dp on Android.
    final handle = tester.ensureSemantics();
    for (final (platform, guideline) in [
      (TargetPlatform.iOS, iOSTapTargetGuideline),
      (TargetPlatform.android, androidTapTargetGuideline),
    ]) {
      await tester.pumpWidget(
        routedApp(
          platform,
          CloudyTooltip(
            message: _short,
            child: CloudyButton(
              label: 'Copy',
              size: CloudyButtonSize.sm,
              onPressed: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_trigger).height, 36, reason: '$platform');
      await expectLater(tester, meetsGuideline(guideline));
    }
    handle.dispose();
  });

  testWidgets('a child holding two controls fails loudly in debug', (
    tester,
  ) async {
    // The web hangs `aria-describedby` on one trigger; two controls under
    // one tip would merge into one node with both labels.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Center(
          child: CloudyTooltip(
            message: _short,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(label: 'Alpha', onPressed: () {}),
                CloudyButton(label: 'Beta', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      (error as FlutterError).message,
      'CloudyTooltip wraps exactly one trigger.\n'
      'Its child holds 2 controls, which would merge into one node under one '
      'description.\n'
      'Wrap each control in its own CloudyTooltip.',
    );
    handle.dispose();
  });
}
