// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The line of a voice: a bar for every sixty milliseconds of sound, the newest
// at the end, a dot where nothing was said. The sound moves it: in a silence it
// comes to rest, what was said sinks into the line, and it asks for no frame
// until somebody speaks again. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart' show cloudyInkBetween;
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Below this a voice is silent: a room is never quite still.
const double cloudySilence = 0.05;

double _smooth(double at) {
  final x = clampDouble(at, 0, 1);
  return x * x * (3 - 2 * x);
}

/// Draws [level] as a line while [runs].
class CloudyVoiceLine extends StatefulWidget {
  /// Constructs the line.
  const CloudyVoiceLine({
    required this.level,
    required this.runs,
    required this.out,
    required this.away,
    super.key,
  });

  /// How loud it is now, 0 to 1.
  final ValueListenable<double> level;

  /// Whether it listens.
  final bool runs;

  /// How far it is drawn out of its end; null for all of it.
  final ValueListenable<double>? out;

  /// How far it has made room for words in its middle.
  final ValueListenable<double> away;

  @override
  State<CloudyVoiceLine> createState() => _CloudyVoiceLineState();
}

class _CloudyVoiceLineState extends State<CloudyVoiceLine> {
  late final CloudyVoice _voice = CloudyVoice(widget.level);
  bool _still = false;

  void _sync() => _voice.runs =
      widget.runs && !_still && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = cloudyReduceMotion(context);
    _sync();
  }

  @override
  void didUpdateWidget(CloudyVoiceLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _voice.level = widget.level;
    _sync();
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size(double.infinity, CloudyControls.button),
      painter: _VoicePainter(
        voice: _voice,
        level: widget.level,
        out: widget.out,
        away: widget.away,
        still: _still,
        runs: widget.runs,
        palette: CloudyTokens.of(context).palette,
        direction: Directionality.of(context),
      ),
    ),
  );
}

/// What was said lately, a level for each bar. Internal.
class CloudyVoice extends CloudyEndlessPicture {
  /// Listens to [level].
  CloudyVoice(this._level) {
    _level.addListener(_hears);
  }

  /// How loud it is now, 0 to 1.
  ValueListenable<double> get level => _level;
  ValueListenable<double> _level;
  set level(ValueListenable<double> value) {
    if (identical(value, _level)) return;
    _level.removeListener(_hears);
    _level = value..addListener(_hears);
    _hears();
  }

  // More than the widest line shows.
  static const int _most = 240;

  // Nobody has seen it for so long: the line goes on from where it stood, as
  // what was said meanwhile is not known.
  static const double _away = 500;

  // Between two words the line runs on; after this long without a sound it
  // slows down, and then what was said sinks.
  static const double _holds = 420;
  static const double _slows = 420;
  static const double _sinks = 200;

  /// The level of each bar, the newest first.
  final List<double> bars = [];

  /// How far the newest bar has come in, 0 to 1.
  double coming = 1;

  // How long it is since the newest bar began to come in, in bars.
  double _since = 0;
  double? _before;

  // How fast it runs, and how long nothing was said.
  double _pace = 0;
  double _quiet = double.infinity;
  bool _rests = true;

  void _hears() {
    if (runs && _rests && _level.value > cloudySilence) notifyListeners();
  }

  @override
  bool get isQuick => !_rests;

  @override
  double movesAgain(double now) => _rests ? double.infinity : now;

  @override
  double wayTo(double at) => _rests ? 0 : double.infinity;

  @override
  set runs(bool runs) {
    // Every stretch of listening starts with a line on which nothing was said.
    if (runs && !this.runs) {
      bars.clear();
      _before = null;
      _since = 0;
      _quiet = double.infinity;
      _pace = 0;
    }
    super.runs = runs;
  }

  @override
  double painted() {
    if (runs) _listen(CloudyEndlessClock.now);
    return super.painted();
  }

  void _listen(double now) {
    // The first moment after a rest is no time that has passed.
    final gone = _rests ? 0.0 : now - (_before ?? now);
    final passed = gone < _away ? gone : 0.0;
    _before = now;
    final said = clampDouble(_level.value, 0, 1);
    final sounds = said > cloudySilence;
    _quiet = sounds ? 0 : _quiet + passed;
    final goal = 1 - _smooth((_quiet - _holds) / _slows);
    _pace = goal > _pace
        ? goal + (_pace - goal) * math.exp(-passed / 60)
        : goal;
    _since += _pace * passed * 1000 / CloudyMotion.voice.inMicroseconds;
    for (; _since >= 1; _since--) {
      bars.insert(0, sounds ? said : 0);
      if (bars.length > _most) bars.removeLast();
    }
    if (bars.isEmpty) bars.add(0);
    // Between two bars the newest one goes along with the voice.
    if (sounds) bars[0] = math.max(bars[0], said);
    coming = _since;
    if (_quiet > _holds + _slows) {
      final left = math.exp(-passed / _sinks);
      var high = 0.0;
      for (var i = 0; i < bars.length; i++) {
        bars[i] = bars[i] * left < 0.01 ? 0 : bars[i] * left;
        high = math.max(high, bars[i]);
      }
      _rests = high == 0;
    } else {
      _rests = false;
    }
  }

  @override
  void dispose() {
    _level.removeListener(_hears);
    super.dispose();
  }
}

class _VoicePainter extends CustomPainter {
  _VoicePainter({
    required this.voice,
    required this.level,
    required this.out,
    required this.away,
    required this.still,
    required this.runs,
    required this.palette,
    required this.direction,
  }) : super(
         repaint: Listenable.merge([if (still) level else voice, out, away]),
       );

  final CloudyVoice voice;
  final ValueListenable<double> level;
  final ValueListenable<double>? out;
  final ValueListenable<double> away;
  final bool still;
  final bool runs;
  final CloudyPalette palette;
  final TextDirection direction;

  static const double _wide = 3;
  static const double _step = 6;
  static const double _tall = 18;
  static const double _quiet = 0.64;

  // Over how many pixels the line thins out: long where it is old, short where
  // it is new, so that a word is seen as it is said.
  static const double _old = 42;
  static const double _new = 9;

  // A quarter of a circle, from nothing at the edge.
  static double _rises(double way, double over) {
    final left = 1 - clampDouble(way / over, 0, 1);
    return math.sqrt(math.max(0, 1 - left * left));
  }

  @override
  void paint(Canvas canvas, Size size) {
    voice.painted();
    final width = size.width;
    final drawn = width * _smooth(out?.value ?? 1);
    if (drawn <= 0) return;
    final gone = clampDouble(away.value, 0, 1);
    final hush = 1 - _smooth(gone / 0.4);
    final parts = _smooth((gone - 0.1) / 0.6);
    final many = width ~/ _step + 2;
    final shift = still ? 0.0 : voice.coming * _step;
    final dot = palette.text4.withValues(alpha: _quiet);
    final paint = Paint();
    for (var i = 0; i < many; i++) {
      // From the end the newest bar comes in at, to the middle of this one.
      final way = i * _step + shift - _wide / 2;
      final left = drawn - way;
      if (left <= 0 || way < 0) continue;
      final said = still
          ? (runs ? _level(level.value, i, many) : 0.0)
          : (i < voice.bars.length ? voice.bars[i] : 0.0);
      // The middle leaves first, to make room for words.
      final aside = (2 * way / width - 1).abs();
      final stays = 1 - _smooth((parts * 1.6 - aside * 0.6) / 0.7);
      final share = _rises(way, _new) * _rises(left, _old) * stays;
      if (share <= 0) continue;
      final loud = math.sqrt(said) * hush;
      final high = (_wide + (_tall - _wide) * said * hush) * share;
      final thin = _wide * math.min<double>(1, share * 1.6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              direction == TextDirection.ltr ? width - way : way,
              size.height / 2,
            ),
            width: thin,
            height: high,
          ),
          Radius.circular(thin / 2),
        ),
        paint
          ..color = loud == 0
              ? dot
              : cloudyInkBetween(
                  dot,
                  palette.text,
                  math.min(1, loud * 1.5),
                  palette.declared,
                ),
      );
    }
  }

  // With no movement the bars stand still and rise and sink together, the
  // middle ones most.
  static double _level(double now, int i, int many) => now <= cloudySilence
      ? 0
      : clampDouble(now, 0, 1) * math.sin(math.pi * (i + 0.5) / many);

  @override
  bool shouldRepaint(_VoicePainter oldDelegate) =>
      oldDelegate.voice != voice ||
      oldDelegate.level != level ||
      oldDelegate.out != out ||
      oldDelegate.away != away ||
      oldDelegate.still != still ||
      oldDelegate.runs != runs ||
      oldDelegate.palette != palette ||
      oldDelegate.direction != direction;
}
