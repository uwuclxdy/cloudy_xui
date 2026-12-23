// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// While a modal, a drawn alert, a sheet or a command palette the package
// opens is up, the toasts' lives wait and the toasts are out: out of the
// semantics tree, taking no tap. A toast shown while one is up joins unseen,
// its life not started, and one shown while it leaves joins once it is gone;
// a toast already leaving as one opens plays its exit to the end. Apple's
// alert fades them out and back in on the tint's clock around its reply.
// Material's own dialogs and sheets keep the toasts over them.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart' show MethodCall, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';
import 'helpers/toast_hold.dart';

/// Pumps frames until no scrim is up.
Future<void> _untilNoScrim(WidgetTester tester) async {
  for (var i = 0; i < 60 && scrimShares(tester).isNotEmpty; i++) {
    await tester.pump(holdFrame);
  }
  expect(scrimShares(tester), isEmpty);
}

/// Drives the Android predictive-back channel as the system does.
Future<void> _back(
  WidgetTester tester,
  String method, {
  double progress = 0,
  bool button = false,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': button ? null : <double>[4, 500],
          'progress': progress,
          'swipeEdge': 0,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// Starts the predictive back gesture on the open sheet and drags it to
/// halfway, expecting the sheet's pane to follow it there.
Future<void> _backHalfway(WidgetTester tester) async {
  final pane = find.byKey(const ValueKey('cloudySheetPane'));
  final before = tester.getRect(pane);
  await _back(tester, 'startBackGesture');
  await _back(tester, 'updateBackGestureProgress', progress: 0.5);
  await tester.pump(holdFrame);
  final halfway = tester.getRect(pane);
  expect(halfway.width, lessThan(before.width), reason: 'the pane followed');
  expect(halfway.height, lessThan(before.height), reason: 'the pane followed');
}

void main() {
  setUp(resetLeft);
  // A probe state a macOS test made reads as no glass on iOS.
  tearDown(CloudyGlassSupport.debugReset);
  // The palette's caret holds still, so two runs' frames can match.
  setUp(() => EditableText.debugDeterministicCursor = true);
  tearDown(() => EditableText.debugDeterministicCursor = false);

  for (final surface in HoldSurface.values) {
    testWidgets('${surface.name}: while it is up the toast is out of the '
        'semantics tree and takes no tap; after the close it is back in '
        'both', (tester) async {
      final semantics = tester.ensureSemantics();
      tallWindow(tester);
      await mountApp(tester);
      showToast(tester, 'T');
      await tester.pumpAndSettle();
      final message = find.semantics.byLabel(RegExp('Production updated'));
      expect(message, findsOneWidget);
      expect(takesTap(tester, 'T'), isTrue);
      unawaited(openSurface(tester, surface));
      await tester.pumpAndSettle();
      expect(message, findsNothing);
      expect(takesTap(tester, 'T'), isFalse);
      await closeSurface(tester, surface);
      expect(message, findsOneWidget);
      expect(takesTap(tester, 'T'), isTrue);
      await drain(tester);
      expect(left, {'T': 1});
      semantics.dispose();
    });

    testWidgets('${surface.name}: a held toast keeps its life: the '
        'same toast after the close, with the 3000ms it had left', (
      tester,
    ) async {
      tallWindow(tester);
      await mountApp(tester);
      showToast(tester, 'T');
      await tester.pump(const Duration(milliseconds: 2000));
      final toast = tester.state(toastOf('T'));
      unawaited(openSurface(tester, surface));
      // The surface comes up on this frame, 2000ms into the life.
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      // An exit its life started in that stretch would be halfway by now.
      await tester.pump(const Duration(milliseconds: 54));
      expect(toastOf('T'), findsOneWidget, reason: 'its life ran out held');
      expect(toastOpacity(tester, 'T'), 1, reason: 'its life ran out held');
      startClose(tester, surface);
      await _untilNoScrim(tester);
      expect(identical(tester.state(toastOf('T')), toast), isTrue);
      await expectLifeLeft(tester, 'T', 3000);
      await tester.pumpAndSettle();
      expect(left, {'T': 1});
    });

    testWidgets('${surface.name}: a toast shown while it is up joins '
        'unseen, no pixel of it on any frame, its life not started; it shows '
        'after the close with its whole 5000ms', (tester) async {
      tallWindow(tester);
      Future<List<Shot>> script({required bool held}) async {
        unawaited(openSurface(tester, surface));
        await tester.pumpAndSettle();
        if (held) showToast(tester, 'New');
        final joined = await shoot(tester, 30);
        await tester.pump(const Duration(seconds: 10));
        return [...joined, ...await shoot(tester, 2)];
      }

      await mountApp(tester);
      final bare = await script(held: false);
      await mountApp(tester);
      final held = await script(held: true);
      expectNoToast(held, bare, 'held');
      expect(toastOf('New'), findsOneWidget, reason: 'its life ran held');
      expect(takesTap(tester, 'New'), isFalse);
      startClose(tester, surface);
      await _untilNoScrim(tester);
      expect(takesTap(tester, 'New'), isTrue);
      await expectLifeLeft(tester, 'New', 5000);
      await tester.pumpAndSettle();
      expect(left, {'New': 1});
    });

    testWidgets('${surface.name}: a toast shown from its own action, '
        'closing it in the same frame, appears after the close', (
      tester,
    ) async {
      tallWindow(tester);
      await mountApp(tester);
      final page = pageOf(tester);
      // Shown off the page's context, as an app's action does: no tester
      // call runs inside the tap.
      void after() => showToastFrom(page, 'After');
      switch (surface) {
        case HoldSurface.modal:
          // The toast first, then the pop.
          unawaited(
            showCloudyModal<void>(
              context: page,
              builder: (context) => CloudyModal(
                body: const SizedBox(height: 40),
                actions: [
                  CloudyButton(
                    label: 'Done',
                    onPressed: () {
                      after();
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
            ),
          );
        case HoldSurface.sheet:
          // The pop first, then the toast.
          unawaited(
            showCloudySheet<void>(
              context: page,
              builder: (context, scroll) => ListView(
                controller: scroll,
                children: [
                  CloudyButton(
                    label: 'Done',
                    onPressed: () {
                      Navigator.pop(context);
                      after();
                    },
                  ),
                ],
              ),
            ),
          );
        case HoldSurface.alert:
          // The toast on the pick the alert resolves to.
          unawaited(openSurface(tester, surface).then((_) => after()));
        case HoldSurface.palette:
          pageState(tester).onRun = after;
          unawaited(openSurface(tester, surface));
      }
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(switch (surface) {
          HoldSurface.modal || HoldSurface.sheet => 'Done',
          HoldSurface.alert => 'Delete',
          HoldSurface.palette => 'Row 0',
        }),
      );
      var frames = 0;
      while (scrimShares(tester).isNotEmpty) {
        await tester.pump(holdFrame);
        expect(++frames, lessThan(60));
        if (scrimShares(tester).isNotEmpty) {
          expect(toastOf('After'), findsNothing, reason: 'frame $frames');
        }
      }
      expect(frames, greaterThan(2), reason: 'the close played no exit');
      for (var i = 0; i < 2 && toastOf('After').evaluate().isEmpty; i++) {
        await tester.pump(holdFrame);
      }
      expect(toastOf('After'), findsOneWidget);
      expect(toastOpacity(tester, 'After'), lessThan(0.5));
      await tester.pumpAndSettle();
      expect(toastOpacity(tester, 'After'), 1);
      await tester.tap(toastClose('After'));
      await tester.pumpAndSettle();
      expect(left, {'After': 1});
    });
  }

  for (final cap in [false, true]) {
    final which = cap
        ? 'one the cap sends out in the frame a modal opens'
        : 'one closed just before a modal opens';
    testWidgets('a toast leaving, $which, plays its exit to the end, its '
        'onLeave once', (tester) async {
      tallWindow(tester);
      await mountApp(tester);
      final old = cap ? ['A', 'B', 'C'] : ['A'];
      for (final t in old) {
        showToast(tester, t);
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pumpAndSettle();
      if (cap) {
        // One handler: the 4th show, then the open.
        showToast(tester, 'D');
      } else {
        await tester.tap(toastClose('A'));
      }
      unawaited(openSurface(tester, HoldSurface.modal));
      await tester.pump();
      var elapsed = Duration.zero;
      for (var i = 0; i < 12; i++) {
        await tester.pump(holdFrame);
        elapsed += holdFrame;
        if (elapsed < CloudyMotion.outNear) {
          expect(
            toastOpacity(tester, 'A'),
            closeTo(1 - exitShare('opacity', elapsed), 1e-3),
            reason: 'A ${elapsed.inMilliseconds}ms into its exit',
          );
          expect(left['A'], isNull, reason: 'A still mounted');
        }
      }
      expect(toastOf('A'), findsNothing);
      expect(left, {'A': 1});
      final rest = cap ? ['B', 'C', 'D'] : <String>[];
      expect(mountedToasts(['A', ...rest]), rest);
      await closeSurface(tester, HoldSurface.modal);
      await drain(tester);
      expect(left, {
        for (final t in [...old, if (cap) 'D']) t: 1,
      });
    });
  }

  testWidgets('sheet: a committed predictive back closes it and the '
      'toasts come back with the life it had left; a cancelled one keeps '
      'them out, untappable, their lives waiting', (tester) async {
    tallWindow(tester);
    await mountApp(tester, app: holdApp(platform: TargetPlatform.android));
    showToast(tester, 'T');
    await tester.pump(const Duration(milliseconds: 2000));
    unawaited(openSurface(tester, HoldSurface.sheet));
    // The surface comes up on this frame, 2000ms into the life.
    await tester.pump();
    await tester.pumpAndSettle();
    expect(takesTap(tester, 'T'), isFalse);
    await _backHalfway(tester);
    expect(takesTap(tester, 'T'), isFalse, reason: 'still up mid-gesture');
    await _back(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(scrimShares(tester), isEmpty);
    expect(takesTap(tester, 'T'), isTrue);
    await expectLifeLeft(tester, 'T', 3000);
    await tester.pumpAndSettle();
    expect(left, {'T': 1});
  });

  testWidgets('sheet: a cancelled predictive back keeps it up and the '
      'toasts out, their lives waiting', (tester) async {
    tallWindow(tester);
    await mountApp(tester, app: holdApp(platform: TargetPlatform.android));
    showToast(tester, 'T');
    await tester.pump(const Duration(milliseconds: 2000));
    unawaited(openSurface(tester, HoldSurface.sheet));
    await tester.pump();
    await tester.pumpAndSettle();
    await _backHalfway(tester);
    expect(takesTap(tester, 'T'), isFalse, reason: 'still up mid-gesture');
    await _back(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(scrimShares(tester), [1.0], reason: 'the sheet stayed');
    expect(takesTap(tester, 'T'), isFalse);
    // An exit its life started in that stretch would be halfway by now.
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 54));
    expect(toastOf('T'), findsOneWidget, reason: 'its life ran held');
    startClose(tester, HoldSurface.sheet);
    await _untilNoScrim(tester);
    expect(takesTap(tester, 'T'), isTrue);
    await expectLifeLeft(tester, 'T', 3000);
    await tester.pumpAndSettle();
    expect(left, {'T': 1});
  });

  testWidgets('modal: the back button closes it and the toasts come '
      'back with the life it had left', (tester) async {
    tallWindow(tester);
    await mountApp(tester);
    showToast(tester, 'T');
    await tester.pump(const Duration(milliseconds: 2000));
    unawaited(openSurface(tester, HoldSurface.modal));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(takesTap(tester, 'T'), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(scrimShares(tester), isEmpty);
    expect(takesTap(tester, 'T'), isTrue);
    await expectLifeLeft(tester, 'T', 3000);
    await tester.pumpAndSettle();
    expect(left, {'T': 1});
  });

  testWidgets('a toast shown while the palette waits on a declined ask '
      'joins unseen and shows once the palette closes', (tester) async {
    tallWindow(tester);
    Future<List<Shot>> script({required bool held}) async {
      final page = pageOf(tester);
      pageState(tester)
        ..declineAsk = true
        ..onRun = () {
          if (held) showToastFrom(page, 'Kept');
        };
      unawaited(openSurface(tester, HoldSurface.palette));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Row 0'));
      final shots = await shoot(tester, 30);
      return shots;
    }

    await mountApp(tester);
    final bare = await script(held: false);
    await mountApp(tester);
    final held = await script(held: true);
    expect(pageState(tester).open, isTrue);
    expect(toastOf('Kept'), findsOneWidget);
    expectNoToast(held, bare, 'under the kept palette');
    pageState(tester)
      ..declineAsk = false
      ..openPalette(open: false);
    await tester.pumpAndSettle();
    expect(takesTap(tester, 'Kept'), isTrue);
    await drain(tester);
    expect(left, {'Kept': 1});
  });

  testWidgets("Apple's alert pushes no route; the toasts fade "
      'out on the tint as it is presented and back in on its reply, frame '
      'by frame; one shown while it is up joins unseen; no tap reaches '
      'them and their lives wait until the reply', (tester) async {
    final native = GlassNative(tester)..install();
    final reply = native.alertReply = Completer<Object?>();
    await mountApp(tester, app: holdApp(platform: TargetPlatform.iOS));
    showToast(tester, 'Before');
    await tester.pump(const Duration(milliseconds: 1000));
    final spots = toastSpots(tester, 'Before');
    final shot = await captureFrame(tester);
    final rest = [for (final spot in spots) colorAt(shot, spot)];
    // Each spot's page, beside the toast.
    Color under((int, ByteData) shot, Offset spot) =>
        colorAt(shot, Offset(4, spot.dy));
    Future<void> expectTint(
      String phase,
      double Function(double t) fade,
    ) async {
      // The frame the fade starts on, then its frames.
      await tester.pump();
      for (var k = 0; k * 16 <= CloudyMotion.tint.inMilliseconds + 16; k++) {
        if (k > 0) await tester.pump(holdFrame);
        final shot = await captureFrame(tester);
        final t = math.min(1, k * 16 / CloudyMotion.tint.inMilliseconds);
        final share = fade(webStandard.transform(t.toDouble()));
        for (var s = 0; s < spots.length; s++) {
          final expected = composite(under(shot, spots[s]), rest[s], share);
          expect(
            levelsApart(colorAt(shot, spots[s]), expected),
            lessThanOrEqualTo(2),
            reason: '$phase spot $s at ${k * 16}ms',
          );
        }
      }
    }

    final picked = openSurface(tester, HoldSurface.alert);
    // One 1ms frame at a time until the present goes out, the hold with it.
    var waited = 0;
    bool presented() =>
        native.supportCalls.any((call) => call.method == 'presentAlert');
    for (; waited < 400 && !presented(); waited++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(
      native.supportCalls.where((call) => call.method == 'presentAlert'),
      hasLength(1),
    );
    expect(scrimShares(tester), isEmpty);
    expect(find.byType(CloudyModal), findsNothing);
    await expectTint('out', (share) => 1 - share);
    showToast(tester, 'During');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(toastOf('During'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    // An exit a life started in that stretch would be halfway by now.
    await tester.pump(const Duration(milliseconds: 54));
    for (final t in ['Before', 'During']) {
      expect(toastOf(t), findsOneWidget, reason: '$t after 10s under it');
      expect(toastOpacity(tester, t), 1, reason: '$t after 10s under it');
      expect(takesTap(tester, t), isFalse, reason: '$t under it');
    }
    final unseen = await captureFrame(tester);
    for (final spot in [...spots, ...toastSpots(tester, 'During')]) {
      expect(colorAt(unseen, spot), under(unseen, spot), reason: '$spot');
    }
    reply.complete(1);
    await tester.pump();
    expect(await picked, 'delete');
    await expectTint('in', (share) => share);
    // Before had what 1000ms and the wait for the present left of its
    // 5000ms, During its whole 5000ms; the fade in ran on both.
    final fadeIn = (CloudyMotion.tint.inMilliseconds ~/ 16 + 1) * 16;
    final before = 4000 - waited - fadeIn;
    final spent = await expectLifeLeft(tester, 'Before', before);
    expect(toastOpacity(tester, 'During'), 1);
    await expectLifeLeft(tester, 'During', 5000 - fadeIn - spent);
    await tester.pumpAndSettle();
    expect(left, {'Before': 1, 'During': 1});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final bottom in [false, true]) {
    final name = bottom ? 'showModalBottomSheet' : 'showDialog';
    testWidgets("Material's $name keeps the toasts over it: "
        'whole, taking taps, their lives running', (tester) async {
      tallWindow(tester);
      await mountApp(tester);
      showToast(tester, 'T');
      await tester.pumpAndSettle();
      final spots = toastSpots(tester, 'T');
      final before = await captureFrame(tester);
      final page = pageOf(tester);
      if (bottom) {
        showModalBottomSheet<void>(
          context: page,
          builder: (context) => const SizedBox(height: 40),
        );
      } else {
        showDialog<void>(
          context: page,
          builder: (context) => const Center(child: Text('Dialog')),
        );
      }
      for (var i = 0; i < 30; i++) {
        await tester.pump(holdFrame);
      }
      final over = await captureFrame(tester);
      for (final spot in spots) {
        expect(colorAt(over, spot), colorAt(before, spot), reason: '$spot');
      }
      expect(takesTap(tester, 'T'), isTrue, reason: 'over $name');
      // Its life ran on: 5000ms from its show it leaves.
      await tester.pump(const Duration(seconds: 5));
      for (var i = 0; i < 20; i++) {
        await tester.pump(holdFrame);
      }
      expect(left, {'T': 1});
      Navigator.of(page).pop();
      for (var i = 0; i < 30; i++) {
        await tester.pump(holdFrame);
      }
    });
  }
}
