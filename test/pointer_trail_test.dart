// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPointerTrail: the comet and the halo, read off the rendered pixels.
//
// Every expected pixel comes from the token colours and the web's own blend
// formulas (W3C compositing, separable modes, sRGB bytes), never from the
// painter: screen B(cb, cs) = cb + cs - cb * cs, darken B(cb, cs) =
// min(cb, cs), then source-over at the halo's alpha. At 15px from the
// pointer the halo's gradient holds the ink at full stop alpha, so the alpha
// there is the theme's peak.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';

const ValueKey<String> _probe = ValueKey('probe');

Widget _app({
  required Widget home,
  Brightness brightness = Brightness.dark,
  bool trail = true,
  bool router = false,
  bool forceMotion = false,
  TargetPlatform platform = TargetPlatform.macOS,
}) {
  Widget build(BuildContext context, ThemeData theme) => MaterialApp(
    theme: theme.copyWith(platform: platform),
    builder: trail
        ? (context, child) => forceMotion
              ? MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: false),
                  child: CloudyPointerTrail(child: child!),
                )
              : CloudyPointerTrail(child: child!)
        : null,
    home: home,
  );
  return RepaintBoundary(
    key: _probe,
    child: router
        ? CloudyHitAreaRouter(
            child: Builder(
              builder: (context) =>
                  build(context, buildCloudyTheme(brightness: brightness)),
            ),
          )
        : Builder(
            builder: (context) =>
                build(context, buildCloudyTheme(brightness: brightness)),
          ),
  );
}

class _Snapshot {
  /// Constructs a snapshot of [bytes], RGBA rows [width] pixels wide.
  // ignore: unnecessary_type_name_in_constructor
  _Snapshot(this.bytes, this.width);

  final ByteData bytes;
  final int width;

  List<int> at(int x, int y) {
    final i = (y * width + x) * 4;
    return [bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2)];
  }
}

Future<_Snapshot> _snap(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_probe),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    final width = image.width;
    image.dispose();
    return _Snapshot(bytes!, width);
  }))!;
}

List<int> _rgb(Color c) {
  final argb = c.toARGB32();
  return [(argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF];
}

Future<TestGesture> _mouse(WidgetTester tester, Offset at) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: at);
  addTearDown(gesture.removePointer);
  return gesture;
}

// A stroke of [steps] moves from [from] to [to], one 16ms frame apart.
Future<void> _stroke(
  WidgetTester tester,
  TestGesture gesture,
  Offset from,
  Offset to, {
  int steps = 10,
}) async {
  for (var i = 0; i <= steps; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
}

// Two frames pass before a halo change starts to move: the frame the change
// paints, whose post-frame pass picks the halo's direction, and the
// animation's first tick, at zero. [then] runs after both.
Future<void> _haloAfter(WidgetTester tester, Duration then) async {
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(then);
}

// The engine dithers gradients, so a pixel under the halo lands within one
// level of the formula; an unchanged channel stays exact.
Matcher _level(List<int> expected) => predicate<List<int>>(
  (got) =>
      [for (var i = 0; i < 3; i++) (got[i] - expected[i]).abs() <= 1]
          .every((ok) => ok),
  'within one level of $expected',
);

double _contrast(List<int> a, List<int> b) {
  double lum(List<int> c) =>
      Color.fromARGB(255, c[0], c[1], c[2]).computeLuminance();
  final la = lum(a);
  final lb = lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const from = Offset(100.5, 300.5);
  const to = Offset(300.5, 300.5);

  group('the comet', () {
    testWidgets('a mouse stroke paints the comet; its head is the token', (
      tester,
    ) async {
      await tester.pumpWidget(_app(home: const Scaffold()));
      final gesture = await _mouse(tester, const Offset(10, 10));
      await _stroke(tester, gesture, from, to);
      final snap = await _snap(tester);
      expect(snap.at(300, 300), _rgb(cloudyCursorDark.comet));
      expect(snap.at(280, 300), isNot(_rgb(cloudyMocha.bg)));
    });

    testWidgets('the same stroke from a finger paints nothing', (tester) async {
      await tester.pumpWidget(_app(home: const Scaffold()));
      final finger = await tester.createGesture();
      await finger.down(from);
      for (var i = 1; i <= 10; i++) {
        await finger.moveTo(Offset.lerp(from, to, i / 10)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final snap = await _snap(tester);
      await finger.up();
      expect(snap.at(300, 300), _rgb(cloudyMocha.bg));
      expect(snap.at(280, 300), _rgb(cloudyMocha.bg));
    });

    testWidgets('reduced motion paints nothing', (tester) async {
      osRemoveAnimations(tester);
      await tester.pumpWidget(_app(home: const Scaffold()));
      final gesture = await _mouse(tester, const Offset(10, 10));
      await _stroke(tester, gesture, from, to);
      final snap = await _snap(tester);
      expect(snap.at(300, 300), _rgb(cloudyMocha.bg));
      expect(snap.at(280, 300), _rgb(cloudyMocha.bg));
    });

    testWidgets('it parks: frames stop once the 260ms tail drains', (
      tester,
    ) async {
      await tester.pumpWidget(_app(home: const Scaffold()));
      final gesture = await _mouse(tester, const Offset(10, 10));
      await _stroke(tester, gesture, from, to);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.binding.hasScheduledFrame, isTrue);
      expect((await _snap(tester)).at(300, 300), isNot(_rgb(cloudyMocha.bg)));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect((await _snap(tester)).at(300, 300), _rgb(cloudyMocha.bg));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('it re-reads its colour on a theme swap', (tester) async {
      await tester.pumpWidget(_app(home: const Scaffold()));
      final gesture = await _mouse(tester, const Offset(10, 10));
      await _stroke(tester, gesture, from, to);
      expect((await _snap(tester)).at(300, 300), _rgb(cloudyCursorDark.comet));
      await tester.pumpWidget(
        _app(home: const Scaffold(), brightness: Brightness.light),
      );
      await tester.pumpAndSettle();
      await _stroke(tester, gesture, to, from);
      expect((await _snap(tester)).at(100, 300), _rgb(cloudyCursorLight.comet));
    });

    testWidgets('CloudyThemeBuilder installs it, in its own brightness', (
      tester,
    ) async {
      for (final (brightness, comet) in [
        (Brightness.dark, cloudyCursorDark.comet),
        (Brightness.light, cloudyCursorLight.comet),
      ]) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: _probe,
            child: CloudyThemeBuilder(
              brightness: brightness,
              builder: (context, theme) =>
                  MaterialApp(theme: theme, home: const Scaffold()),
            ),
          ),
        );
        final gesture = await _mouse(tester, const Offset(10, 10));
        await _stroke(tester, gesture, from, to);
        expect((await _snap(tester)).at(300, 300), _rgb(comet));
        await gesture.removePointer();
        await tester.pump(const Duration(seconds: 1));
      }
    });

    testWidgets("another window's mouse paints nothing here", (tester) async {
      await tester.pumpWidget(_app(home: const Scaffold()));
      Future<void> strokeIn(int viewId, int device) async {
        tester.binding.handlePointerEvent(
          PointerAddedEvent(
            viewId: viewId,
            device: device,
            kind: PointerDeviceKind.mouse,
            position: from,
          ),
        );
        for (var i = 0; i <= 10; i++) {
          tester.binding.handlePointerEvent(
            PointerHoverEvent(
              viewId: viewId,
              device: device,
              kind: PointerDeviceKind.mouse,
              position: Offset.lerp(from, to, i / 10)!,
            ),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      final own = tester.view.viewId;
      const other = 99;
      expect(own, isNot(other));
      await strokeIn(other, 9);
      expect((await _snap(tester)).at(300, 300), _rgb(cloudyMocha.bg));
      expect((await _snap(tester)).at(280, 300), _rgb(cloudyMocha.bg));
      // The same stroke in the trail's own view paints.
      await strokeIn(own, 8);
      expect((await _snap(tester)).at(300, 300), _rgb(cloudyCursorDark.comet));
      for (final (viewId, device) in [(other, 9), (own, 8)]) {
        tester.binding.handlePointerEvent(
          PointerRemovedEvent(
            viewId: viewId,
            device: device,
            kind: PointerDeviceKind.mouse,
            position: to,
          ),
        );
      }
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a trail under another trail paints once', (tester) async {
      await tester.pumpWidget(
        _app(home: const CloudyPointerTrail(child: Scaffold())),
      );
      final gesture = await _mouse(tester, const Offset(10, 10));
      await _stroke(tester, gesture, from, to);
      final snap = await _snap(tester);
      // The tail's faint segments composite twice when two trails paint.
      await tester.pumpWidget(_app(home: const Scaffold()));
      await tester.pump(const Duration(seconds: 1));
      await _stroke(tester, gesture, from, to);
      final single = await _snap(tester);
      for (var x = 200; x <= 300; x += 5) {
        expect(snap.at(x, 300), single.at(x, 300), reason: 'x $x');
      }
    });
  });

  group('the halo', () {
    const pad = Offset(0.5, 0.5);

    // Whether the halo shows around [target]'s centre after the pointer has
    // rested there past the show duration: 26px above the pointer, past the
    // control's own box and its hover tint, the pixel moved from what it was
    // before.
    Future<bool> showsOver(WidgetTester tester, Finder target) async {
      final rect = tester.getRect(target);
      final c = Offset(
        rect.center.dx.floorToDouble(),
        rect.center.dy.floorToDouble(),
      );
      final gesture = await _mouse(tester, const Offset(790, 590));
      await tester.pump(const Duration(seconds: 1));
      final before = (await _snap(tester)).at(c.dx.toInt(), c.dy.toInt() - 26);
      await gesture.moveTo(c + pad);
      await _haloAfter(tester, CloudyMotion.near);
      final after = (await _snap(tester)).at(c.dx.toInt(), c.dy.toInt() - 26);
      await gesture.removePointer();
      await tester.pump(const Duration(seconds: 1));
      return before.toString() != after.toString();
    }

    Widget board() => Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(40),
        child: Wrap(
          spacing: 60,
          runSpacing: 60,
          children: [
            // Material's own default off the web: `adaptiveClickable`
            // resolves the arrow, so no click hand and no halo.
            TextButton(
              key: const ValueKey('material default'),
              onPressed: () {},
              child: const Text('Open'),
            ),
            TextButton(
              key: const ValueKey('material click'),
              style: TextButton.styleFrom(
                enabledMouseCursor: SystemMouseCursors.click,
              ),
              onPressed: () {},
              child: const Text('Open'),
            ),
            CloudyButton(
              key: const ValueKey('cloudy button'),
              label: 'Deploy',
              onPressed: () {},
            ),
            const CloudyButton(
              key: ValueKey('cloudy button disabled'),
              label: 'Deploy',
              onPressed: null,
            ),
            // Resolved for no state, as the OS session resolves it: the hand.
            const MouseRegion(
              key: ValueKey('stateful click'),
              cursor: WidgetStateMouseCursor.clickable,
              child: SizedBox(width: 120, height: 60),
            ),
            const MouseRegion(
              key: ValueKey('region'),
              cursor: SystemMouseCursors.click,
              child: SizedBox(width: 120, height: 60),
            ),
            const SizedBox(
              key: ValueKey('field'),
              width: 160,
              child: TextField(),
            ),
            const MouseRegion(
              key: ValueKey('forbidden'),
              cursor: SystemMouseCursors.forbidden,
              child: SizedBox(width: 120, height: 60),
            ),
            const MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Padding(
                padding: EdgeInsets.all(30),
                child: MouseRegion(
                  key: ValueKey('forbidden inside click'),
                  cursor: SystemMouseCursors.forbidden,
                  child: SizedBox(width: 60, height: 60),
                ),
              ),
            ),
            const SizedBox(key: ValueKey('page'), width: 120, height: 60),
          ],
        ),
      ),
    );

    testWidgets('shows over the click cursor only', (tester) async {
      await tester.pumpWidget(_app(home: board()));
      Finder key(String k) => find.byKey(ValueKey(k));
      expect(await showsOver(tester, key('cloudy button')), isTrue);
      expect(await showsOver(tester, key('cloudy button disabled')), isFalse);
      expect(await showsOver(tester, key('material click')), isTrue);
      expect(await showsOver(tester, key('material default')), isFalse);
      expect(await showsOver(tester, key('region')), isTrue);
      expect(await showsOver(tester, key('stateful click')), isTrue);
      expect(await showsOver(tester, key('field')), isFalse);
      expect(await showsOver(tester, key('forbidden')), isFalse);
      expect(await showsOver(tester, key('forbidden inside click')), isFalse);
      expect(await showsOver(tester, key('page')), isFalse);
    });

    testWidgets('reaches the peak after the show duration, then leaves', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          brightness: Brightness.light,
          home: const Scaffold(
            body: Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: SizedBox(
                  key: ValueKey('target'),
                  width: 200,
                  height: 200,
                ),
              ),
            ),
          ),
        ),
      );
      final c = tester.getCenter(find.byKey(const ValueKey('target')));
      final x = c.dx.floor();
      final y = c.dy.floor() - 15;
      // darken over the light page at opacity o: the red channel sits above
      // the ink's 176, so it reads 239 + o * (176 - 239); at the 0.40 peak
      // 213.8, green 240 + 0.40 * (226 - 240) = 234.4, and blue 244 sits
      // under the ink's 255 and stays.
      int red(double opacity) => (239 + opacity * (176 - 239)).round();
      final gesture = await _mouse(tester, const Offset(5, 5));
      await gesture.moveTo(Offset(x + 0.5, c.dy.floor() + 0.5));
      // A quarter in, the opacity is the peak on --ease-out over --dur-near.
      await _haloAfter(tester, CloudyMotion.near ~/ 4);
      expect(
        (await _snap(tester)).at(x, y)[0],
        closeTo(red(0.40 * CloudyMotion.easeOut.transform(0.25)), 1),
      );
      await tester.pump(CloudyMotion.near - CloudyMotion.near ~/ 4);
      expect((await _snap(tester)).at(x, y), _level([214, 234, 244]));
      // Off the region, 20px right of it, the halo leaves where the pointer
      // now is, on --ease over --dur-out-near.
      await gesture.moveTo(Offset(x + 120.5, c.dy.floor() + 0.5));
      final right = x + 120;
      await _haloAfter(tester, CloudyMotion.outNear ~/ 2);
      expect(
        (await _snap(tester)).at(right, y)[0],
        closeTo(red(0.40 * (1 - CloudyMotion.standard.transform(0.5))), 1),
      );
      await tester.pump(CloudyMotion.outNear - CloudyMotion.outNear ~/ 2);
      expect((await _snap(tester)).at(right, y), _rgb(cloudyLatte.bg));
    });

    // An app forcing motion on over the OS remove-animations flag keeps the
    // trail, and the halo's show and leave run their whole length: at 5%
    // both are over before the samples.
    testWidgets('a forced-motion app keeps the whole show and leave under the '
        'OS flag', (tester) async {
      osRemoveAnimations(tester);
      await tester.pumpWidget(
        _app(
          brightness: Brightness.light,
          forceMotion: true,
          home: const Scaffold(
            body: Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: SizedBox(
                  key: ValueKey('target'),
                  width: 200,
                  height: 200,
                ),
              ),
            ),
          ),
        ),
      );
      final c = tester.getCenter(find.byKey(const ValueKey('target')));
      final x = c.dx.floor();
      final y = c.dy.floor() - 15;
      // As above: the red channel under darken at opacity o.
      int red(double opacity) => (239 + opacity * (176 - 239)).round();
      final gesture = await _mouse(tester, const Offset(5, 5));
      await gesture.moveTo(Offset(x + 0.5, c.dy.floor() + 0.5));
      await _haloAfter(tester, CloudyMotion.near ~/ 4);
      expect(
        (await _snap(tester)).at(x, y)[0],
        closeTo(red(0.40 * CloudyMotion.easeOut.transform(0.25)), 1),
      );
      await tester.pump(CloudyMotion.near - CloudyMotion.near ~/ 4);
      await gesture.moveTo(Offset(x + 120.5, c.dy.floor() + 0.5));
      final right = x + 120;
      await _haloAfter(tester, CloudyMotion.outNear ~/ 2);
      expect(
        (await _snap(tester)).at(right, y)[0],
        closeTo(red(0.40 * (1 - CloudyMotion.standard.transform(0.5))), 1),
      );
      await tester.pump(CloudyMotion.outNear);
    });

    testWidgets('follows what moves under a still pointer', (tester) async {
      final on = ValueNotifier(false);
      addTearDown(on.dispose);
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: Center(
              child: ValueListenableBuilder(
                valueListenable: on,
                builder: (context, value, _) => MouseRegion(
                  cursor: value ? SystemMouseCursors.click : MouseCursor.defer,
                  child: const SizedBox(
                    key: ValueKey('target'),
                    width: 200,
                    height: 200,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final c = tester.getCenter(find.byKey(const ValueKey('target')));
      final x = c.dx.floor();
      final y = c.dy.floor() - 15;
      final gesture = await _mouse(tester, const Offset(5, 5));
      await gesture.moveTo(Offset(x + 0.5, c.dy.floor() + 0.5));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(seconds: 1));
      // The pointer is still and the comet has parked: nothing moves now but
      // the region under it.
      expect(tester.binding.hasScheduledFrame, isFalse);
      final rest = (await _snap(tester)).at(x, y);
      expect(rest, _rgb(cloudyMocha.bg));
      on.value = true;
      await _haloAfter(tester, CloudyMotion.near);
      expect((await _snap(tester)).at(x, y), isNot(rest));
      on.value = false;
      await _haloAfter(tester, CloudyMotion.outNear);
      expect((await _snap(tester)).at(x, y), rest);
    });
  });

  group('pixel truth under the halo at its peak (cursor.md item 10)', () {
    // The pointer sits on a pixel centre; the samples sit 15px out from it,
    // one per surface: the page right, a card left, a --text-4 run above, an
    // accent fill below. Every box sits under one click region.
    const pointer = Offset(200.5, 200.5);
    const pageAt = (215, 200);
    const cardAt = (185, 200);
    const textAt = (200, 185);
    const accentAt = (200, 215);

    Widget scene(CloudyPalette p) => Scaffold(
      body: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Stack(
          children: [
            const SizedBox.expand(),
            Positioned(
              left: 150,
              top: 190,
              width: 45,
              height: 21,
              child: ColoredBox(color: p.surface1),
            ),
            Positioned(
              left: 195,
              top: 180,
              width: 11,
              height: 10,
              child: ColoredBox(color: p.text4),
            ),
            Positioned(
              left: 195,
              top: 211,
              width: 11,
              height: 10,
              child: ColoredBox(color: p.accent),
            ),
          ],
        ),
      ),
    );

    Future<_Snapshot> haloAtPeak(
      WidgetTester tester,
      Brightness brightness,
      CloudyPalette p,
    ) async {
      await tester.pumpWidget(_app(brightness: brightness, home: scene(p)));
      final gesture = await _mouse(tester, const Offset(5, 5));
      await gesture.moveTo(pointer);
      // Past the 260ms tail too: only the halo is left on screen.
      await _haloAfter(tester, const Duration(milliseconds: 300));
      return await _snap(tester);
    }

    // The ring's 12% hover fill, color-mix(in srgb, --accent 12%,
    // transparent) laid over the surface: the floor the peak is held to.
    List<int> ringFill(List<int> under, Color accent) {
      final a = _rgb(accent);
      return [
        for (var i = 0; i < 3; i++) (under[i] * 0.88 + a[i] * 0.12).round(),
      ];
    }

    // The worst pair, --text-4 on --surface-1, against the ring's 12% fill.
    // cursor.md's bound (tools/halo-bound.mjs) lays the halo and the fill
    // under the glyph only: 3.84:1 against 3.75:1 dark, off the unrounded
    // oklch values. The rendered pair also takes the halo over the glyph, as
    // it paints, against the fill over both.
    void expectHoldsFloor(_Snapshot snap, CloudyPalette p) {
      final text = _rgb(p.text4);
      final ground = snap.at(cardAt.$1, cardAt.$2);
      final fillGround = ringFill(_rgb(p.surface1), p.accent);
      expect(
        _contrast(text, ground),
        greaterThanOrEqualTo(_contrast(text, fillGround)),
        reason: 'halo under the glyph',
      );
      expect(
        _contrast(snap.at(textAt.$1, textAt.$2), ground),
        greaterThanOrEqualTo(_contrast(ringFill(text, p.accent), fillGround)),
        reason: 'halo over the glyph',
      );
    }

    testWidgets('dark screen: no channel decreases, by the screen formula', (
      tester,
    ) async {
      const p = cloudyMocha;
      final snap = await haloAtPeak(tester, Brightness.dark, p);
      final ink = _rgb(cloudyCursorDark.haloInk);
      const peak = 0.08;
      List<int> screen(Color under) {
        final d = _rgb(under);
        return [
          for (var i = 0; i < 3; i++)
            (d[i] + peak * ink[i] * (255 - d[i]) / 255).round(),
        ];
      }

      for (final (at, under) in [
        (pageAt, p.bg),
        (cardAt, p.surface1),
        (textAt, p.text4),
        (accentAt, p.accent),
      ]) {
        final got = snap.at(at.$1, at.$2);
        final was = _rgb(under);
        for (var i = 0; i < 3; i++) {
          expect(got[i], greaterThanOrEqualTo(was[i]), reason: '$at ch $i');
        }
        expect(got, _level(screen(under)), reason: '$at');
      }
      // The hollow centre and past the 46px edge stay untouched.
      expect(snap.at(200, 200), _rgb(p.bg));
      expect(snap.at(250, 200), _rgb(p.bg));
      expectHoldsFloor(snap, p);
    });

    testWidgets('light darken: the accent fill and the blue channel stay, '
        'the rest moves toward the ink', (tester) async {
      const p = cloudyLatte;
      final snap = await haloAtPeak(tester, Brightness.light, p);
      final ink = _rgb(cloudyCursorLight.haloInk);
      const peak = 0.40;
      List<int> darken(Color under) {
        final d = _rgb(under);
        return [
          for (var i = 0; i < 3; i++)
            (d[i] + peak * (math.min(d[i], ink[i]) - d[i])).round(),
        ];
      }

      for (final (at, under) in [
        (pageAt, p.bg),
        (cardAt, p.surface1),
        (textAt, p.text4),
      ]) {
        expect(snap.at(at.$1, at.$2), _level(darken(under)), reason: '$at');
      }
      // Darker than the ink on every channel: left exactly as it is.
      expect(snap.at(accentAt.$1, accentAt.$2), _rgb(p.accent));
      // A white page keeps its blue channel across the whole ring.
      for (final r in [15, 20, 26, 32, 39, 44]) {
        expect(snap.at(200 + r, 200)[2], _rgb(p.bg)[2], reason: 'r $r');
      }
      expect(snap.at(200, 200), _rgb(p.bg));
      expect(snap.at(250, 200), _rgb(p.bg));
      expectHoldsFloor(snap, p);
    });
  });

  group('taps pass through', () {
    testWidgets('a tap lands on the control under the trail', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: Center(
              child: CloudyButton(label: 'Save', onPressed: () => taps++),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CloudyButton));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('a routed tap in the Android ring still reaches the control', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          router: true,
          platform: TargetPlatform.android,
          home: Scaffold(
            body: Center(
              child: CloudyButton(
                label: 'Save',
                size: CloudyButtonSize.sm,
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(CloudyButton));
      expect(box.height, lessThan(48));
      // Inside the 48dp ring, outside the box.
      await tester.tapAt(Offset(box.center.dx, box.top - 1));
      await tester.pump();
      expect(taps, 1);
    });
  });
}
