// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Which way Caret goes when his eye writes an answer.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

/// How Caret leaves his block eye alone while it writes an answer. The way he
/// comes back round it belongs to the way he went.
enum CloudyCaretWay {
  /// He ducks behind his eye: too wide for it at first, then thin, his ears
  /// last.
  ducks,

  /// He backs out past the edge of the screen and leaves his eye standing.
  /// Where that edge is far this way is left out, and an app that has no other
  /// one gets [ducks] there.
  backsOut,

  /// His eye wipes him off the line, and types him again at the end.
  isWiped,
}

/// Draws a way for each answer: every one of them comes before one comes
/// again, each round in an order of its own, and none twice in a row. An
/// answer keeps its way until he is back. Internal.
class CloudyCaretWays {
  /// Constructs it with nothing drawn.
  CloudyCaretWays([math.Random? random]) : _random = random ?? math.Random();

  /// Those of the app, which knows the way of an answer also while its chat is
  /// not there. A test puts its own in their place.
  static CloudyCaretWays ofApp = CloudyCaretWays();

  final math.Random _random;

  // Those of this round that are still to come.
  List<CloudyCaretWay> _round = [];
  CloudyCaretWay? _last;

  // The way of each answer that is being written, also of one whose chat has
  // been left. One that ended while nobody looked is never asked for again, so
  // only the newest are kept.
  final Map<Object, CloudyCaretWay> _of = {};
  static const int _most = 32;

  /// The way of [answer], out of those that [may] be drawn. [nearEdge] says
  /// whether the edge of the screen is close beside him.
  CloudyCaretWay of(
    Object answer,
    Set<CloudyCaretWay> may, {
    required bool nearEdge,
  }) {
    bool fits(CloudyCaretWay way) =>
        may.contains(way) && (nearEdge || way != CloudyCaretWay.backsOut);
    if (_of[answer] case final known? when fits(known)) return known;
    final way = may.any(fits) ? _draw(may, fits) : CloudyCaretWay.ducks;
    _of
      ..remove(answer)
      ..[answer] = way;
    if (_of.length > _most) _of.remove(_of.keys.first);
    return way;
  }

  CloudyCaretWay _draw(
    Set<CloudyCaretWay> may,
    bool Function(CloudyCaretWay way) fits,
  ) {
    bool next(CloudyCaretWay way) => fits(way) && way != _last;
    if (!_round.any(next)) _round = [...may]..shuffle(_random);
    // One that is alone comes every time.
    final way = _round.firstWhere(next, orElse: () => _round.firstWhere(fits));
    _round.remove(way);
    return _last = way;
  }

  /// He is back from [answer].
  void isOver(Object answer) => _of.remove(answer);
}
