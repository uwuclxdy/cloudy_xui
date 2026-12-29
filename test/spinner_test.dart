// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySpinner pins: dots that can be made out on their ground, staying in
// line under reduced motion, and what a screen reader hears of them.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/painted.dart';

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

final Finder _mark = find.descendant(
  of: find.byType(CloudySpinner),
  matching: find.byType(CustomPaint),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets(
      '${brightness.name} standalone dots clear the 3:1 graphics floor',
      (tester) async {
        await tester.pumpWidget(
          _app(const CloudySpinner(), brightness: brightness),
        );
        await tester.pump(const Duration(milliseconds: 200));
        final painted = circlesOf(tester, _mark).first.color;
        for (final (groundName, ground) in [
          ('page', p.bg),
          ('card', p.surface1),
        ]) {
          expect(
            _contrast(Color.alphaBlend(painted, ground), ground),
            greaterThanOrEqualTo(3),
            reason: 'dots on $groundName',
          );
        }
      },
    );
  }

  testWidgets('a room wider than the mark leaves it its size, where the words '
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
      expect(
        tester.getRect(_mark).shift(-room),
        Rect.fromLTWH(left, 0, 16, 16),
      );
    }
  });

  testWidgets('under reduced motion no dot moves, and one after the other '
      'pales to half', (tester) async {
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    await tester.pump(const Duration(milliseconds: 200));
    final least = [1.0, 1.0, 1.0];
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final dots = circlesOf(tester, _mark);
      expect(
        [for (final dot in dots) dot.centre],
        const [Offset(2, 8), Offset(8, 8), Offset(14, 8)],
      );
      final strengths = [for (final dot in dots) dot.color.a];
      expect(strengths.where((one) => one < 1).length, lessThanOrEqualTo(1));
      for (var dot = 0; dot < 3; dot++) {
        least[dot] = math.min(least[dot], strengths[dot]);
      }
    }
    expect(least, everyElement(moreOrLessEquals(0.5, epsilon: 0.02)));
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
