// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Words that break their lines anew while they fly: a message is narrower than
// the typing box it was written in. Row by row, from the first down: the words
// a row has no room for go, the ones that stay move aside for those that come
// from the row before, and these come up in the gap. A row that keeps few of
// its words empties and fills again. So no two texts ever lie over each other,
// and at both ends of the way the words stand exactly as a text of that width
// does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// One text at two widths, and every place between. Internal.
class CloudyLinesAnew {
  CloudyLinesAnew._(
    this._before,
    this._after,
    this._aside,
    this._rows,
    this._nudge,
  );

  /// [text] from the width [from] to the width [to]; null when its lines break
  /// alike at both.
  static CloudyLinesAnew? between(
    InlineSpan text, {
    required double from,
    required double to,
    required TextDirection direction,
    required TextScaler scaler,
    StrutStyle? strut,
  }) {
    TextPainter at(double width) => TextPainter(
      text: text,
      textDirection: direction,
      textScaler: scaler,
      strutStyle: strut,
    )..layout(maxWidth: width);
    final before = at(from);
    final after = at(to);
    final ltr = direction == TextDirection.ltr;
    // Both hang on the side their words begin at.
    final aside = ltr ? 0.0 : after.width - before.width;
    final rows = _rowsOf(
      text.toPlainText(),
      _Reader(before, aside),
      _Reader(after, 0),
    );
    if (rows == null) {
      before.dispose();
      after.dispose();
      return null;
    }
    return CloudyLinesAnew._(
      before,
      after,
      aside,
      rows,
      ltr == from > to ? _least : -_least,
    );
  }

  final TextPainter _before;
  final TextPainter _after;

  // How far aside of the one the other begins.
  final double _aside;
  final List<_Row> _rows;

  // How far aside a row that empties and fills goes, toward the side its words
  // move on to.
  final double _nudge;
  static const double _least = 20;

  // A row that would have to slide farther than this empties and fills instead.
  static const double _most = 84;

  // By how much of the way the last row is behind the first.
  static const double _late = 0.45;

  /// How far the edge beside the words has gone, [share] of the way on. It goes
  /// in once the words that stood there have gone, and out before others come.
  double edge(double share) =>
      _soft(_narrows ? (share - 0.2) / 0.8 : share / 0.8);

  bool get _narrows => _before.width > _after.width;

  /// How much wider and higher its ground is than at the end, [share] of the
  /// way on.
  Offset more(double share) => Offset(
    (_before.width - _after.width) * (1 - edge(share)),
    (_before.height - _after.height) * (1 - _soft(share)),
  );

  static final RegExp _word = RegExp(r'\S+');

  // The rows of both, each beside the one it turns into: counted from the start
  // of a paragraph, since a new row of one moves all the later ones down.
  static List<_Row>? _rowsOf(String text, _Reader from, _Reader to) {
    final rows = <(int, int), _Row>{};
    var paragraph = 0;
    var alike = true;
    var end = 0;
    for (final word in _word.allMatches(text)) {
      final breaks = '\n'.allMatches(text.substring(end, word.start)).length;
      end = word.end;
      if (breaks > 0) {
        paragraph += breaks;
        from.begin();
        to.begin();
      }
      // One longer than a line is a piece in each of several.
      final old = from.read(word);
      final now = to.read(word);
      bool same((int, (int, Rect)) piece) {
        final (i, (line, box)) = piece;
        final (its, other) = now[i];
        return line == its && (box.width - other.width).abs() < 0.5;
      }

      final stays = old.length == now.length && old.indexed.every(same);
      if (!stays) alike = false;
      _Row row(int line) => rows[(paragraph, line)] ??= _Row();
      if (stays) {
        for (final (i, (line, box)) in old.indexed) {
          row(line).keep(box, now[i].$2);
        }
        continue;
      }
      for (final (line, box) in old) {
        row(line).lose(box);
      }
      for (final (line, box) in now) {
        row(line).get(box);
      }
    }
    if (alike) return null;
    return [...rows.values]..sort((a, b) => a.top.compareTo(b.top));
  }

  static double _soft(double t) {
    final at = t.clamp(0.0, 1.0);
    return at * at * (3 - 2 * at);
  }

  static Rect _line(Rect words) =>
      Rect.fromLTRB(-10000, words.top, 10000, words.bottom);

  /// Draws it [share] of the way on, over a plain [ground]: that lies over what
  /// comes and goes as far as it is not there.
  void paint(Canvas canvas, Offset offset, double share, Color ground) {
    final all = _soft(share);
    void draw(
      TextPainter text,
      Rect? part, {
      required double down,
      double aside = 0,
      double shows = 1,
    }) {
      if (part == null || shows <= 0) return;
      final at = offset + Offset(aside, down);
      // A little more at both ends, for the soft edge of a letter.
      final seen = Rect.fromLTRB(
        part.left - 0.5,
        part.top,
        part.right + 0.5,
        part.bottom,
      ).shift(at);
      canvas
        ..save()
        ..clipRect(seen);
      text.paint(
        canvas,
        identical(text, _before) ? at.translate(_aside, 0) : at,
      );
      if (shows < 1) {
        canvas.drawRect(
          seen.inflate(1),
          Paint()..color = ground.withValues(alpha: ground.a * (1 - shows)),
        );
      }
      canvas.restore();
    }

    for (final (i, row) in _rows.indexed) {
      final behind = _rows.length < 2 ? 0.0 : _late * i / (_rows.length - 1);
      final at = (share * (1 + _late) - behind).clamp(0.0, 1.0);
      final sinks = row.sinks;
      final (old, now) = (sinks * all, sinks * (all - 1));
      // Whole at both ends of the way, and all the way where nothing changes:
      // a letter can reach out of the box that is told for its word.
      if (at == 0 && row.old != null) {
        draw(_before, _line(row.old!), down: old);
        continue;
      }
      if (row.now != null &&
          (at == 1 || row.goes.isEmpty && row.comes.isEmpty)) {
        draw(_after, _line(row.now!), down: now);
        continue;
      }
      final aside = row.aside;
      if (aside != null && aside.abs() <= _most) {
        final yet = aside * (_soft((at - 0.2) / 0.55) - 1);
        for (final part in row.goes) {
          draw(_before, part, down: old, shows: 1 - at / 0.35);
        }
        for (final part in row.comes) {
          draw(_after, part, down: now, shows: (at - 0.65) / 0.35);
        }
        for (final part in row.stays) {
          draw(_after, part, aside: yet, down: now);
        }
        continue;
      }
      final way = _soft(at);
      draw(
        _before,
        row.old,
        aside: _nudge * way,
        down: old,
        shows: 1 - way / 0.5,
      );
      // A row there was none for waits until the ones below it have made room.
      final waits = row.old == null;
      draw(
        _after,
        row.now,
        aside: waits ? 0 : _nudge * (way - 1),
        down: now,
        shows: waits ? (math.min(way, all) - 0.7) / 0.3 : (way - 0.5) / 0.5,
      );
    }
  }

  /// Frees its texts.
  void dispose() {
    _before.dispose();
    _after.dispose();
  }
}

/// Says in which line of its paragraph each word stands, read one by one.
class _Reader {
  _Reader(this._text, this._aside);

  final TextPainter _text;
  final double _aside;
  int _line = 0;
  double? _middle;

  void begin() {
    _line = 0;
    _middle = null;
  }

  List<(int, Rect)> read(RegExpMatch word) {
    final pieces = <(int, Rect)>[];
    for (final box in _text.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    )) {
      final rect = box.toRect().translate(_aside, 0);
      if (_middle case final middle?
          when rect.center.dy > middle + rect.height / 2) {
        _line++;
      }
      _middle = rect.center.dy;
      pieces.add((_line, rect));
    }
    return pieces;
  }
}

/// One row, before and after.
class _Row {
  /// All of its words before; those of them it loses.
  Rect? old;
  final List<Rect> goes = [];

  /// All of its words after; those of them it gets, and those it had.
  Rect? now;
  final List<Rect> comes = [];
  final List<Rect> stays = [];

  /// How far aside the words go that stay; null with none.
  double? aside;

  double get top => (now ?? old)!.top;

  /// How far down it goes.
  double get sinks => switch ((old, now)) {
    (final old?, final now?) => now.top - old.top,
    _ => 0,
  };

  void keep(Rect from, Rect to) {
    aside ??= to.left - from.left;
    // A mark at the far end of a line of the other direction has a way of its
    // own.
    if ((to.left - from.left - aside!).abs() > 0.5) {
      lose(from);
      return get(to);
    }
    old = _with(old, from);
    now = _with(now, to);
    _join(stays, to);
  }

  void lose(Rect word) {
    old = _with(old, word);
    _join(goes, word);
  }

  void get(Rect word) {
    now = _with(now, word);
    _join(comes, word);
  }

  static Rect _with(Rect? all, Rect word) => all?.expandToInclude(word) ?? word;

  // Words side by side are one part, with the space between them.
  static void _join(List<Rect> parts, Rect word) {
    if (parts.lastOrNull case final last?
        when math.max(word.left - last.right, last.left - word.right) <
            word.height / 2) {
      parts.last = last.expandToInclude(word);
    } else {
      parts.add(word);
    }
  }
}
