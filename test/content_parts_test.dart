// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small parts: each reads on every ground, says its name once, and stays
// whole with large text.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/icon_tile.dart' show cloudyIconTileColors;
import 'package:cloudy_xui/src/tone.dart' show CloudyToneFills;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

Widget _app(Widget child, {double width = 377, double scale = 1}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: width,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );

void _noop() {}

void main() {
  test('every text and icon of theirs reads on the page and in a block', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      final grounds = [
        p.bg,
        for (final nested in [false, true])
          CloudyToneFills.of(CloudyTone.plain, p, nested: nested).rest,
      ];
      final quiet = cloudyQuietInk(p);
      for (final (name, ink, over, least) in [
        ('label', p.text3, null, 4.5),
        ('quiet label', p.text4, null, 4.5),
        ('annotation', p.accent2, null, 4.5),
        ('more', p.text2, quiet, 4.5),
        ('code word', p.text, quiet, 4.5),
        ('chip', p.text2, p.well, 4.5),
        ('chip off', p.textDisabled, p.well, 4.5),
        ('initials', CloudyMix.accentLabel(p), p.accentQuiet, 4.5),
        ('came', p.text, CloudyMix.tint(p.success, 0.22, p.tintGround, p), 4.5),
        ('went', p.text, CloudyMix.tint(p.danger, 0.22, p.tintGround, p), 4.5),
        ('copied', p.success, p.well, 3.0),
        ('refused', p.danger, p.well, 3.0),
        for (final variant in CloudyIconTileVariant.values)
          (
            '$variant',
            cloudyIconTileColors(p, variant).glyph,
            cloudyIconTileColors(p, variant).fill,
            3.0,
          ),
      ]) {
        for (final ground in grounds) {
          final under = over == null ? ground : Color.alphaBlend(over, ground);
          expect(
            contrastRatio(ink, under),
            greaterThanOrEqualTo(least),
            reason: '$name on $ground',
          );
        }
      }
    }
  });

  testWidgets('each says its name once, and what is only seen says nothing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final (part, heard) in <(Widget, List<(String, bool)>)>[
      (
        const CloudyAvatar(
          label: 'RO',
          semanticLabel: 'Riva Okonkwo',
          presence: CloudyAvatarPresence.busy,
        ),
        [('Riva Okonkwo', false)],
      ),
      (const CloudyLabel('Last night'), [('Last night', false)]),
      (const CloudyAnnot(label: 'Rollout'), [('Rollout', false)]),
      (const CloudyIconTile(CloudyIcons.terminal), []),
      (const CloudySona(), []),
      (
        const CloudySwatch(
          color: Color(0xFF336699),
          onTap: _noop,
          semanticLabel: 'Pick blue',
          label: 'blue',
        ),
        [('Pick blue', true), ('blue', false)],
      ),
      (
        const CloudyEmptyState(
          title: 'No shares yet',
          lede: 'They show up here.',
          drawing: Text('drawing'),
        ),
        [('No shares yet', false), ('They show up here.', false)],
      ),
    ]) {
      await tester.pumpWidget(_app(part));
      expect([
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty)
            (node.label, node.flagsCollection.isButton),
      ], heard);
    }
    handle.dispose();
  });

  testWidgets('a marked row stands where an unmarked one does', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _app(
          Directionality(
            textDirection: direction,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('plain'),
                CloudyAnnot(
                  variant: CloudyAnnotVariant.mark,
                  child: Text('marked'),
                ),
              ],
            ),
          ),
        ),
      );
      double start(String text) => direction == TextDirection.ltr
          ? tester.getTopLeft(find.text(text)).dx
          : tester.getTopRight(find.text(text)).dx;
      expect(start('marked'), start('plain'));
    }
  });

  testWidgets('large text overflows none of them', (tester) async {
    for (final (width, scale) in [(344.0, 1.3), (377.0, 2.0)]) {
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              CloudyAvatar(label: 'WWW'),
              CloudyAnnot(label: 'A rollout with a long name of its own'),
              CloudyImagePlaceholder(
                label: 'a-picture-with-a-long-name.png 1200x900',
                aspectRatio: 4,
              ),
              CloudyEmptyState(
                title: 'Share a folder with somebody',
                lede: 'Whoever has the link can read it at any time.',
                action: Text('Choose a folder'),
                secondAction: Text('Not now'),
              ),
            ],
          ),
          width: width,
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull, reason: '$width at $scale');
      expect(
        tester.getSize(find.textContaining('A rollout')).width,
        lessThan(width),
      );
    }
  });
}
