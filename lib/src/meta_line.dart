// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The meta line a row and the head of its page share: whose it is, where it is,
// how far it has come.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/beads.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/gauge.dart' show CloudyLevel;
import 'package:cloudy_xui/src/one_line.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyHero;
import 'package:cloudy_xui/src/pose.dart' show CloudyTintedGround;
import 'package:cloudy_xui/src/ring.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:material_ui/material_ui.dart';

/// What there is to know about one thing in a line: whose it is as a pill, the
/// place it is in, a detail of that, and how far it has come.
///
/// Give a row its [parts] and the head of the page the line itself:
///
/// ```dart
/// CloudyListRow(
///   id: session.id,
///   title: session.name,
///   meta: CloudyMetaLine(
///     owner: session.account,
///     place: session.folder,
///     detail: session.branch,
///     count: session.steps,
///     done: session.stepsDone,
///     fill: session.memory,
///   ).parts,
/// )
/// CloudyTopBar(
///   title: session.name,
///   titleTag: 'name',
///   meta: CloudyMetaLine(
///     owner: session.account,
///     place: session.folder,
///     count: session.steps,
///     done: session.stepsDone,
///     figure: '58 tok/s',
///   ),
/// )
/// ```
///
/// The [owner] and the [place] stand on both, so they travel with the name when
/// the page grows out of its row, and nothing of them fades.
///
/// Where the room is short the figure leaves first, then the detail and what
/// was said give way, then the place, and the owner last.
class CloudyMetaLine extends StatelessWidget {
  /// Constructs the line.
  const CloudyMetaLine({
    super.key,
    this.owner,
    this.place,
    this.detail,
    this.said,
    this.figure,
    this.count = 0,
    this.done = 0,
    this.fill,
    this.tone,
    this.stale = false,
    this.words = const CloudyMetaLineWords(),
  });

  /// Whose it is, in a pill: an account, a person.
  final String? owner;

  /// Where it is: a folder, a room, a list.
  final String? place;

  /// Which part of the place: a branch, a label. It is quieter than the place.
  final String? detail;

  /// What was said last, for a row that has no line of its own for it.
  final String? said;

  /// A figure that ticks: a speed, a price. It shows whole or not at all.
  final String? figure;

  /// How many steps there are; 0 shows no beads.
  final int count;

  /// How many of them are done.
  final int done;

  /// How full it is, 0 to 1, as a small ring at the line's end; the beads then
  /// stand beside it. Null shows none.
  final double? fill;

  /// Whose colour the beads take; null takes that of the block they lie on.
  final CloudyTone? tone;

  /// Whether it is not from now: the beads lose their colour.
  final bool stale;

  /// What a screen reader calls the drawings.
  final CloudyMetaLineWords words;

  /// The line as the parts of a `CloudyOneLine`, for a row.
  List<Widget> get parts => _parts(low: false);

  // In a head the pill is [low], no higher than the words beside it, because
  // the name stands close over them.
  List<Widget> _parts({required bool low}) {
    final fill = this.fill;
    final beads = count == 0
        ? null
        : CloudyBeads(
            count: count,
            done: done,
            tone: tone,
            stale: stale,
            semanticLabel: words.steps,
          );
    return [
      if (owner case final owner?)
        CloudyLinePart(
          key: const ValueKey('owner'),
          gives: 3,
          child: CloudyHero(
            tag: 'owner',
            child: low ? _LowPill(owner) : CloudyTag(owner),
          ),
        ),
      if (place case final place?)
        CloudyLinePart(
          key: const ValueKey('place'),
          gives: 2,
          least: 64,
          child: CloudyHero(
            tag: 'place',
            child: _Place(cloudyDrawnWords(place)),
          ),
        ),
      if (said case final said?)
        CloudyLinePart(
          key: const ValueKey('said'),
          gives: 1,
          child: _Words(said),
        ),
      if (detail case final detail?)
        CloudyLinePart(
          key: const ValueKey('detail'),
          gives: 1,
          parted: place != null,
          child: _Words(cloudyDrawnWords(detail)),
        ),
      if (beads != null && fill == null)
        KeyedSubtree(key: const ValueKey('steps'), child: beads),
      if (figure case final figure?)
        CloudyLinePart.spare(
          key: const ValueKey('figure'),
          child: _Words(figure, ticks: true),
        ),
      if (beads != null && fill != null)
        CloudyLinePart.end(key: const ValueKey('steps'), child: beads),
      if (fill != null)
        CloudyLinePart.end(
          key: const ValueKey('fill'),
          child: CloudyRing(
            value: fill,
            size: CloudyRingSize.row,
            variant: fill >= _full ? CloudyLevel.warning : CloudyLevel.normal,
            semanticLabel: words.fill,
          ),
        ),
    ];
  }

  // From here on a ring warns.
  static const double _full = 0.8;

  @override
  Widget build(BuildContext context) => CloudyOneLine(parts: _parts(low: true));
}

/// A `CloudyTag` whose ground is no higher than its words. It takes the room of
/// a whole one, so that the one of a row becomes this one where it stands.
class _LowPill extends StatelessWidget {
  const _LowPill(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final (:fill, :text) = cloudyTagColors(p, CloudyTagVariant.standard);
    // On a light page a dark ink shows more than a light one on a dark page.
    final light = Theme.of(context).brightness == Brightness.light;
    return CloudyClock(
      builder: (context, vsync) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: CloudyTintedGround(
          vsync: vsync,
          colour: light ? fill.withValues(alpha: fill.a * 0.8) : fill,
          corners: CloudyRadii.allPill,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: CloudyWords(
              name,
              vsync: vsync,
              style: CloudyType.word.copyWith(color: text),
              glidesWidth: true,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

/// What a screen reader calls the drawings of a [CloudyMetaLine].
@immutable
class CloudyMetaLineWords {
  /// Constructs the words.
  const CloudyMetaLineWords({
    // PLACEHOLDER(copy)
    this.steps = 'Steps',
    // PLACEHOLDER(copy)
    this.fill = 'Context',
  });

  /// The beads.
  final String steps;

  /// The ring.
  final String fill;
}

class _Place extends StatelessWidget {
  const _Place(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => _Words(
    name,
    style: CloudyType.group.copyWith(
      color: CloudyTokens.of(context).palette.text3,
    ),
  );
}

/// Words that turn into others in their place.
class _Words extends StatelessWidget {
  const _Words(this.words, {this.style, this.ticks = false});

  final String words;
  final TextStyle? style;

  /// Whether they change all the time: then they are only written anew, because
  /// moving from one figure into the next would cost a picture in every frame.
  final bool ticks;

  @override
  Widget build(BuildContext context) {
    final style =
        this.style ??
        CloudyType.note.copyWith(
          color: CloudyTokens.of(context).palette.text4,
          // Words with a figure among them, not a column: figures of one width
          // would tear a 1 out of its number.
          fontFeatures: const [],
        );
    if (ticks) return Text(words, style: style);
    return CloudyClock(
      builder: (context, vsync) => CloudyWords(
        words,
        vsync: vsync,
        glidesWidth: true,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}
