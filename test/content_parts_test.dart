// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small parts: each reads on every ground, says its name once, and stays
// whole with large text.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/avatar.dart' show cloudyFaceColours;
import 'package:cloudy_xui/src/copy_chip.dart' show cloudyCopyChipGround;
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/icon_tile.dart' show cloudyIconTileColors;
import 'package:cloudy_xui/src/sky.dart' show cloudySkyLight;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/thin_ground.dart' show cloudyThinGround;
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

// One of each colour a face has.
const List<String> _faces = ['A', 'B', 'C', 'D', 'E'];

void main() {
  test('a face keeps its colour from one run of the app and one release to '
      'the next', () {
    // By hand: ((7 * 31 + 77) * 31 + 79) % 9973 is 9193, and 9193 % 5 is 3:
    // the fourth hue, 55.
    expect(cloudyFaceColours(cloudyMocha, 'MO').fill, const Color(0xFFDDA783));
    expect({
      for (final label in _faces) cloudyFaceColours(cloudyMocha, label).fill,
    }, hasLength(5));
  });

  test('every text and icon of theirs reads on the page and in a block', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      final grounds = [
        p.bg,
        for (final tone in CloudyTone.values)
          for (final nested in [false, true])
            CloudyToneFills.of(tone, p, nested: nested).rest,
      ];
      final quiet = cloudyQuietInk(p);
      for (final (name, ink, over, least) in [
        ('label', p.text, null, 4.5),
        ('quiet label', p.text4, null, 4.5),
        ('annotation', p.accent2, null, 4.5),
        ('more', p.text2, quiet, 4.5),
        ('code word', p.text, quiet, 4.5),
        ('chip', p.text, quiet, 4.5),
        ('chip off', p.text4, cloudyCopyChipGround(p, on: false), 4.5),
        for (final label in _faces) ...[
          (
            'initials $label',
            cloudyFaceColours(p, label).ink,
            cloudyFaceColours(p, label).fill,
            4.5,
          ),
          ('face $label', cloudyFaceColours(p, label).fill, null, 3.0),
        ],
        ('there', p.success, null, 3.0),
        ('away', p.warning, null, 3.0),
        ('busy', p.danger, null, 3.0),
        ('spinner', p.accent, null, 3.0),
        ('came', p.success, cloudyThinGround(p.success, p), 4.5),
        ('went', p.dangerText, cloudyThinGround(p.danger, p), 4.5),
        ('flag', p.accent2, cloudyThinGround(p.accent2, p), 4.5),
        ('marked words', p.text4, cloudyThinGround(p.accent2, p), 4.5),
        ('under the light', p.text4, cloudySkyLight(p), 4.5),
        ('copied', p.success, quiet, 3.0),
        ('refused', p.danger, quiet, 3.0),
        ('not saved', p.warning, cloudyThinGround(p.warning, p), 3.0),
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
      (
        const CloudyDiffMark(text: '30', variant: CloudyDiffVariant.remove),
        [('removed 30', false)],
      ),
      (
        const CloudyDiffMark(
          text: '7',
          variant: CloudyDiffVariant.add,
          words: CloudyDiffWords(added: 'new:'),
        ),
        [('new: 7', false)],
      ),
      (const CloudyIconTile(CloudyIcons.terminal), []),
      (const CloudySona(), []),
      for (final width in [40.0, 240.0])
        (
          SizedBox(
            width: width,
            child: const CloudyImagePlaceholder(label: 'the cabin'),
          ),
          [('the cabin', false)],
        ),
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

  testWidgets('the name picks the same colour as the disc, once', (
    tester,
  ) async {
    var picked = 0;
    await tester.pumpWidget(
      _app(
        CloudySwatch(
          color: cloudyMocha.accent,
          label: 'Blue',
          semanticLabel: 'Pick blue',
          onTap: () => picked++,
        ),
      ),
    );
    await tester.tap(find.text('Blue'));
    expect(picked, 1);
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
