// The shut CloudySelect trigger's edge and focus halo tint on the web's
// `.input` transition (`border-color` and `box-shadow`, `--dur-tint` 120ms on
// `--ease`), reduced motion included (its block leaves `.input` alone); open
// and closing, `.select:is(.open, .closing) > .select-trigger` sets
// `transition: none`, so the fold stays the one clock.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/select.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The web's `--ease`, typed from tokens.css, not read off the package.
const Cubic _ease = Cubic(0.2, 0, 0, 1);

// Half of `--dur-tint`.
const Duration _half = Duration(milliseconds: 60);

const CloudyPalette p = cloudyMocha;

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Center(child: child),
    ),
  ),
);

void _noPick(String value) {}

CloudySelect<String> _sel({FocusNode? focusNode, bool invalid = false}) =>
    CloudySelect<String>(
      value: 'Production',
      options: const [
        CloudySelectOption(value: 'Production', label: 'Production'),
        CloudySelectOption(value: 'Staging', label: 'Staging'),
      ],
      onChanged: _noPick,
      invalid: invalid,
      focusNode: focusNode,
    );

final Finder _box = find.byKey(const ValueKey('cloudySelectTriggerBox'));

CloudySelectBorderPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('cloudySelectTriggerBorder')),
            )
            .foregroundPainter!
        as CloudySelectBorderPainter;

Color _edge(WidgetTester tester) => _painter(tester).sides.top.color;

Color _seam(WidgetTester tester) => _painter(tester).sides.bottom.color;

BoxShadow? _halo(WidgetTester tester) {
  final shadows =
      (tester.widget<Container>(_box).decoration! as BoxDecoration).boxShadow;
  return shadows == null || shadows.isEmpty ? null : shadows.single;
}

double _spread(WidgetTester tester) => _halo(tester)?.spreadRadius ?? 0;

/// The fold's seal, read off the seam corners it rounds.
double _seal(WidgetTester tester) =>
    ((tester.widget<Container>(_box).decoration! as BoxDecoration).borderRadius!
            as BorderRadius)
        .bottomLeft
        .x /
    CloudyRadii.r1;

/// [actual] within a quarter of an 8-bit level of `lerp(a, b, ease(t))` per
/// channel.
void _expectMix(Color actual, Color a, Color b, double t, {String? reason}) =>
    _expectLerp(actual, a, b, _ease.transform(t), reason: reason);

/// [actual] within a quarter of an 8-bit level of `lerp(a, b, t)` per channel.
void _expectLerp(Color actual, Color a, Color b, double t, {String? reason}) {
  final want = Color.lerp(a, b, t)!;
  for (final (got, exp, name) in [
    (actual.r, want.r, 'r'),
    (actual.g, want.g, 'g'),
    (actual.b, want.b, 'b'),
    (actual.a, want.a, 'a'),
  ]) {
    expect(
      got,
      closeTo(exp, 0.25 / 255),
      reason: '${reason ?? ''} channel $name: $actual vs $want',
    );
  }
}

void main() {
  testWidgets('hover tints the shut edge over 120ms on the ease, both ways', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sel()));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_box));
    await tester.pump();
    expect(_edge(tester), p.line, reason: 'the tint starts from the rest edge');
    await tester.pump(_half);
    _expectMix(_edge(tester), p.line, p.surface3, 0.5, reason: 'edge in');
    _expectMix(_seam(tester), p.line, p.surface3, 0.5, reason: 'seam in');
    await tester.pump(_half);
    expect(_edge(tester), p.surface3);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(_half);
    _expectMix(_edge(tester), p.surface3, p.line, 0.5, reason: 'edge out');
    await tester.pumpAndSettle();
    expect(_edge(tester), p.line);
    await mouse.removePointer();
  });

  testWidgets('focus tints the edge and grows the 3px halo over 120ms; blur '
      'shrinks it in the same colour', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_sel(focusNode: node)));
    node.requestFocus();
    await tester.pump();
    await tester.pump(_half);
    _expectMix(_edge(tester), p.line, p.accent, 0.5, reason: 'edge in');
    // `0 0 0 var(--ring) var(--ring-color)`: the spread runs 0 -> 3 and the
    // colour holds `--accent-line` throughout.
    expect(_spread(tester), closeTo(3 * _ease.transform(0.5), 0.01));
    expect(_halo(tester)!.color, p.accentLine);
    await tester.pumpAndSettle();
    expect(_edge(tester), p.accent);
    expect(_spread(tester), 3);

    // A settled tree schedules no frame on unfocus, so the focus manager's
    // microtask and the trigger's rebuild run after the first pump's turn:
    // the blur reaches the trigger on the second pump, where the tint starts.
    node.unfocus();
    await tester.pump();
    await tester.pump();
    expect(_edge(tester), p.accent, reason: 'the tint starts from the ring');
    await tester.pump(_half);
    _expectMix(_edge(tester), p.accent, p.line, 0.5, reason: 'edge out');
    expect(_spread(tester), closeTo(3 * (1 - _ease.transform(0.5)), 0.01));
    expect(_halo(tester)!.color, p.accentLine);
    await tester.pumpAndSettle();
    expect(_edge(tester), p.line);
    expect(_halo(tester), isNull);
  });

  testWidgets('turning invalid while focused tints the edge and the halo '
      'colour', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_sel(focusNode: node)));
    node.requestFocus();
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(_sel(focusNode: node, invalid: true)));
    await tester.pump(_half);
    _expectMix(_edge(tester), p.accent, p.danger, 0.5, reason: 'edge');
    final dangerRing = CloudyMix.tint(p.danger, 0.30, p.glassGround, p);
    _expectMix(_halo(tester)!.color, p.accentLine, dangerRing, 0.5);
    expect(_spread(tester), 3);
    await tester.pumpAndSettle();
    expect(_edge(tester), p.danger);
    expect(_halo(tester)!.color, dangerRing);
  });

  testWidgets('reduced motion keeps the tint (the web reduces no `.input` '
      'transition)', (tester) async {
    await tester.pumpWidget(_app(_sel(), reduce: true));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_box));
    await tester.pump();
    await tester.pump(_half);
    _expectMix(_edge(tester), p.line, p.surface3, 0.5);
    await tester.pumpAndSettle();
    expect(_edge(tester), p.surface3);
    await mouse.removePointer();
  });

  // Guards: open and closing run on the fold alone (`transition: none`), so a
  // tint clock must neither lag the open costume nor replay at the close.
  testWidgets('opening mid-tint drops the tint: the open frame reads the '
      'fold costume', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_sel(focusNode: node)));
    node.requestFocus();
    await tester.pump();
    await tester.pump(_half);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    // The fold has not moved yet, so the seal is 1 and every edge is the
    // focused closed edge, whole.
    expect(_edge(tester), p.accent);
    expect(_seam(tester), p.accent);
    expect(_spread(tester), 3);
    await tester.pumpAndSettle();
    expect(_seam(tester), p.line);
  });

  testWidgets('a pointer open from rest shows the accent on its first frame', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_sel()));
    await tester.tap(_box);
    await tester.pump();
    expect(_edge(tester), p.accent);
    await tester.pumpAndSettle();
  });

  testWidgets('the close lands where the fold left it and nothing replays', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_sel(focusNode: node)));
    node.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    // Sample every 4ms through the close and past it: the trigger stays
    // focused, so the outline's three sides never leave the accent, and once
    // the halo is back at 3 it stays there.
    var settled = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 4));
      expect(_edge(tester), p.accent, reason: 'frame $i');
      final spread = _spread(tester);
      if (settled) expect(spread, 3, reason: 'frame $i replayed');
      if (spread == 3) settled = true;
    }
    expect(settled, isTrue);
    expect(_seam(tester), p.accent);
  });

  testWidgets("the OS's disable-animations flag keeps the tint's 120ms", (
    tester,
  ) async {
    // The flag reaches the trigger through MediaQuery and, separately, scales
    // every `AnimationBehavior.normal` controller by 0.05.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Center(child: _sel()),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_box));
    await tester.pump();
    await tester.pump(_half);
    _expectMix(_edge(tester), p.line, p.surface3, 0.5);
    await tester.pumpAndSettle();
    await mouse.removePointer();
  });

  // Focus leaving while the select closes changes the closed target mid-fold:
  // the web's `transition: none` lands it on the frame, so every frame of the
  // close reads the fold costume over the new target, and nothing tints after
  // the fold comes to rest.
  for (final reduce in [false, true]) {
    for (final late in [false, true]) {
      final how = late ? 'unfocused 40ms into the close' : 'Tab';
      testWidgets('focus leaving during the close: $how'
          '${reduce ? ', reduced motion' : ''}', (tester) async {
        final node = FocusNode();
        final other = FocusNode();
        addTearDown(node.dispose);
        addTearDown(other.dispose);
        await tester.pumpWidget(
          _app(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sel(focusNode: node),
                Focus(
                  focusNode: other,
                  child: const SizedBox(width: 10, height: 10),
                ),
              ],
            ),
            reduce: reduce,
          ),
        );
        node.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(_seam(tester), p.line, reason: 'open');

        await tester.sendKeyEvent(
          late ? LogicalKeyboardKey.escape : LogicalKeyboardKey.tab,
        );
        var left = !late;
        var since = 0;
        var checked = 0;
        var midSeal = 0;
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 4));
          // 40ms in: before the close's last 28.6% (the seal window) at full
          // motion, and part-way through the linear seal under reduced motion
          // (72ms), so the frames after it still read the fold.
          if (!left && i == 9) {
            node.unfocus();
            left = true;
            since = 0;
            continue;
          }
          if (!left) continue;
          since++;
          // The frame focus leaves on still built with focus; from the next
          // one on, the closed target is the rest edge with no halo.
          if (since < 2) continue;
          final s = _seal(tester);
          _expectLerp(
            _edge(tester),
            p.accent,
            p.line,
            s,
            reason: 'frame $i, seal $s',
          );
          expect(_spread(tester), 0, reason: 'frame $i');
          // A seal-0 frame binds nothing: both costumes read the open one.
          if (s > 0) checked++;
          if (s > 0 && s < 1) midSeal++;
        }
        expect(node.hasFocus, isFalse);
        expect(checked, greaterThan(10));
        expect(midSeal, greaterThan(0), reason: 'a frame inside the seal');
        expect(_seal(tester), 1, reason: 'the fold came to rest');
        expect(_edge(tester), p.line);
      });
    }
  }

  // The close's last frame: a blur arriving there reaches the trigger on the
  // frame the fold rests, which must land it as the fold's frames do, never
  // start a tint from the focused ring.
  for (final reduce in [false, true]) {
    testWidgets("focus leaving on the close's last frame lands on the rest "
        'frame'
        '${reduce ? ', reduced motion' : ''}', (tester) async {
      final node = FocusNode();
      final other = FocusNode();
      addTearDown(node.dispose);
      addTearDown(other.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _sel(focusNode: node),
              Focus(
                focusNode: other,
                child: const SizedBox(width: 10, height: 10),
              ),
            ],
          ),
          reduce: reduce,
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      // Full motion's only 4ms frame inside the seal window; reduced motion's
      // last linear step.
      final floor = reduce ? 0.9 : 0.0;
      var guard = 0;
      while (!(_seal(tester) > floor && _seal(tester) < 1)) {
        await tester.pump(const Duration(milliseconds: 4));
        expect(++guard, lessThan(60), reason: 'never reached the seal window');
      }
      node.unfocus();
      await tester.pump(const Duration(milliseconds: 4));
      expect(_seal(tester), 1, reason: 'the blur lands as the fold rests');
      for (var i = 0; i < 40; i++) {
        expect(_halo(tester), isNull, reason: 'frame $i');
        expect(_edge(tester), p.line, reason: 'frame $i');
        await tester.pump(const Duration(milliseconds: 4));
      }
    });
  }
}
