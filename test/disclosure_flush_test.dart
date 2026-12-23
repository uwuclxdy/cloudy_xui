// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDisclosure(flush: true): the body runs to the disclosure's own left
// and right edges under either text direction, keeping the 8 above and the 12
// below; a bare disclosure keeps the 30 / 8 body inset; the summary's whole
// paint, hover fill, focus ring and coarse floor are the same with and without
// it; and the chevron turns on the same clock and curve, opening and closing,
// with motion on and reduced.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/rtl.dart';

final Finder _summary = find.byKey(const ValueKey('cloudyDisclosureSummary'));
final Finder _content = find.byKey(const ValueKey('content'));
final Finder _chevron = find.byType(CloudyIcon);
final Finder _disclosure = find.byType(CloudyDisclosure);

Widget _sample({
  required bool flush,
  bool initiallyOpen = true,
  bool autofocus = false,
  Key? key,
}) {
  return CloudyDisclosure(
    key: key,
    title: 'Edge regions',
    flush: flush,
    initiallyOpen: initiallyOpen,
    autofocus: autofocus,
    child: const SizedBox(key: ValueKey('content'), height: 20),
  );
}

/// [child] under a `MediaQuery` that reads reduced motion on.
Widget _reducedMotion(Widget child) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child,
  ),
);

/// The chevron's turn in quarter turns, read off its paint transform.
double _turns(WidgetTester tester) {
  final m = tester.renderObject<RenderBox>(_chevron).getTransformTo(null);
  return math.atan2(m.storage[1], m.storage[0]) / (math.pi / 2);
}

/// Fails at the first byte [flushed] and [plain] disagree on, so a red names
/// the pixel's offset instead of printing the capture.
void _expectSameBytes(Uint8List flushed, Uint8List plain, String reason) {
  expect(flushed.length, plain.length, reason: '$reason: capture length');
  for (var i = 0; i < plain.length; i++) {
    if (flushed[i] != plain[i]) {
      fail('$reason: byte $i differs (plain ${plain[i]}, flush ${flushed[i]})');
    }
  }
}

void main() {
  testWidgets('a flush body runs to both edges, 8 above and 12 below', (
    tester,
  ) async {
    for (final d in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(
        rtlSubtree(
          _sample(flush: true),
          direction: d,
          platform: TargetPlatform.macOS,
        ),
      );
      final whole = tester.getRect(_disclosure);
      final summary = tester.getRect(_summary);
      final content = tester.getRect(_content);
      expect(content.left, moreOrLessEquals(whole.left), reason: d.name);
      expect(content.right, moreOrLessEquals(whole.right), reason: d.name);
      expect(content.top - summary.bottom, moreOrLessEquals(8), reason: d.name);
      expect(
        whole.bottom - content.bottom,
        moreOrLessEquals(12),
        reason: d.name,
      );
    }
  });

  testWidgets('the summary paints identically with and without flush', (
    tester,
  ) async {
    // The capture walks up to the closest repaint boundary, the test surface:
    // it holds the summary's whole paint and nothing narrower, so any field
    // flush moved in it reds. It is a valid identity pin while the body paints
    // nothing: the sample's body is a paintless SizedBox, whose flush
    // difference is geometry only, pinned by the test above. A body that
    // painted would put its own inset shift into this compare.
    Future<({Uint8List bytes, double height})> read({
      required bool flush,
      required TargetPlatform platform,
      required TextDirection direction,
    }) async {
      await tester.pumpWidget(
        rtlSubtree(
          _sample(flush: flush, key: UniqueKey()),
          direction: direction,
          platform: platform,
        ),
      );
      await tester.pumpAndSettle();
      late Uint8List bytes;
      await tester.runAsync(() async {
        final image = await captureImage(tester.element(_summary));
        final data = await image.toByteData();
        image.dispose();
        bytes = data!.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
      });
      return (bytes: bytes, height: tester.getSize(_summary).height);
    }

    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      for (final d in [TextDirection.ltr, TextDirection.rtl]) {
        final plain = await read(
          flush: false,
          platform: platform,
          direction: d,
        );
        final flushed = await read(
          flush: true,
          platform: platform,
          direction: d,
        );
        _expectSameBytes(
          flushed.bytes,
          plain.bytes,
          '${platform.name} ${d.name}',
        );
        if (platform == TargetPlatform.android) {
          expect(flushed.height, 44, reason: 'the coarse 44 floor stays');
        }
      }
    }
  });

  testWidgets('the summary hovers to surface-2 with and without flush', (
    tester,
  ) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    for (final d in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(rtlSubtree(_sample(flush: false), direction: d));
      await gesture.moveTo(tester.getCenter(_summary));
      await tester.pump();
      final plainHover = tester.widget<Container>(_summary);
      await tester.pumpWidget(rtlSubtree(_sample(flush: true), direction: d));
      await gesture.moveTo(tester.getCenter(_summary));
      await tester.pump();
      final flushedHover = tester.widget<Container>(_summary);
      expect(
        (flushedHover.decoration! as BoxDecoration).color,
        (plainHover.decoration! as BoxDecoration).color,
        reason: d.name,
      );
      expect(
        (flushedHover.decoration! as BoxDecoration).color,
        cloudyMocha.surface2,
        reason: d.name,
      );
    }
  });

  testWidgets('the focus ring is identical with and without flush', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );

    Future<List<String>> ring({
      required bool flush,
      required TargetPlatform platform,
      required TextDirection direction,
    }) async {
      await tester.pumpWidget(
        rtlSubtree(
          _sample(flush: flush, autofocus: true, key: UniqueKey()),
          direction: direction,
          platform: platform,
        ),
      );
      await tester.pumpAndSettle();
      final finder = find
          .ancestor(of: _summary, matching: find.byType(CustomPaint))
          .first;
      final box = tester.getSize(_summary);
      final outer = RRect.fromRectAndRadius(
        Offset.zero & box,
        const Radius.circular(CloudyRadii.r1),
      );
      expect(
        tester.renderObject(finder),
        paints..drrect(
          outer: outer,
          inner: outer.deflate(2),
          color: cloudyMocha.accent,
        ),
        reason: 'flush: $flush, ${platform.name} ${direction.name}',
      );
      final canvas = TestRecordingCanvas();
      tester.widget<CustomPaint>(finder).foregroundPainter!.paint(canvas, box);
      return [for (final call in canvas.invocations) call.toString()];
    }

    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      for (final d in [TextDirection.ltr, TextDirection.rtl]) {
        final plain = await ring(
          flush: false,
          platform: platform,
          direction: d,
        );
        final flushed = await ring(
          flush: true,
          platform: platform,
          direction: d,
        );
        expect(plain, isNotEmpty, reason: '${platform.name} ${d.name}');
        expect(flushed, plain, reason: '${platform.name} ${d.name}');
      }
    }
  });

  testWidgets('flush turns the chevron on the same clock and curve, opening '
      'and closing', (tester) async {
    Future<List<double>> trace({
      required bool flush,
      required bool reduce,
    }) async {
      final sample = _sample(
        flush: flush,
        initiallyOpen: false,
        key: UniqueKey(),
      );
      await tester.pumpWidget(
        rtlSubtree(
          reduce ? _reducedMotion(sample) : sample,
          direction: TextDirection.ltr,
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      final samples = <double>[];
      Future<void> step({required bool opens}) async {
        await tester.tap(_summary);
        await tester.pump();
        expect(_content, opens ? findsOneWidget : findsNothing);
        for (var i = 0; i < 8; i++) {
          await tester.pump(CloudyMotion.tint ~/ 8);
          samples.add(_turns(tester));
        }
        await tester.pump(CloudyMotion.tint);
        samples.add(_turns(tester));
      }

      await step(opens: true);
      await step(opens: false);
      return samples;
    }

    // Each arm holds the opening turn's 8 samples across one tint plus a
    // settle, then the closing turn's 8 plus a settle, both compared within
    // 1e-9, with motion on and with it reduced.
    Future<List<double>> compare({required bool reduce}) async {
      final plain = await trace(flush: false, reduce: reduce);
      final flushed = await trace(flush: true, reduce: reduce);
      expect(flushed.length, plain.length, reason: 'reduce: $reduce');
      for (var i = 0; i < plain.length; i++) {
        expect(
          flushed[i],
          closeTo(plain[i], 1e-9),
          reason: 'reduce: $reduce, sample $i',
        );
      }
      return plain;
    }

    final plain = await compare(reduce: false);
    final reduced = await compare(reduce: true);

    // The traces are the motion they claim, so the compare above is not
    // between two stills: opening runs mid-flight and lands, closing runs
    // mid-flight and lands shut.
    expect(plain[0], greaterThan(0));
    expect(plain[0], lessThan(1));
    expect(plain[8], closeTo(1, 0.001));
    expect(plain[9], greaterThan(0));
    expect(plain[9], lessThan(1));
    expect(plain[17], closeTo(0, 0.001));
    // Reduced motion snaps both taps in their first frame.
    expect(reduced[0], closeTo(1, 0.001));
    expect(reduced[9], closeTo(0, 0.001));
  });
}
