// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Copying from a code block, a copy chip, an info row or an answer: whoever
// copies is told how it went, never that something is on the clipboard which
// is not, and a write runs once per press. The sign comes apart in the accent
// after a good copy, holds it half a second once whole, and fades to its own
// colour; a failed copy comes apart in its own colour.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/copy_beat.dart'
    show CloudyCopyBeatState, CloudyCopyGlyph;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Write = FutureOr<void> Function()?;

/// Each affordance: its rest name and how it is built round a write.
final Map<String, (String, Widget Function(_Write write))> _hosts = {
  'code block': (
    'Copy code',
    (write) => CloudyCodeBlock(code: 'cargo build', onCopy: write),
  ),
  'copy chip': (
    'Copy',
    (write) => CloudyCopyChip(value: 'box.example.net', onCopy: write),
  ),
  'info table': (
    'Copy Commit',
    (write) => CloudyInfoTable(
      rows: [CloudyInfoRow(key: 'Commit', value: '3f8a2c1', onCopy: write)],
    ),
  ),
  'answer tools': (
    'Copy the answer',
    (write) => CloudyAnswerTools(onCopy: write),
  ),
};

// The sign alone, on a boundary of its own, in the ink of a copy row.
const _sign = Key('sign');

Future<void Function(CloudyCopyBeatState)> _showSign(
  WidgetTester tester,
  CloudyCopyBeatState initial, {
  bool reduce = false,
}) async {
  late StateSetter change;
  var state = initial;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Center(
          child: RepaintBoundary(
            key: _sign,
            child: IconTheme(
              data: IconThemeData(color: cloudyMocha.text3, size: 16),
              child: StatefulBuilder(
                builder: (context, setState) {
                  change = setState;
                  return CloudyCopyGlyph(state: state);
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  void show(CloudyCopyBeatState next) => change(() => state = next);
  return show;
}

/// How blue, green and red the sign's pixels reach: the largest
/// blue-over-red, green-over-blue and red-over-green of its colours, each
/// pixel taken at its own alpha.
Future<(int, int, int)> _tone(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_sign),
  );
  final data = (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    return await image.toByteData();
  }))!;
  final bytes = data.buffer.asUint8List();
  var blue = 0;
  var green = 0;
  var red = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    final a = bytes[i + 3];
    if (a < 128) continue;
    final r = bytes[i] * 255 ~/ a;
    final g = bytes[i + 1] * 255 ~/ a;
    final b = bytes[i + 2] * 255 ~/ a;
    if (b - r > blue) blue = b - r;
    if (g - b > green) green = g - b;
    if (r - g > red) red = r - g;
  }
  return (blue, green, red);
}

/// What a screen reader calls the affordance now.
String _name(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.flagsCollection.isButton) node.label,
].single;

/// Steps the sign through [frames] pictures, 16 ms apart.
Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  for (final MapEntry(key: host, value: (rest, build)) in _hosts.entries) {
    group(host, () {
      late StateSetter rebuild;
      late _Write write;

      Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return build(write);
              },
            ),
          ),
        ),
      );

      Future<void> press(WidgetTester tester) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^(Cop|Could)')));
        await tester.pump();
      }

      testWidgets('says how the write went for as long as "Copied" stands', (
        tester,
      ) async {
        for (final (went, said) in <(_Write, String)>[
          (() {}, 'Copied'),
          (() async {}, 'Copied'),
          (() => throw StateError('refused'), "Couldn't copy"),
          (() async => throw StateError('refused'), "Couldn't copy"),
        ]) {
          write = went;
          await pump(tester);
          expect(_name(tester), rest);
          await press(tester);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(_name(tester), said);
          await tester.pump(
            CloudyMotion.copied - const Duration(milliseconds: 1),
          );
          expect(_name(tester), said);
          await tester.pump(const Duration(milliseconds: 1));
          expect(_name(tester), rest);
          await tester.pumpAndSettle();
        }
      });

      testWidgets('a write under way says nothing yet and takes no other '
          'press', (tester) async {
        final under = Completer<void>();
        var writes = 0;
        write = () {
          writes++;
          return under.future;
        };
        await pump(tester);
        await press(tester);
        await press(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect((writes, _name(tester)), (1, rest));
        under.complete();
        await tester.pump();
        await tester.pump();
        expect(_name(tester), 'Copied');
        await tester.pumpAndSettle(CloudyMotion.copied);
      });

      testWidgets(
        'an app that builds anew while it writes still shows how that '
        'write went',
        (tester) async {
          final under = Completer<void>();
          write = () => under.future;
          await pump(tester);
          await press(tester);
          rebuild(() => write = () {});
          await tester.pump();
          under.completeError(StateError('refused'));
          await tester.pump();
          await tester.pump();
          expect(_name(tester), "Couldn't copy");
          await tester.pumpAndSettle(CloudyMotion.copied);
        },
      );

      testWidgets('left in the middle it leaves nothing behind', (
        tester,
      ) async {
        final under = Completer<void>();
        write = () => under.future;
        await pump(tester);
        await press(tester);
        await tester.pumpWidget(const SizedBox());
        under.completeError(StateError('refused'));
        await tester.pump();
        write = () {};
        await pump(tester);
        await press(tester);
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a good copy comes apart in the accent, holds it half a second, '
      'then fades to the ink round it', (tester) async {
    for (final reduce in [false, true]) {
      final why = reduce ? 'reduced motion' : 'motion';
      final show = await _showSign(
        tester,
        CloudyCopyBeatState.rest,
        reduce: reduce,
      );
      var (blue, green, _) = await _tone(tester);
      expect(blue, lessThanOrEqualTo(40), reason: 'rest $why');

      show(CloudyCopyBeatState.copied);
      await tester.pumpAndSettle();
      (blue, green, _) = await _tone(tester);
      expect(green, greaterThanOrEqualTo(50), reason: 'check $why');

      show(CloudyCopyBeatState.rest);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      (blue, _, _) = await _tone(tester);
      expect(blue, greaterThanOrEqualTo(90), reason: 'coming apart $why');

      // The sheets look whole near 190 ms in; the hold counts half a second
      // from there, so by 664 ms the blue still stands, and by 776 ms it is
      // on its way to the icon colour.
      await _pumpFrames(tester, 34);
      expect(
        (await _tone(tester)).$1,
        greaterThanOrEqualTo(135),
        reason: 'held $why',
      );
      await _pumpFrames(tester, 7);
      final (fading, _, _) = await _tone(tester);
      expect(fading, lessThan(125), reason: 'fading $why');
      expect(fading, greaterThan(45), reason: 'still blue on the way $why');
      await tester.pumpAndSettle();
      (blue, green, _) = await _tone(tester);
      expect(blue, lessThanOrEqualTo(40), reason: 'own ink again $why');
      expect(green, lessThanOrEqualTo(10), reason: 'own ink again $why');

      // The same hold, ended by a second copy: it starts from the blue the
      // sheets have.
      show(CloudyCopyBeatState.copied);
      await tester.pumpAndSettle();
      (_, green, _) = await _tone(tester);
      expect(green, greaterThanOrEqualTo(50), reason: 'check again $why');
      show(CloudyCopyBeatState.rest);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await _pumpFrames(tester, 33);
      expect(
        (await _tone(tester)).$1,
        greaterThanOrEqualTo(135),
        reason: 'whole again $why',
      );
      show(CloudyCopyBeatState.copied);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        (await _tone(tester)).$1,
        greaterThanOrEqualTo(90),
        reason: 'second copy starts from blue $why',
      );
      await tester.pumpAndSettle();
      (_, green, _) = await _tone(tester);
      expect(green, greaterThanOrEqualTo(50), reason: 'second check $why');
    }
  });

  testWidgets('only a good copy comes apart in the accent', (tester) async {
    final show = await _showSign(tester, CloudyCopyBeatState.rest);
    show(CloudyCopyBeatState.copied);
    await tester.pumpAndSettle();
    show(CloudyCopyBeatState.rest);
    await tester.pumpAndSettle();
    var (blue, _, _) = await _tone(tester);
    expect(blue, greaterThanOrEqualTo(110), reason: 'a good copy is blue');

    show(CloudyCopyBeatState.failed);
    await tester.pumpAndSettle();
    final (_, green, red) = await _tone(tester);
    expect(green, lessThanOrEqualTo(10), reason: 'not the good check');
    expect(red, greaterThanOrEqualTo(40), reason: 'the error sign');

    show(CloudyCopyBeatState.rest);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    (blue, _, _) = await _tone(tester);
    expect(blue, lessThanOrEqualTo(40), reason: 'comes apart in its own');
    await tester.pumpAndSettle();
    (blue, _, _) = await _tone(tester);
    expect(blue, lessThanOrEqualTo(40), reason: 'stays in its own');
  });

  testWidgets('a copy whose write and check end while no frame draws its '
      'sign comes to its own ink when it is drawn again', (tester) async {
    for (final restFor in const [
      Duration(milliseconds: 100),
      Duration(milliseconds: 700),
    ]) {
      late StateSetter change;
      var state = CloudyCopyBeatState.rest;
      var ticked = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: MediaQuery(
            data: const MediaQueryData(),
            child: Center(
              child: RepaintBoundary(
                key: _sign,
                child: IconTheme(
                  data: IconThemeData(color: cloudyMocha.text3, size: 16),
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      change = setState;
                      return TickerMode(
                        enabled: ticked,
                        child: CloudyCopyGlyph(state: state),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // Covered: the write ends and its check runs out with the ticker off.
      change(() => state = CloudyCopyBeatState.copied);
      await tester.pump();
      await tester.pump(CloudyMotion.copied);
      change(() => state = CloudyCopyBeatState.rest);
      await tester.pump(restFor);
      // Drawn again: the rest of its blue and its fade bring its own ink back.
      change(() => ticked = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final (blue, _, _) = await _tone(tester);
      expect(blue, lessThanOrEqualTo(40), reason: 'drawn after $restFor');
    }
  });

  testWidgets("the half-second hold's timer dies with the sign", (
    tester,
  ) async {
    final show = await _showSign(tester, CloudyCopyBeatState.rest);
    show(CloudyCopyBeatState.copied);
    await tester.pumpAndSettle();
    show(CloudyCopyBeatState.rest);
    await tester.pumpAndSettle();
    expect((await _tone(tester)).$1, greaterThanOrEqualTo(110));
    // Whole and blue with the hold still to run: the test ends on a timer
    // the sign did not take with it.
    await tester.pumpWidget(const SizedBox());
  });
}
