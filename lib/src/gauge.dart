// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the meter, the ring and the beads share: the numbers a gauge runs (its
// level, its limit, its colour) and the line a meter fills. A gauge moves by
// painting alone: no widget is built and nothing is laid out on its way.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// What a meter or a ring says about its level.
enum CloudyLevel {
  /// In the accent: the one level that counts here.
  normal,

  /// Quiet: one of several beside the one that counts, or any level in a row.
  /// On a ring it is as [normal].
  quiet,

  /// Past its limit, or close to full.
  warning,

  /// Full, or over what there is.
  over,

  /// There is no reading: dots in place of the gauge, so that it never looks
  /// like nothing used.
  unknown,

  /// The reading is on its way: a still placeholder, or an arc that turns.
  loading,
}

/// The free part of a gauge: quiet on every ground, a status one included.
Color cloudyGaugeFree(CloudyPalette p) => p.text4.withValues(alpha: 0.22);

/// A bar on a lifted block must still be distinct from the unfilled bed.
Color cloudyBarAccent(CloudyPalette p, CloudyGround? ground) {
  if (ground == null) return p.accent;
  final fills = ground.fills(p);
  final ink = p.accent.computeLuminance() + 0.05;
  for (final surface in [fills.rest, fills.up]) {
    final bed = Color.alphaBlend(cloudyGaugeFree(p), surface);
    final light = bed.computeLuminance() + 0.05;
    if (math.max(ink, light) < 3 * math.min(ink, light)) return p.accentText;
  }
  return p.accent;
}

/// A colour that crosses over when what it says changes, and turns round from
/// where it stands when the change is taken back. Another colour for the same
/// state (a theme on its way) is taken as it is.
class _TintRun {
  /// A colour standing at [_to], which says [_state].
  _TintRun(this._vsync, this._to, this._state) : _from = _to;

  final TickerProvider _vsync;
  Color _from;
  Color _to;
  Object _state;
  Object? _fromState;
  CloudyGlide? _share;

  /// Runs while the colour crosses over; null until the first time.
  CloudyGlide? get share => _share;

  /// The colour now.
  Color now(CloudyPalette p) => switch (_share) {
    final share? when share.moving => cloudyOklabLerp(
      _from,
      _to,
      share.value.clamp(0, 1),
      p.declared,
    ),
    _ => _to,
  };

  /// Heads for [color], which says [state].
  void head(BuildContext context, Color color, Object state, CloudyPalette p) {
    if (state == _state) {
      _to = color;
      return;
    }
    final share = _share ??= CloudyGlide(vsync: _vsync, value: 1);
    if (share.moving && state == _fromState) {
      final (at, speed) = (share.value, share.speed);
      _from = _to;
      share
        ..hold(1 - at)
        ..go(context, 1, speed: -speed, moves: false);
    } else {
      _from = now(p);
      share
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    _fromState = _state;
    _state = state;
    _to = color;
  }

  /// Frees its ticker.
  void dispose() => _share?.dispose();
}

/// What a gauge says about its reading.
enum CloudyReading {
  /// It is known.
  fresh,

  /// It is from before: a line turns to stripes.
  stale,

  /// There is none: dots stand in place of the gauge, so that it never looks
  /// like nothing used.
  none,
}

/// The numbers of one gauge. Each makes its ticker at its first move: a list
/// may show a hundred gauges, and most never move.
class CloudyGaugeRun {
  /// A gauge standing at [_toLevel] and [_toLimit], in [color].
  CloudyGaugeRun(
    this._vsync, {
    required double level,
    required Color color,
    required Object state,
    double? limit,
    this._reading = CloudyReading.fresh,
  }) : _toLevel = level,
       _toLimit = limit,
       _tint = _TintRun(_vsync, color, state);

  final TickerProvider _vsync;
  final _TintRun _tint;
  double _toLevel;
  double? _toLimit;
  CloudyReading _reading;
  CloudyGlide? _level;
  CloudyGlide? _limit;
  CloudyGlide? _marked;
  CloudyGlide? _old;
  CloudyGlide? _none;

  /// How full it stands now. It never passes its goal by more than a finger
  /// would see, and a painter still clamps it.
  double get level => _level?.value ?? _toLevel;

  /// Where its limit stands now; null for one there never was.
  double? get limit => _limit?.value ?? _toLimit;

  /// How far the mark of its limit is shown now.
  double get marked =>
      (_marked?.value ?? (_toLimit == null ? 0 : 1)).clamp(0.0, 1.0);

  /// How far it says that its reading is old.
  double get old => (_old?.value ?? (_reading == CloudyReading.stale ? 1 : 0))
      .clamp(0.0, 1.0);

  /// How far it says that there is no reading.
  double get none => (_none?.value ?? (_reading == CloudyReading.none ? 1 : 0))
      .clamp(0.0, 1.0);

  /// Its colour now.
  Color color(CloudyPalette p) => _tint.now(p);

  /// Runs while any of its numbers moves.
  Listenable get repaint =>
      Listenable.merge([_level, _limit, _marked, _old, _none, _tint.share]);

  /// Heads for new numbers; those that stay where they are do nothing.
  void head(
    BuildContext context, {
    required double level,
    required Color color,
    required Object state,
    required CloudyPalette palette,
    double? limit,
    CloudyReading reading = CloudyReading.fresh,
  }) {
    if (level != _toLevel) {
      final from = _toLevel;
      _toLevel = level;
      (_level ??= CloudyGlide(vsync: _vsync, value: from)).go(context, level);
    }
    if (limit != _toLimit) _headLimit(context, limit);
    if (reading != _reading) {
      final last = _reading;
      _reading = reading;
      _old = _headShare(context, _old, last, CloudyReading.stale);
      _none = _headShare(context, _none, last, CloudyReading.none);
    }
    _tint.head(context, color, state, palette);
  }

  void _headLimit(BuildContext context, double? limit) {
    final from = _toLimit;
    final marked = _marked ??= CloudyGlide(
      vsync: _vsync,
      value: from == null ? 0 : 1,
    );
    final at = _limit ??= CloudyGlide(vsync: _vsync, value: from ?? limit!);
    _toLimit = limit;
    // It fades where it stood.
    if (limit != null) {
      // One that is out of sight has no way to go.
      if (marked.value == 0) {
        at.hold(limit);
      } else {
        at.go(context, limit);
      }
    }
    marked.go(context, limit == null ? 0 : 1, moves: false);
  }

  CloudyGlide? _headShare(
    BuildContext context,
    CloudyGlide? share,
    CloudyReading last,
    CloudyReading says,
  ) {
    if (share == null && last != says && _reading != says) return null;
    return (share ?? CloudyGlide(vsync: _vsync, value: last == says ? 1 : 0))
      ..go(context, _reading == says ? 1 : 0, moves: false);
  }

  /// Frees its tickers.
  void dispose() {
    _level?.dispose();
    _limit?.dispose();
    _marked?.dispose();
    _old?.dispose();
    _none?.dispose();
    _tint.dispose();
  }
}

/// A limit that a finger can move: where it stands, how far a finger has it,
/// and how it is drawn. `ring` is null without the focus; `still` fades
/// between its two sizes instead of growing.
typedef CloudyLimitBar = ({
  ValueListenable<double> at,
  ValueListenable<double> down,
  Color ink,
  Color? ring,
  bool still,
});

/// A meter's line at the numbers of a [CloudyGaugeRun].
class CloudyLinePainter extends CustomPainter {
  /// Paints [run].
  CloudyLinePainter({
    required this.run,
    required this.palette,
    required this.reading,
    required this.rtl,
    required this.to,
    this.bar,
  }) : super(repaint: Listenable.merge([run.repaint, bar?.at, bar?.down]));

  /// The numbers.
  final CloudyGaugeRun run;

  /// The colours round the filled part.
  final CloudyPalette palette;

  /// What the filled part says.
  final CloudyReading reading;

  /// Whether the line fills from the right.
  final bool rtl;

  /// Where the numbers head: another goal paints again even when no number
  /// runs.
  final (double, double?, Color) to;

  /// The limit a finger can move, which parts the line; null for a mark that
  /// stands still.
  final CloudyLimitBar? bar;

  /// How far the limit's mark stands out of the line on both sides, and half
  /// the gap it keeps in it.
  static const double _out = 3;

  /// How near the middle of a [bar] comes to either end of the line.
  static const double inset = 11;

  /// The line behind a [bar].
  static const double _thin = 4;

  static Size _barSize(double down) => Size(4 + 2 * down, 22 + 8 * down);

  static double _barAt(double width, double share) =>
      inset + (width - 2 * inset) * share;

  @override
  void paint(Canvas canvas, Size size) {
    // Too narrow for its round ends: there is no line to draw.
    if (size.width < size.height) return;
    final known = 1 - run.none;
    canvas.save();
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    if (known < 1) _dots(canvas, size, 1 - known);
    if (bar case final bar?) {
      final x = _barAt(size.width, bar.at.value.clamp(0.0, 1.0));
      if (known > 0) _parted(canvas, size, known, bar, x);
      _upright(canvas, Offset(x, size.height / 2), bar);
    } else if (known > 0) {
      _line(canvas, size, known);
    }
    canvas.restore();
  }

  /// The line up to [bar] and the thinner one behind it, both cut straight at
  /// its gap.
  void _parted(
    Canvas canvas,
    Size size,
    double known,
    CloudyLimitBar bar,
    double x,
  ) {
    final color = run.color(palette);
    final level = _onScale(size.width, run.level.clamp(0.0, 1.0)) / size.width;
    void part(double left, double right, double height, double known) {
      if (right <= left) return;
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(left, -1, right, size.height + 1))
        ..translate(0, (size.height - height) / 2);
      paintBar(
        canvas,
        Size(size.width, height),
        palette: palette,
        color: color,
        level: level,
        known: known,
        old: run.old,
      );
      canvas.restore();
    }

    double gap(double down) => _barSize(down).width / 2 + CloudySpace.cut;
    final down = bar.down.value;
    final open = gap(bar.still ? 1 : down);
    part(-1, x - open, size.height, known);
    part(x + open, size.width + 1, _thin, known);
    if (bar.still && down < 1) {
      final shown = known * (1 - down.clamp(0.0, 1.0));
      part(x - open, x - gap(0), size.height, shown);
      part(x + gap(0), x + open, _thin, shown);
    }
  }

  /// Where a reading ends on a line with a [bar]: on the bar's own scale, or a
  /// reading just under the limit would show behind the bar. The first and the
  /// last hundredth make up for the bar's [inset].
  static double _onScale(double width, double level) {
    const edge = 0.01;
    final first = _barAt(width, edge);
    if (level < edge) return level / edge * first;
    if (level > 1 - edge) return width - (1 - level) / edge * first;
    return _barAt(width, level);
  }

  static void _upright(Canvas canvas, Offset center, CloudyLimitBar bar) {
    RRect grown(double down, double by) {
      final size = _barSize(down);
      return RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: size.width,
          height: size.height,
        ).inflate(by),
        Radius.circular(size.width / 2 + by),
      );
    }

    void ink(double down, [double shown = 1]) => canvas.drawRRect(
      grown(down, 0),
      Paint()..color = bar.ink.withValues(alpha: bar.ink.a * shown),
    );
    void ring(double down, [double shown = 1]) {
      final color = bar.ring;
      if (color == null) return;
      canvas.drawDRRect(
        grown(down, 4),
        grown(down, 2),
        Paint()..color = color.withValues(alpha: color.a * shown),
      );
    }

    if (bar.still) {
      final down = bar.down.value.clamp(0.0, 1.0);
      ink(1, down);
      ink(0);
      ring(1, down);
      ring(0, 1 - down);
    } else {
      ink(bar.down.value);
      ring(bar.down.value);
    }
  }

  void _line(Canvas canvas, Size size, double known) {
    final marked = run.marked * known;
    // Kept inside the line, whose ends are round.
    final x = ((run.limit ?? 0).clamp(0.0, 1.0) * size.width).clamp(
      1.0,
      size.width - 1,
    );
    if (marked > 0) {
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(x - _out * marked, 0, x + _out * marked, size.height),
          clipOp: ClipOp.difference,
        );
    }
    paintBar(
      canvas,
      size,
      palette: palette,
      color: run.color(palette),
      level: run.level.clamp(0.0, 1.0),
      known: known,
      old: run.old,
    );
    if (marked > 0) {
      final ink = palette.text;
      canvas
        ..restore()
        ..drawRRect(
          RRect.fromLTRBR(
            x - 1,
            -_out,
            x + 1,
            size.height + _out,
            const Radius.circular(1),
          ),
          Paint()..color = ink.withValues(alpha: ink.a * marked),
        );
    }
  }

  /// The bed and its fill, shared by meters and progress. A job without a
  /// total moves a stretch of [level] along the bed instead of growing it.
  static void paintBar(
    Canvas canvas,
    Size size, {
    required CloudyPalette palette,
    required Color color,
    required double level,
    double start = 0,
    double known = 1,
    double old = 0,
  }) {
    if (size.isEmpty) return;
    final line = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final free = cloudyGaugeFree(palette);
    canvas.drawRRect(
      line,
      Paint()..color = free.withValues(alpha: free.a * known),
    );
    if (level <= 0) return;
    // Keep the ends round: the first hundredth pushes in from the start.
    final width = math.max(
      level * size.width,
      math.min(level / 0.01, 1) * size.height,
    );
    final end = start * size.width + width;
    final full = RRect.fromLTRBR(
      math.min(start * size.width, end - size.height),
      0,
      end,
      size.height,
      line.tlRadius,
    );
    final clip = full.left < 0 || end > size.width;
    if (clip) {
      canvas
        ..save()
        ..clipRRect(line);
    }
    if (old < 1) {
      canvas.drawRRect(
        full,
        Paint()..color = color.withValues(alpha: color.a * known * (1 - old)),
      );
    }
    if (old > 0) {
      _stripes(
        canvas,
        full,
        Paint()..color = color.withValues(alpha: color.a * known),
      );
    }
    if (clip) canvas.restore();
  }

  static void _stripes(Canvas canvas, RRect full, Paint paint) {
    const step = 4.5;
    final h = full.height;
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75;
    canvas
      ..save()
      ..clipRRect(full);
    for (var x = -h; x < full.width; x += step) {
      canvas.drawLine(Offset(x, h + 1), Offset(x + h + 2, -1), paint);
    }
    canvas.restore();
  }

  void _dots(Canvas canvas, Size size, double shown) {
    const gap = 7.0;
    const dot = 1.25;
    final color = run.color(palette);
    final paint = Paint()..color = color.withValues(alpha: color.a * shown);
    final count = (size.width / gap).floor();
    if (count < 1) return;
    final first = (size.width - (count - 1) * gap) / 2;
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(Offset(first + i * gap, size.height / 2), dot, paint);
    }
  }

  @override
  bool shouldRepaint(CloudyLinePainter oldDelegate) =>
      oldDelegate.to != to ||
      oldDelegate.palette != palette ||
      oldDelegate.reading != reading ||
      oldDelegate.rtl != rtl ||
      oldDelegate.bar != bar;
}
