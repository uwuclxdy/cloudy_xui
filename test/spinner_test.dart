// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySpinner pins: a ring that can be made out on its ground, standing
// still under reduced motion, and what a screen reader hears of it.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Center(child: child),
    ),
  ),
);

CustomPaint _ring(WidgetTester tester, [Finder? of]) =>
    tester.widget<CustomPaint>(
      find.descendant(
        of: of ?? find.byType(CloudySpinner),
        matching: find.byType(CustomPaint),
      ),
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// How much of a round the ring stands turned.
double _turn(WidgetTester tester) =>
    (_ring(tester).painter! as CloudyRingPainter).turn.value;

/// Whether the ring turns: its phase is the clock's, so only a change shows it.
Future<bool> _turns(WidgetTester tester) async {
  final before = _turn(tester);
  await tester.pump(const Duration(milliseconds: 100));
  return _turn(tester) != before;
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets(
      '${brightness.name} standalone ring clears the 3:1 graphics floor',
      (tester) async {
        await tester.pumpWidget(
          _app(const CloudySpinner(), brightness: brightness, reduce: true),
        );
        final painted = (_ring(tester).painter! as CloudyRingPainter).color;
        for (final (groundName, ground) in [
          ('page', p.bg),
          ('card', p.surface1),
        ]) {
          expect(
            _contrast(Color.alphaBlend(painted, ground), ground),
            greaterThanOrEqualTo(3),
            reason: 'ring on $groundName',
          );
        }
      },
    );
  }

  testWidgets('a room wider than the ring leaves it its size, where the words '
      'of the room begin', (tester) async {
    for (final (direction, left) in [
      (TextDirection.ltr, 0.0),
      (TextDirection.rtl, 300.0 - 16),
    ]) {
      await tester.pumpWidget(
        _app(
          Directionality(
            textDirection: direction,
            child: const SizedBox(width: 300, child: CloudySpinner()),
          ),
          reduce: true,
        ),
      );
      final room = tester.getTopLeft(find.byType(CloudySpinner));
      final ring = tester.getRect(
        find.descendant(
          of: find.byType(CloudySpinner),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(ring.shift(-room), Rect.fromLTWH(left, 0, 16, 16));
    }
  });

  testWidgets('under reduced motion the ring stands still and stays', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_turn(tester), 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('switching to reduced motion mid-turn drops the turn', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySpinner()));
    expect(await _turns(tester), isTrue);
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_turn(tester), 0);
  });

  testWidgets('a labelled spinner announces politely, as role=status', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudySpinner(semanticLabel: 'Loading results'), reduce: true),
    );
    expect(
      tester.getSemantics(find.byType(CloudySpinner)),
      matchesSemantics(label: 'Loading results', isLiveRegion: true),
    );
    handle.dispose();
  });

  for (final (name, host) in <(String, Widget Function(Widget))>[
    ('a tappable card', (c) => CloudyCard(onTap: () {}, child: c)),
    ('a Semantics container', (c) => Semantics(container: true, child: c)),
  ]) {
    testWidgets('a labelled spinner in $name is a live region of its own, '
        'never the host merged into one', (tester) async {
      // A flag merged up turns the host's whole node into the live region,
      // which then speaks the host's text with the spinner's.
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          host(
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Results'),
                CloudySpinner(semanticLabel: 'Retrying'),
              ],
            ),
          ),
          reduce: true,
        ),
      );
      final live = find.semantics
          .byFlag(ui.SemanticsFlag.isLiveRegion)
          .evaluate()
          .map((n) => n.label);
      expect(live, ['Retrying']);
      final hostNode = find.semantics.byLabel('Results').evaluate().single;
      expect(hostNode.flagsCollection.isLiveRegion, isFalse);
      handle.dispose();
    });
  }

  testWidgets('a blank label is no label, and a padded one speaks trimmed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final blank in ['  ', '']) {
      await tester.pumpWidget(
        _app(CloudySpinner(semanticLabel: blank), reduce: true),
      );
      expect(
        find.semantics.byFlag(ui.SemanticsFlag.isLiveRegion).evaluate(),
        isEmpty,
        reason: '"$blank"',
      );
    }
    await tester.pumpWidget(
      _app(const CloudySpinner(semanticLabel: ' Retrying\n'), reduce: true),
    );
    expect(
      find.semantics
          .byFlag(ui.SemanticsFlag.isLiveRegion)
          .evaluate()
          .map((n) => n.label),
      ['Retrying'],
    );
    handle.dispose();
  });

  testWidgets('an unlabelled spinner adds no semantics node', (tester) async {
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    expect(
      find.descendant(
        of: find.byType(CloudySpinner),
        matching: find.byType(Semantics),
      ),
      findsNothing,
    );
  });
}
