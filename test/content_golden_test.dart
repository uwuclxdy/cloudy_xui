// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The content families in three pictures: an answer, the notices, and the small
// parts; both brightnesses, both text scales, on the page and card grounds, at
// a phone's width. No part of another family stands in them.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

CloudyProseParagraph _p(String text) =>
    CloudyProseParagraph(TextSpan(text: text));

Widget _answer() => CloudyProse(
  children: [
    const CloudyProseHeading(level: 1, text: 'Two copies at once'),
    CloudyProseParagraph(
      TextSpan(
        children: [
          const TextSpan(text: 'The photo copy, '),
          CloudyProse.code('photo-copy.timer'),
          const TextSpan(text: ', starts while the backup still reads.'),
        ],
      ),
    ),
    const CloudyProseHeading(level: 2, text: 'What happens at night'),
    CloudyProseList(
      items: [
        _p('It starts to read'),
        CloudyProse(
          children: [
            _p('Both get slower'),
            CloudyProseList(items: [_p('one arm, two readers')]),
          ],
        ),
      ],
    ),
    const CloudyProseHeading(level: 3, text: 'What to change'),
    CloudyProseList(
      ordered: true,
      start: 9,
      items: [_p('Start it later'), _p('Look at it again')],
    ),
    const CloudyProseHeading(level: 4, text: 'The disk'),
    CloudyProseQuote(child: _p('Its own test found no bad place.')),
    const CloudyCodeBlock(
      code: '[Timer]\n# was 01:00\nOnCalendar=*-*-* 05:00:00',
      fileName: '/etc/systemd/system/photo-copy.timer',
      language: 'ini',
      firstLine: 9,
      marks: [
        CloudyCodeMark(0, 7, CloudyCodeKind.keyword),
        CloudyCodeMark(8, 19, CloudyCodeKind.comment),
      ],
      onCopy: _noop,
    ),
  ],
);

Widget _notices() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: CloudySpace.between,
  children: [
    for (final variant in CloudyCalloutVariant.values)
      CloudyCallout(
        variant: variant,
        title: 'Your card expires in 6 days',
        body: 'Runs keep going until 7 september, then queue.',
        onDismiss: variant == CloudyCalloutVariant.neutral ? null : _noop,
        dismissLabel: 'Dismiss',
      ),
    const CloudyCallout(body: 'Only errors are kept for a week.'),
    const CloudyNotices(
      shut: true,
      notices: [
        CloudyCallout(title: 'Some messages may be missing', body: '-'),
        CloudyCallout(
          variant: CloudyCalloutVariant.danger,
          title: 'The computer refused the message',
          body: '-',
        ),
      ],
    ),
  ],
);

Widget _parts() => Builder(
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: CloudySpace.inset,
    children: [
      Wrap(
        spacing: CloudySpace.between,
        runSpacing: CloudySpace.between,
        children: [
          for (final variant in CloudyTagVariant.values)
            CloudyTag(variant.name, variant: variant, dot: variant.index.isOdd),
          const CloudyTag('Open', onTap: _noop),
          const CloudyTag('errors', onRemove: _noop, removeLabel: 'Remove'),
          const SizedBox(
            width: 90,
            child: Row(
              children: [Flexible(child: CloudyTag('a long account name'))],
            ),
          ),
        ],
      ),
      Wrap(
        spacing: CloudySpace.between,
        runSpacing: CloudySpace.between,
        children: [
          for (final size in CloudyAvatarSize.values)
            CloudyAvatar(
              label: 'RO',
              size: size,
              presence: CloudyAvatarPresence.online,
            ),
          const CloudyAvatar(label: '+12', variant: CloudyAvatarVariant.more),
          for (final variant in CloudyIconTileVariant.values)
            CloudyIconTile(CloudyIcons.terminal, variant: variant),
          const CloudySona(),
          const CloudyDiffMark(text: 'came', variant: CloudyDiffVariant.add),
          const CloudyDiffMark(text: 'went', variant: CloudyDiffVariant.remove),
        ],
      ),
      const CloudyCopyChip(value: 'box.example.net:8443', onCopy: _noop),
      CloudySwatch(
        color: CloudyTokens.of(context).palette.accent,
        label: 'Blue',
        selected: true,
      ),
      const CloudyLabel('Last night'),
      const CloudyAnnot(label: 'Rollout'),
      const CloudyLogView(
        head: CloudyCodeHead(language: 'tail'),
        text: '03:12:09 disk 2: read error at sector 88412, trying again',
        scrollFade: false,
      ),
      const CloudyImagePlaceholder(label: 'attic.jpg', aspectRatio: 3),
      const CloudyEmptyState(
        icon: CloudyIcons.folder,
        title: 'No shares yet',
        lede: 'A folder you share shows up here.',
      ),
    ],
  ),
);

void main() {
  for (final (name, build) in [
    ('prose', _answer),
    ('callout', _notices),
    ('content_parts', _parts),
  ]) {
    goldenTest(
      name,
      fileName: name,
      builder: () => GoldenTestGroup(
        children: cloudyCorners(
          namePrefix: name,
          childBuilder: () => SizedBox(width: 377, child: build()),
        ),
      ),
    );
  }
}
