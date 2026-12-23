// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// As a surface the package opens comes up, on the root navigator or a nested
// one, every toast fades out on its scrim's own fade in, from the fade on
// screen, and no toast pixel paints anywhere while any such surface is up:
// through a page pushed over it, a second surface over it, a hand-over from
// one surface to the next. As the last one closes they fade back in on its
// scrim's fade out, where they rest. Each film reads every frame against the
// same run with no toast: the toast's own colour at that frame's share over
// what the bare run reads there, a toast that shows taking the tap at its
// close and a faded one none.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/toast_hold.dart';

/// One run's films, one per phase.
typedef _Films = List<List<Shot>>;

/// A scrim fading in from none (or out to none): the toast at the share of
/// it not up.
double _underTop(int frame, Shot shot) => 1 - shot.top;

/// Runs [script] in a fresh [app] with no toast, then again with 'T' at rest
/// before it starts; returns both runs' films, the toast's spots and its
/// colours there at rest.
Future<(_Films, _Films, List<Offset>, List<Color>)> _films(
  WidgetTester tester,
  Future<_Films> Function({required bool held}) script, {
  Widget? app,
}) async {
  await mountApp(tester, app: app);
  final bare = await script(held: false);
  await mountApp(tester, app: app);
  showToast(tester, 'T');
  await tester.pumpAndSettle();
  final spots = toastSpots(tester, 'T');
  final shot = await captureFrame(tester);
  final rest = [for (final spot in spots) colorAt(shot, spot)];
  final held = await script(held: true);
  return (bare, held, spots, rest);
}

/// A check that 'T' takes a tap at its close exactly while it shows, or
/// none for the bare run.
void Function(int, Shot)? _taps(
  WidgetTester tester,
  String phase, {
  required bool held,
  double Function(int frame, Shot shot) opacity = _underTop,
}) => held
    ? (f, shot) => expect(
        takesTap(tester, 'T'),
        opacity(f, shot) > 0,
        reason: 'the tap at $phase frame $f',
      )
    : null;

/// A check that 'T' takes no tap, or none for the bare run.
void Function(int, Shot)? _noTaps(
  WidgetTester tester,
  String phase, {
  required bool held,
}) => _taps(tester, phase, held: held, opacity: (_, _) => 0);

/// Expects some frame of [film] to show the toast part faded: the fade
/// played over frames, not in one.
void _expectMidFade(List<Shot> film, double Function(int, Shot) opacity) {
  final mids = [
    for (var f = 0; f < film.length; f++)
      if (opacity(f, film[f]) case final o when o > 0.05 && o < 0.95) o,
  ];
  expect(mids.length, greaterThan(2), reason: 'no frames mid-fade');
}

/// Pushes the page over the open surfaces with [push], films the push, the
/// covered time and the pop.
Future<_Films> _cover(
  WidgetTester tester, {
  required bool held,
  required Future<void> Function() push,
}) async {
  await push();
  final pushed = await shoot(
    tester,
    24,
    check: _noTaps(tester, 'push', held: held),
  );
  await tester.pump(const Duration(seconds: 1));
  final covered = await shoot(
    tester,
    3,
    check: _noTaps(tester, 'covered', held: held),
  );
  expect(find.byKey(coverKey), findsOneWidget);
  Navigator.of(tester.element(find.byKey(coverKey))).pop();
  // Long enough for a MaterialPageRoute's pop on every platform.
  final popped = await shoot(
    tester,
    40,
    check: _noTaps(tester, 'pop', held: held),
  );
  expect(find.byKey(coverKey), findsNothing);
  return [pushed, covered, popped];
}

void main() {
  setUp(resetLeft);
  tearDown(CloudyGlassSupport.debugReset);
  // The palette's caret holds still, so two runs' frames can match.
  setUp(() => EditableText.debugDeterministicCursor = true);
  tearDown(() => EditableText.debugDeterministicCursor = false);

  for (final surface in HoldSurface.values) {
    testWidgets('${surface.name}: the toast fades out on the '
        "scrim's fade in, frame by frame, taking the tap only while it "
        'shows; no toast pixel paints anywhere once it is up', (tester) async {
      tallWindow(tester);
      final (bare, held, spots, rest) = await _films(tester, ({
        required held,
      }) async {
        unawaited(openSurface(tester, surface));
        return [
          await shoot(tester, 24, check: _taps(tester, 'open', held: held)),
        ];
      });
      expectFade(held[0], bare[0], spots, rest, _underTop, 'open');
      _expectMidFade(held[0], _underTop);
      expect(held[0].last.top, 1, reason: 'the scrim never settled');
      expectNoToast(held[0].sublist(20), bare[0].sublist(20), 'open rest');
      await closeSurface(tester, surface);
      await drain(tester);
      expect(left, {'T': 1});
    });

    testWidgets('${surface.name}: on its close the toasts fade '
        "back in on the scrim's fade out, frame by frame, where they rest; "
        'one shown while it was up joins them under the cap', (tester) async {
      tallWindow(tester);
      final titles = ['T1', 'T2', 'T3', 'T4'];
      final shown = titles.sublist(1);
      late Map<String, Rect> atFirst;
      Future<_Films> script({required bool held}) async {
        if (held) {
          for (final t in titles.take(3)) {
            showToast(tester, t);
            await tester.pump(const Duration(milliseconds: 400));
          }
          await tester.pumpAndSettle();
        }
        unawaited(openSurface(tester, surface));
        await tester.pumpAndSettle();
        if (held) showToast(tester, 'T4');
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        if (held) {
          expect(mountedToasts(titles), shown);
          expect(left, {'T1': 1});
        }
        startClose(tester, surface);
        var first = true;
        return [
          await shoot(
            tester,
            24,
            check: (f, shot) {
              if (!held || !first || shot.top >= 1) return;
              first = false;
              atFirst = {for (final t in shown) t: tester.getRect(toastOf(t))};
            },
          ),
        ];
      }

      await mountApp(tester);
      final bare = await script(held: false);
      await mountApp(tester);
      final held = await script(held: true);
      expect(mountedToasts(titles), shown);
      for (final t in shown) {
        expect(tester.getRect(toastOf(t)), atFirst[t], reason: '$t moved');
        expect(takesTap(tester, t), isTrue, reason: '$t after the close');
        final spots = toastSpots(tester, t);
        final shot = await captureFrame(tester);
        expectFade(
          held[0],
          bare[0],
          spots,
          [for (final spot in spots) colorAt(shot, spot)],
          _underTop,
          '$t close',
        );
      }
      _expectMidFade(held[0], _underTop);
      expect(held[0].last.shares, isEmpty, reason: 'the scrim stayed');
      await drain(tester);
      expect(left, {for (final t in titles) t: 1});
    });
  }

  testWidgets('modal: a drag commit fades the toasts back in over '
      'the exit the drag left, back as the scrim goes', (tester) async {
    tallWindow(tester);
    await mountApp(tester, app: holdApp(platform: TargetPlatform.android));
    showToast(tester, 'T');
    await tester.pumpAndSettle();
    final spots = toastSpots(tester, 'T');
    final restShot = await captureFrame(tester);
    final rest = [for (final spot in spots) colorAt(restShot, spot)];
    unawaited(openSurface(tester, HoldSurface.modal));
    await tester.pumpAndSettle();
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
    await backGesture(tester, 'commitBackGesture');
    var restFrame = -1;
    var goneFrame = -1;
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(holdFrame);
      final shot = Shot(await captureFrame(tester), scrimShares(tester));
      var back = true;
      for (var s = 0; s < spots.length; s++) {
        if (levelsApart(colorAt(shot.image, spots[s]), rest[s]) > 2) {
          back = false;
        }
      }
      if (restFrame < 0 && back) restFrame = frame;
      if (goneFrame < 0 && shot.shares.isEmpty) goneFrame = frame;
      if (restFrame >= 0 && goneFrame >= 0) break;
    }
    expect(
      restFrame,
      greaterThanOrEqualTo(0),
      reason: 'the toast never came back',
    );
    expect(goneFrame, greaterThanOrEqualTo(0), reason: 'the scrim never went');
    expect(
      (restFrame - goneFrame).abs(),
      lessThanOrEqualTo(1),
      reason: 'toast at $restFrame, scrim gone at $goneFrame',
    );
  });

  testWidgets('modal: opened mid-entrance or mid-glide, the toast '
      "fades on the scrim's clock from the pose on screen", (tester) async {
    tallWindow(tester);
    for (final glide in [false, true]) {
      final owns = <double>[];
      final spots = <List<Offset>>[];
      // A run with the toast or not, the modal opening or not.
      Future<List<Shot>> script({
        required bool toast,
        required bool modal,
      }) async {
        if (glide) {
          if (toast) {
            showToast(tester, 'T');
            showToast(tester, 'Gone');
          }
          await tester.pumpAndSettle();
          if (toast) await tester.tap(toastClose('Gone'));
          // The exit's 108ms from the frame it starts on, then two frames
          // into the drop it leaves.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          await tester.pump(holdFrame);
          await tester.pump(holdFrame);
          if (toast) expect(toastOf('Gone'), findsNothing);
        } else {
          // The frame it mounts on starts its entrance.
          if (toast) showToast(tester, 'T');
          await tester.pump();
        }
        if (modal) unawaited(openSurface(tester, HoldSurface.modal));
        final shots = await shoot(
          tester,
          24,
          check: (f, shot) {
            if (!toast || !modal) return;
            owns.add(toastOpacity(tester, 'T'));
            spots.add(toastSpots(tester, 'T'));
          },
        );
        return shots;
      }

      await mountApp(tester);
      final bare = await script(toast: false, modal: true);
      await mountApp(tester);
      final alone = await script(toast: true, modal: false);
      await drain(tester);
      await mountApp(tester);
      final held = await script(toast: true, modal: true);
      final phase = glide ? 'glide' : 'entrance';
      if (glide) {
        expect(spots.last.first.dy - spots.first.first.dy, greaterThan(4));
      } else {
        expect(owns.first, lessThan(0.9), reason: 'opened at rest');
      }
      for (var f = 0; f < held.length; f++) {
        final a = owns[f];
        final o = 1 - held[f].top;
        for (var s = 0; s < spots[f].length; s++) {
          final spot = spots[f][s];
          final under = colorAt(bare[f].image, spot);
          final page = colorAt(alone[f].image, Offset(4, spot.dy));
          // The toast's own layer at its own fade over the page, as the run
          // with no modal painted it, then that layer at the fade's share
          // over what the modal's run shows there.
          final own = colorAt(alone[f].image, spot);
          double channel(double u, double c, double g) =>
              u * (1 - a * o) + o * (c - g * (1 - a));
          final expected = Color.from(
            alpha: 1,
            red: channel(under.r, own.r, page.r),
            green: channel(under.g, own.g, page.g),
            blue: channel(under.b, own.b, page.b),
          );
          final actual = colorAt(held[f].image, spot);
          expect(
            levelsApart(actual, expected),
            lessThanOrEqualTo(2),
            reason: '$phase spot $s frame $f: $actual, not $expected',
          );
        }
      }
      _expectMidFade(held, _underTop);
      await closeSurface(tester, HoldSurface.modal);
      await drain(tester);
    }
  });

  for (final os in [false, true]) {
    for (final surface in [HoldSurface.modal, HoldSurface.sheet]) {
      testWidgets('${surface.name}, Reduce Motion'
          '${os ? ' and the OS remove-animations flag' : ''}): the fades '
          'stay, frame by frame on the scrim', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(
              reduceMotion: true,
              disableAnimations: os,
            );
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        tallWindow(tester);
        final (bare, held, spots, rest) = await _films(tester, ({
          required held,
        }) async {
          unawaited(openSurface(tester, surface));
          final open = await shoot(tester, 24);
          startClose(tester, surface);
          final close = await shoot(tester, 24);
          return [open, close];
        });
        for (final (i, phase) in ['open', 'close'].indexed) {
          expectFade(held[i], bare[i], spots, rest, _underTop, phase);
          _expectMidFade(held[i], _underTop);
        }
        await drain(tester);
        expect(left, {'T': 1});
      });
    }
  }

  testWidgets('a modal opened mid-way through the fade back in of '
      'one closing fades the toast out from the fade on screen', (
    tester,
  ) async {
    tallWindow(tester);
    late double from;
    final (bare, held, spots, rest) = await _films(tester, ({
      required held,
    }) async {
      unawaited(openSurface(tester, HoldSurface.modal));
      await tester.pumpAndSettle();
      startClose(tester, HoldSurface.modal);
      final closing = await shoot(tester, 3);
      from = 1 - closing.last.top;
      unawaited(openSurface(tester, HoldSurface.modal));
      final reopen = await shoot(
        tester,
        24,
        check: _taps(
          tester,
          'reopen',
          held: held,
          opacity: (_, shot) => from * (1 - shot.top),
        ),
      );
      return [closing, reopen];
    });
    expect(from, allOf(greaterThan(0.05), lessThan(0.95)));
    expectFade(held[0], bare[0], spots, rest, _underTop, 'close');
    double reopen(int f, Shot shot) => from * (1 - shot.top);
    expect(held[1].first.shares, hasLength(2), reason: 'the old scrim left');
    expectFade(held[1], bare[1], spots, rest, reopen, 'reopen');
    _expectMidFade(held[1], reopen);
    await closeSurface(tester, HoldSurface.modal);
    await drain(tester);
  });

  for (final (surface, full, material) in [
    (HoldSurface.modal, false, false),
    (HoldSurface.modal, false, true),
    (HoldSurface.alert, false, false),
    (HoldSurface.sheet, false, false),
    (HoldSurface.sheet, true, false),
    (HoldSurface.palette, false, false),
  ]) {
    final name = [
      surface.name,
      if (full) 'at its full stop',
      if (material) 'a MaterialPageRoute',
    ].join(', ');
    testWidgets('$name: a page pushed over it shows no toast pixel '
        'through the push, the covered time and the pop, the life held; '
        'the close brings the toast back on the fade', (tester) async {
      tallWindow(tester);
      final (bare, held, spots, rest) = await _films(tester, ({
        required held,
      }) async {
        unawaited(openSurface(tester, surface, material: material));
        await tester.pumpAndSettle();
        if (full) await sheetToFullStop(tester);
        final open = await shoot(
          tester,
          2,
          check: _noTaps(tester, 'open', held: held),
        );
        final films = await _cover(
          tester,
          held: held,
          // The alert's actions close it, and the palette has no page of
          // its own: the page comes from outside.
          push: () async {
            if (surface case HoldSurface.alert || HoldSurface.palette) {
              Navigator.of(pageOf(tester)).push(coverRoute(material: material));
            } else {
              await tester.tap(find.text('Page'));
            }
          },
        );
        await tester.pump(const Duration(seconds: 10));
        if (held) {
          expect(toastOf('T'), findsOneWidget, reason: 'its life ran held');
          expect(toastOpacity(tester, 'T'), 1, reason: 'its life ran held');
        }
        startClose(tester, surface);
        final close = await shoot(
          tester,
          30,
          check: _taps(tester, 'close', held: held),
        );
        return [open, ...films, close];
      });
      for (final (i, phase) in ['open', 'push', 'covered', 'pop'].indexed) {
        expectNoToast(held[i], bare[i], phase);
      }
      expectFade(held[4], bare[4], spots, rest, _underTop, 'close');
      _expectMidFade(held[4], _underTop);
      await drain(tester);
      expect(left, {'T': 1});
    });
  }

  testWidgets('a sheet over a modal, a page over both, the sheet '
      'closing: no toast pixel on any frame; the modal closing brings the '
      "toast back on its scrim's fade", (tester) async {
    tallWindow(tester);
    final (bare, held, spots, rest) = await _films(tester, ({
      required held,
    }) async {
      unawaited(openSurface(tester, HoldSurface.modal));
      await tester.pumpAndSettle();
      final modal = surfaceContext!;
      unawaited(openSurface(tester, HoldSurface.sheet, context: modal));
      final sheetOpen = await shoot(
        tester,
        24,
        check: _noTaps(tester, 'sheet open', held: held),
      );
      final sheet = surfaceContext!;
      final films = await _cover(
        tester,
        held: held,
        push: () => tester.tap(find.text('Page').last),
      );
      Navigator.of(sheet).pop();
      final sheetClose = await shoot(
        tester,
        24,
        check: _noTaps(tester, 'sheet close', held: held),
      );
      expect(scrimShares(tester), [1.0]);
      Navigator.of(modal).pop();
      final modalClose = await shoot(
        tester,
        24,
        check: _taps(tester, 'modal close', held: held),
      );
      return [sheetOpen, ...films, sheetClose, modalClose];
    });
    for (var i = 0; i < 5; i++) {
      expectNoToast(held[i], bare[i], 'phase $i');
    }
    expectFade(held[5], bare[5], spots, rest, _underTop, 'modal close');
    _expectMidFade(held[5], _underTop);
    await drain(tester);
    expect(left, {'T': 1});
  });

  testWidgets('a modal action closing it and opening a sheet in one '
      'handler hands over with no toast pixel on any frame', (tester) async {
    tallWindow(tester);
    final (bare, held, spots, rest) = await _films(tester, ({
      required held,
    }) async {
      final page = pageOf(tester);
      unawaited(
        showCloudyModal<void>(
          context: page,
          builder: (context) => CloudyModal(
            body: const SizedBox(height: 40),
            actions: [
              CloudyButton(
                label: 'Next',
                onPressed: () {
                  Navigator.pop(context);
                  unawaited(
                    showCloudySheet<void>(
                      context: page,
                      builder: (context, scroll) {
                        surfaceContext = context;
                        return ListView(
                          controller: scroll,
                          children: const [SizedBox(height: 600)],
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      final handOver = await shoot(
        tester,
        30,
        check: _noTaps(tester, 'hand-over', held: held),
      );
      expect(scrimShares(tester), [1.0]);
      startClose(tester, HoldSurface.sheet);
      final close = await shoot(
        tester,
        24,
        check: _taps(tester, 'close', held: held),
      );
      return [handOver, close];
    });
    expectNoToast(held[0], bare[0], 'hand-over');
    expectFade(held[1], bare[1], spots, rest, _underTop, 'close');
    await drain(tester);
  });

  testWidgets('palette: closed and opened again mid-fade, the toast '
      'turns from the fade on screen with its scrim, frame by frame', (
    tester,
  ) async {
    tallWindow(tester);
    final (bare, held, spots, rest) = await _films(tester, ({
      required held,
    }) async {
      unawaited(openSurface(tester, HoldSurface.palette));
      await tester.pumpAndSettle();
      startClose(tester, HoldSurface.palette);
      final closing = await shoot(
        tester,
        3,
        check: _taps(tester, 'close', held: held),
      );
      unawaited(openSurface(tester, HoldSurface.palette));
      final reopen = await shoot(
        tester,
        24,
        check: _taps(tester, 'reopen', held: held),
      );
      return [closing, reopen];
    });
    expectFade(held[0], bare[0], spots, rest, _underTop, 'close');
    expectFade(held[1], bare[1], spots, rest, _underTop, 'reopen');
    expect(1 - held[0].last.top, greaterThan(0.05), reason: 'never turned');
    expectNoToast(held[1].sublist(20), bare[1].sublist(20), 'reopened');
    await closeSurface(tester, HoldSurface.palette);
    await drain(tester);
  });

  // The nested area: holding the toasts (a 20px rail beside it), above them,
  // or across their middle.
  const inside = Rect.fromLTRB(20, 0, 412, 1000);
  const above = Rect.fromLTRB(0, 0, 412, 500);
  const across = Rect.fromLTRB(0, 0, 206, 1000);
  for (final (where, area) in [
    ('holding the toast', inside),
    ('above the toast', above),
    ('across the toast', across),
  ]) {
    for (final surface in [HoldSurface.modal, HoldSurface.sheet]) {
      testWidgets('${surface.name} in a nested navigator $where: '
          "the toast fades out on its scrim's fade in; a page pushed on that "
          'navigator or the root one shows no toast pixel; the close brings '
          'it back on the fade', (tester) async {
        tallWindow(tester);
        final (bare, held, spots, rest) = await _films(
          tester,
          app: holdApp(home: HoldShell(area: area)),
          ({required held}) async {
            unawaited(
              openSurface(
                tester,
                surface,
                context: innerContext,
                useRootNavigator: false,
              ),
            );
            final open = await shoot(
              tester,
              30,
              check: _taps(tester, 'open', held: held),
            );
            final nested = await _cover(
              tester,
              held: held,
              push: () => tester.tap(find.text('Page')),
            );
            final root = await _cover(
              tester,
              held: held,
              push: () => tester.tap(find.text('Root')),
            );
            startClose(tester, surface);
            final close = await shoot(
              tester,
              30,
              check: _taps(tester, 'close', held: held),
            );
            return [open, ...nested, ...root, close];
          },
        );
        expectFade(held[0], bare[0], spots, rest, _underTop, 'open');
        _expectMidFade(held[0], _underTop);
        expectNoToast(held[0].sublist(26), bare[0].sublist(26), 'open rest');
        for (var i = 1; i < 7; i++) {
          expectNoToast(held[i], bare[i], 'cover phase $i');
        }
        expectFade(held[7], bare[7], spots, rest, _underTop, 'close');
        _expectMidFade(held[7], _underTop);
        await drain(tester);
        expect(left, {'T': 1});
      });
    }
  }
}
