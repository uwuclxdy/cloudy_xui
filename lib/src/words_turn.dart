// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How the letters of one line become those of the next: which of them stay,
// where each of the others stands, and when it goes or comes. It reads two
// lines that are laid out and paints nothing. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

/// The times and ways of a turn, those of one letter first.
abstract final class CloudyTurning {
  /// How long a letter takes.
  static const Duration letter = Duration(milliseconds: 240);

  /// Within which time all of them have begun, one after the other along the
  /// line.
  static const Duration spread = Duration(milliseconds: 100);

  /// How long the whole of it takes at the most: a letter that waits until
  /// another one has made room begins later than the others.
  static const Duration time = Duration(milliseconds: 400);

  /// How much later a title says what the line has just said.
  static const Duration later = Duration(milliseconds: 100);

  /// How far a letter goes up, and comes from below, in sizes of its text.
  static const double rise = 0.7;

  /// How far what stays goes to its new place at the most: as far as a letter
  /// is high.
  static const double level = 0.7;

  /// The same for a part of a word that makes room for new letters before it:
  /// over a longer way the word would have a hole until they are there.
  static const double onward = 0.5;

  static double _smooth(double from, double to, double share) {
    final t = ((share - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// How far a letter is on its way at [share] of its time.
  static double way(double share) =>
      Curves.easeOutCubic.transform(share.clamp(0, 1));

  /// How much is seen of a letter that goes.
  static double goes(double share) => 1 - _smooth(0, 0.5, share);

  /// How much is seen of a letter that comes. It is one rise under the one that
  /// goes in the same place at any time, so that both can be told apart.
  static double comes(double share) => _smooth(0.12, 0.7, share);

  /// Both of them where nothing may travel: the one is all but gone before the
  /// other comes.
  static ({double goes, double comes}) stillAt(double share) =>
      (goes: 1 - _smooth(0, 0.5, share), comes: _smooth(0.4, 1, share));
}

/// A letter of a laid out line, with every mark on it, or a word that is only
/// ever drawn whole.
class _Letter {
  _Letter(this.text, this.left, this.right);

  final String text;
  final double left;
  final double right;

  // How far its ink may stand over its sides, where nothing stands next to it.
  double before = 0;
  double after = 0;
}

/// The letters of a line as it stands, cut where it is cut.
class CloudyTurnLine {
  /// Reads [line], which is laid out on one line.
  factory CloudyTurnLine(RenderParagraph line) {
    final words = <List<_Letter>>[];
    final said = line.text.toPlainText(includeSemanticsLabels: false);
    final signs = <_Letter>[];
    var at = 0;
    for (final sign in said.characters) {
      final boxes = line.getBoxesForSelection(
        TextSelection(baseOffset: at, extentOffset: at += sign.length),
      );
      // What the dots of a cut line stand for.
      if (boxes.isEmpty) break;
      signs.add(
        _Letter(
          sign,
          boxes.map((box) => box.left).reduce(math.min),
          boxes.map((box) => box.right).reduce(math.max),
        ),
      );
    }
    // The dots have no box of their own: that of the last letter holds them.
    if (line.didExceedMaxLines && signs.isNotEmpty) {
      final last = signs.removeLast();
      signs.add(_Letter('${last.text}\u2026', last.left, last.right));
    }
    var inWord = false;
    for (final sign in signs) {
      final letter = sign.text.trim().isNotEmpty;
      if (letter && !inWord) words.add([]);
      if (letter) words.last.add(sign);
      inWord = letter;
    }
    return CloudyTurnLine._(said, line.size.width, [
      for (final word in words)
        if (word.any((letter) => _joins.hasMatch(letter.text)))
          [_whole(word)]
        else
          word,
    ]);
  }

  CloudyTurnLine._(this.said, this.width, this._words) {
    final letters = [..._words.expand((word) => word)]
      ..sort((a, b) => a.left.compareTo(b.left));
    var end = double.negativeInfinity;
    for (final (i, letter) in letters.indexed) {
      final next = i + 1 < letters.length
          ? letters[i + 1].left
          : double.infinity;
      letter
        ..before = letter.left - end > 2 * _over ? _over : 0
        ..after = next - letter.right > 2 * _over ? _over : 0;
      end = letter.right;
    }
  }

  /// All it says, also what is cut off.
  final String said;

  /// How wide the line is.
  final double width;

  final List<List<_Letter>> _words;

  static const double _over = 1.5;

  // Letters of these scripts stand apart. In any other they join, or share a
  // line over them, and a word is cut nowhere.
  static final RegExp _joins = RegExp(
    r'(?!\p{Script=Latin}|\p{Script=Greek}|\p{Script=Cyrillic}|'
    r'\p{Script=Armenian}|\p{Script=Hebrew}|\p{Script=Georgian}|'
    r'\p{Script=Han}|\p{Script=Hiragana}|\p{Script=Katakana}|'
    r'\p{Script=Hangul}|\p{Script=Bopomofo}|\p{Script=Common})\p{L}',
    unicode: true,
  );

  static _Letter _whole(List<_Letter> word) => _Letter(
    word.map((letter) => letter.text).join(),
    word.map((letter) => letter.left).reduce(math.min),
    word.map((letter) => letter.right).reduce(math.max),
  );
}

/// A part of a line that goes or comes.
class CloudyTurnPiece {
  CloudyTurnPiece._(this.left, this.right, this.begins);

  /// Where it stands on its own line.
  final double left;

  /// See [left].
  final double right;

  /// When it begins, in milliseconds.
  double begins;

  /// How much of its time is over at [ms].
  double shareAt(double ms) =>
      ((ms - begins) / CloudyTurning.letter.inMilliseconds).clamp(0.0, 1.0);
}

/// A part that both lines share. It stands still, or goes level to its new
/// place.
class CloudyTurnStay extends CloudyTurnPiece {
  CloudyTurnStay._(super.left, super.right, super.begins, this.from)
    : super._();

  /// How far from its place on the new line it stood on the old one.
  final double from;

  /// How far from its place it stands at [ms].
  double offAt(double ms) => from * (1 - CloudyTurning.way(shareAt(ms)));
}

/// All that happens when one line becomes another.
class CloudyTurnPlan {
  /// How [was] becomes [now], in a text of the size [em]; null stands for no
  /// line. [shift] is how far the left end of the old line lies from that of
  /// the new one.
  factory CloudyTurnPlan(
    CloudyTurnLine? was,
    CloudyTurnLine? now, {
    required double em,
    required double shift,
    required bool rtl,
  }) {
    final old = was?._words ?? const <List<_Letter>>[];
    final next = now?._words ?? const <List<_Letter>>[];
    // The same words in another place go there as one, however far it is.
    final same = was != null && was.said == now?.said;
    final pairs = math.min(old.length, next.length);
    bool equal(int i) =>
        i >= 0 &&
        i < pairs &&
        old[i].length == next[i].length &&
        _alike(old[i], next[i]).$1.length == old[i].length;
    final kept = <_Kept>[
      for (var i = 0; i < pairs; i++)
        if (same)
          _alike(old[i], next[i])
        else
          ..._shared(
            old[i],
            next[i],
            shift,
            em,
            rtl: rtl,
            alone: !equal(i - 1) && !equal(i + 1),
          ),
    ];

    final wide = math.max(was?.width ?? 0, now?.width ?? 0);
    final edge = rtl ? now?.width ?? 0 : 0.0;
    // The next letter begins 12 ms after this one, on a long line sooner.
    final pace = math.min(
      12 / (0.55 * em),
      CloudyTurning.spread.inMilliseconds / math.max(wide, 1),
    );
    double when(double x) => math.max(0, (rtl ? edge - x : x - edge) * pace);

    // What stays is one piece for as long as nothing between changes.
    final stays = <CloudyTurnStay>[];
    List<_Letter> sorted(List<List<_Letter>> words) =>
        [...words.expand((word) => word)]
          ..sort((a, b) => a.left.compareTo(b.left));
    final order = sorted(next);
    final before = sorted(old);
    final partner = <_Letter, _Letter>{
      for (final (a, b) in kept)
        for (var i = 0; i < a.length; i++) b[i]: a[i],
    };
    var left = 0.0;
    var right = 0.0;
    double? from;
    void close() {
      if (from != null) {
        stays.add(
          CloudyTurnStay._(left, right, when(rtl ? right : left), from!),
        );
      }
      from = null;
    }

    _Letter? last;
    for (final letter in order) {
      final its = partner[letter];
      if (its == null) {
        close();
        last = null;
        continue;
      }
      final off = its.left + shift - letter.left;
      final joins =
          last != null &&
          from != null &&
          (off - from!).abs() < 0.1 &&
          before.indexOf(its) == before.indexOf(partner[last]!) + 1;
      if (!joins) {
        close();
        left = letter.left - letter.before;
        from = off;
      }
      right = letter.right + letter.after;
      last = letter;
    }
    close();

    CloudyTurnPiece piece(_Letter letter, double shift) => CloudyTurnPiece._(
      letter.left - letter.before,
      letter.right + letter.after,
      when((letter.left + letter.right) / 2 + shift),
    );
    final olds = {...partner.values};
    final goes = [
      for (final letter in before)
        if (!olds.contains(letter)) piece(letter, shift),
    ];
    final comes = [
      for (final letter in order)
        if (!partner.containsKey(letter)) piece(letter, 0),
    ];
    for (final stay in stays) {
      if (stay.from.abs() < 0.1) continue;
      _makeRoom(stay, goes, comes, shift: shift, em: em, rtl: rtl);
    }
    return CloudyTurnPlan._(stays, goes, comes);
  }

  CloudyTurnPlan._(this.stays, this.goes, this.comes);

  /// What stays, on the new line.
  final List<CloudyTurnStay> stays;

  /// What goes, on the old line.
  final List<CloudyTurnPiece> goes;

  /// What comes, on the new line.
  final List<CloudyTurnPiece> comes;

  /// When the last of them is there, in milliseconds.
  late final double ends = [...stays, ...goes, ...comes].fold(
    0,
    (last, piece) =>
        math.max(last, piece.begins + CloudyTurning.letter.inMilliseconds),
  );

  // A letter that goes is out of the way once it has had so many milliseconds;
  // one that comes is in it after so many.
  static const double _gone = 80;
  static const double _seen = 80;

  // [stay] goes on only where what stood there has gone, and what comes to its
  // old place waits until it has left it.
  static void _makeRoom(
    CloudyTurnStay stay,
    List<CloudyTurnPiece> goes,
    List<CloudyTurnPiece> comes, {
    required double shift,
    required double em,
    required bool rtl,
  }) {
    final way = stay.from.abs();
    // Letters lie over each other by so much unseen. Two words have a space
    // between them, and more than half of that is left then.
    final near = 0.08 * em;
    final right = stay.from < 0;
    final letter = CloudyTurning.letter.inMilliseconds;
    // After how long it has gone so far.
    double after(double far) {
      final left = 1 - (far / way).clamp(0.0, 1.0);
      return letter * (1 - math.pow(left, 1 / 3).toDouble());
    }

    final latest = (CloudyTurning.time.inMilliseconds - letter).toDouble();
    for (final piece in goes) {
      final free = right
          ? piece.left + shift - (stay.right + stay.from)
          : stay.left + stay.from - (piece.right + shift);
      final far = free + near;
      if (free < -way || far >= way) continue;
      stay.begins = math.max(stay.begins, piece.begins + _gone - after(far));
    }
    stay.begins = math.min(stay.begins, latest);
    for (final (i, piece) in comes.indexed) {
      final far =
          (right
              ? piece.right - (stay.left + stay.from)
              : stay.right + stay.from - piece.left) -
          near;
      if (far <= 0 || far > way) continue;
      final from = math.min(stay.begins + after(far) - _seen, latest);
      // Nothing that is read after it comes before it.
      final rest = right != rtl
          ? [piece]
          : right
          ? comes.take(i + 1)
          : comes.skip(i);
      for (final next in rest) {
        next.begins = math.max(next.begins, from);
      }
    }
  }

  // The letters both begin with.
  static _Kept _alike(List<_Letter> a, List<_Letter> b) {
    var long = 0;
    while (long < a.length && long < b.length && a[long].text == b[long].text) {
      long++;
    }
    return (a.sublist(0, long), b.sublist(0, long));
  }

  // The runs of letters that stay of a word that becomes another: of two or
  // more, or the whole word, none of them going too far. A single letter goes
  // only with the word beside it: [alone] it stands still or changes.
  static List<_Kept> _shared(
    List<_Letter> a,
    List<_Letter> b,
    double shift,
    double em, {
    required bool rtl,
    required bool alone,
  }) {
    bool near(int i, int j, {bool whole = false}) {
      final off = (b[j].left - a[i].left - shift) / (rtl ? -em : em);
      if (whole && alone && a.length == 1 && a[i].text.characters.length == 1) {
        return off.abs() <= 0.1;
      }
      return off >= -CloudyTurning.level &&
          off <= (whole ? CloudyTurning.level : CloudyTurning.onward);
    }

    int run(int i, int j) {
      var long = 0;
      while (i + long < a.length &&
          j + long < b.length &&
          a[i + long].text == b[j + long].text &&
          near(i + long, j + long)) {
        long++;
      }
      return long;
    }

    final same =
        a.length == b.length &&
        a.indexed.every(
          (at) =>
              at.$2.text == b[at.$1].text && near(at.$1, at.$1, whole: true),
        );
    if (same) return [(a, b)];
    // Few long runs before many short ones.
    final best = [
      for (var i = 0; i <= a.length; i++) List.filled(b.length + 1, 0),
    ];
    final runs = [
      for (var i = 0; i < a.length; i++)
        [for (var j = 0; j < b.length; j++) run(i, j)],
    ];
    int through(int i, int j) {
      final long = runs[i][j];
      return long < 2 ? -1 : long * long + best[i + long][j + long];
    }

    for (var i = a.length - 1; i >= 0; i--) {
      for (var j = b.length - 1; j >= 0; j--) {
        best[i][j] = [
          best[i + 1][j],
          best[i][j + 1],
          through(i, j),
        ].reduce(math.max);
      }
    }
    final kept = <_Kept>[];
    var i = 0;
    var j = 0;
    while (i < a.length && j < b.length) {
      final long = runs[i][j];
      if (through(i, j) == best[i][j]) {
        kept.add((a.sublist(i, i + long), b.sublist(j, j + long)));
        i += long;
        j += long;
      } else if (best[i + 1][j] == best[i][j]) {
        i++;
      } else {
        j++;
      }
    }
    return kept;
  }
}

typedef _Kept = (List<_Letter> was, List<_Letter> now);
