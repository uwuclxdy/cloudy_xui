// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A pill: every colour reads on whatever it lies on, words that do not fit end
// in dots and are heard whole, and one that does something is a button a
// finger can hit.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/tag.dart' show cloudyTagColors;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart' show CloudyToneFills;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/hit_ring.dart';

Widget _app(Widget child, {double scale = 1}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Center(child: child),
  ),
);

void main() {
  test('every pill clears 4.5:1 on the page and on every block', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      final grounds = [
        p.bg,
        for (final tone in CloudyTone.values)
          for (final nested in [false, true])
            CloudyToneFills.of(tone, p, nested: nested).rest,
      ];
      for (final variant in CloudyTagVariant.values) {
        final (:fill, :text) = cloudyTagColors(p, variant);
        for (final ground in grounds) {
          expect(
            contrastRatio(text, Color.alphaBlend(fill, ground)),
            greaterThanOrEqualTo(4.5),
            reason: '$variant on $ground',
          );
        }
      }
    }
  });

  testWidgets('words that do not fit end in dots, in one line, heard whole', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 120,
            child: Row(
              children: [
                Flexible(child: CloudyTag('a long account name', dot: true)),
              ],
            ),
          ),
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      final words = tester.renderObject<RenderParagraph>(
        find.text('a long account name'),
      );
      expect(words.didExceedMaxLines, isTrue);
      expect(tester.getSize(find.byType(CloudyTag)).width, 120);
      expect(
        tester.getSemantics(find.text('a long account name')).label,
        'a long account name',
      );
    }
    handle.dispose();
  });

  testWidgets('a pill that is only read is no button; one that opens or goes '
      'is one, named for what it does', (tester) async {
    final handle = tester.ensureSemantics();
    final ran = <String>[];
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            const CloudyTag('Live'),
            CloudyTag('Needs you', onTap: () => ran.add('open')),
            CloudyTag(
              'errors',
              onRemove: () => ran.add('gone'),
              removeLabel: 'Remove errors filter',
            ),
          ],
        ),
      ),
    );
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          (node.label, node.flagsCollection.isButton),
      ],
      [('Live', false), ('Needs you', true), ('Remove errors filter', true)],
    );
    // The words remove it as the cross does.
    await tester.tap(find.text('errors'));
    await tester.tap(find.text('Needs you'));
    expect(ran, ['gone', 'open']);
    handle.dispose();
  });

  testWidgets('a finger reaches a pill at its full target', (tester) async {
    var taps = 0;
    await expectPhoneRings(
      tester,
      build: () => CloudyTag('+2', onTap: () => taps++),
      box: find.byType(CloudyTag),
      count: () => taps,
      height: 32,
    );
  });
}
