// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small drawings of a run of steps: a step's own, the sign of a failure,
// and those of the folded line. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/ask_ground.dart' show CloudyAskInk;
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/steps_rail.dart';
import 'package:cloudy_xui/src/steps_turn.dart' show CloudyTurningWords;
import 'package:cloudy_xui/src/steps_values.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/words_turn.dart' show CloudyTurning;
import 'package:flutter/widgets.dart';

/// The sign of something that failed: a stone on its corner with a mark in it.
class CloudyFailedStone extends StatelessWidget {
  /// Constructs the sign.
  const CloudyFailedStone({super.key});

  /// Its edge.
  static const double edge = 14;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CustomPaint(
      size: const Size.square(edge),
      painter: _FailedPainter(p.danger, p.dangerQuiet),
    );
  }
}

class _FailedPainter extends CustomPainter {
  const _FailedPainter(this.ground, this.ink);

  final Color ground;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final side = size.width * 0.76;
    canvas
      ..save()
      ..translate(middle.dx, middle.dy)
      ..rotate(math.pi / 4)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          Radius.circular(size.width * 0.16),
        ),
        Paint()..color = ground,
      )
      ..restore();
    final line = Paint()
      ..color = ink
      ..strokeWidth = size.width * 0.12
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        middle.translate(0, -size.height * 0.21),
        middle.translate(0, size.height * 0.04),
        line,
      )
      ..drawCircle(
        middle.translate(0, size.height * 0.22),
        size.width * 0.07,
        Paint()..color = ink,
      );
  }

  @override
  bool shouldRepaint(_FailedPainter old) =>
      old.ground != ground || old.ink != ink;
}

/// A step's drawing, [CloudyStepsRail.iconEdge] wide and high: another kind
/// takes its place, and its colour says how the step stands. One at work is
/// told from one that is done by that alone, with nothing that moves.
class CloudyStepIcon extends StatelessWidget {
  /// Constructs the drawing of [step].
  const CloudyStepIcon(this.step, {super.key, this.waits = false});

  /// The step.
  final CloudyStep step;

  /// Whether it still waits for somebody.
  final bool waits;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final icon = step.icon ?? step.kind.icon;
    return IconTheme(
      data: const IconThemeData(size: CloudyStepsRail.iconEdge),
      child: CloudyAskInk(
        says: (step.state, waits),
        color: waits
            ? p.text2
            : switch (step.state) {
                CloudyStepState.running => p.accent,
                CloudyStepState.failed => p.danger,
                CloudyStepState.done || CloudyStepState.denied => p.text4,
              },
        child: CloudySwap(
          focus: false,
          inTurn: true,
          state: icon,
          child: CloudyIcon(icon),
        ),
      ),
    );
  }
}

/// A small dot for each step of a run, in one row along the lower edge of its
/// line: however many there are, the line is as high as without them, and
/// nothing in it changes its place. A failed step has the shape and the colour
/// of [CloudyFailedStone], one that did nothing is fainter. Where they have no
/// room they stand closer. Internal.
class CloudyStepDots extends StatefulWidget {
  /// Draws the dots of [steps] over the foot of [child], the words of the line.
  const CloudyStepDots(this.steps, {required this.child, super.key});

  /// How each step came out, first to last.
  final List<CloudyStepState> steps;

  /// The head of a [CloudyStepsRail], its room over and under it included. The
  /// dots begin where its words do, behind the joined [CloudyStepDrawings] in
  /// it.
  final Widget child;

  @override
  State<CloudyStepDots> createState() => _CloudyStepDotsState();
}

class _CloudyStepDotsState extends State<CloudyStepDots>
    with TickerProviderStateMixin {
  // How many of them there are: one that joins comes with the share over a
  // whole number.
  late final CloudyGlide _count = CloudyGlide(
    vsync: this,
    value: widget.steps.length.toDouble(),
  );
  // How many drawings stand before the words, and did before that: the row goes
  // to its new place when the words do.
  int _drawings = 0;
  double _had = 0;
  bool _still = false;
  late final AnimationController _moves = AnimationController(
    vsync: this,
    value: 1,
    duration: CloudyTurning.later + CloudyTurning.letter,
    animationBehavior: AnimationBehavior.preserve,
  );

  double get _before {
    final late = CloudyTurning.later.inMilliseconds;
    final time = CloudyTurning.letter.inMilliseconds;
    final way = CloudyTurning.way((_moves.value * (late + time) - late) / time);
    // Where nothing may travel it is there with the new words.
    if (_still) return _moves.value < 1 ? _had : _to;
    return _had + (_to - _had) * way;
  }

  double get _to => _drawings.toDouble();

  void _stand(int drawings, {required bool first}) {
    _had = _before;
    _drawings = drawings;
    if (first || _count.value == 0) {
      _moves.value = 1;
    } else {
      _moves.forward(from: 0);
    }
  }

  // Those that leave are seen on their way.
  late List<CloudyStepState> _steps = widget.steps;

  @override
  void didUpdateWidget(CloudyStepDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    final steps = widget.steps;
    _steps = [...steps, ..._steps.skip(steps.length)];
    if (_count.goal != steps.length) {
      _count.go(context, steps.length.toDouble(), moves: false);
    }
  }

  @override
  void dispose() {
    _count.dispose();
    _moves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    _still = cloudyReduceMotion(context);
    return CustomPaint(
      painter: _DotsPainter(
        _steps,
        _count,
        () => _before,
        moves: _moves,
        ink: p.text4,
        failed: p.danger,
        rtl: Directionality.of(context) == TextDirection.rtl,
      ),
      child: widget.child,
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(
    this.steps,
    this.count,
    this.drawings, {
    required Listenable moves,
    required this.ink,
    required this.failed,
    required this.rtl,
  }) : super(repaint: Listenable.merge([count, moves]));

  final List<CloudyStepState> steps;
  final CloudyGlide count;
  final ValueGetter<double> drawings;
  final Color ink;
  final Color failed;
  final bool rtl;

  static const double _wide = 3.5;

  // From one dot to the next, and how near they may come to each other: a
  // longer row goes on out of sight at its start.
  static const double _pitch = 7;
  static const double _nearest = 3.5;

  // The middle of a dot over the lower edge of the line: as near to the words
  // as to the edge of the ground under a finger.
  static const double _foot = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = math.max<double>(0, count.value);
    if (shown == 0) return;
    // A narrow line leaves out drawings too.
    final before = math.min(
      drawings(),
      (size.width * CloudyTurningWords.most / CloudyStepDrawings.each).floor(),
    );
    final from = before * CloudyStepDrawings.each + _wide / 2;
    final room = size.width - from;
    final pitch = (room / math.max(shown, 1)).clamp(_nearest, _pitch);
    final wide = math.min(_wide, pitch * 0.55);
    final past = math.max<double>(0, shown - room / pitch);
    for (var i = past.floor(); i < math.min(shown, steps.length); i++) {
      final there =
          (shown - i).clamp(0.0, 1.0) * (i + 1 - past).clamp(0.0, 1.0);
      final x = from + (i - past) * pitch;
      final at = Offset(rtl ? size.width - x : x, size.height - _foot);
      final (color, much) = switch (steps[i]) {
        CloudyStepState.failed => (failed, 1.0),
        CloudyStepState.denied => (ink, 0.35),
        _ => (ink, 0.75),
      };
      final paint = Paint()
        ..color = color.withValues(alpha: color.a * much * there);
      if (steps[i] != CloudyStepState.failed) {
        canvas.drawCircle(at, wide / 2, paint);
        continue;
      }
      // It is found in the densest row too.
      final half = math.max(wide * 0.85, 2.4);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - half)
          ..lineTo(at.dx + half, at.dy)
          ..lineTo(at.dx, at.dy + half)
          ..lineTo(at.dx - half, at.dy)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.steps != steps ||
      old.ink != ink ||
      old.failed != failed ||
      old.rtl != rtl;
}

/// The drawings of a folded run, each once and side by side, with the whole of
/// their room at once. One that is new comes in there after the words of the
/// line have left it. What a narrow line has no room for is left out whole.
class CloudyStepDrawings extends StatefulWidget {
  /// Constructs the row of [icons], each of them another one.
  const CloudyStepDrawings(this.icons, {super.key, this.joined = false});

  /// The drawings, first to last.
  final List<CloudyIcons> icons;

  /// Whether they stand between another one and the words.
  final bool joined;

  /// How much of the line each joined one takes.
  static const double each = CloudyStepsRail.iconEdge + _gap;

  static const double _gap = 7;

  @override
  State<CloudyStepDrawings> createState() => _CloudyStepDrawingsState();
}

class _CloudyStepDrawingsState extends State<CloudyStepDrawings> {
  late final Set<CloudyIcons> _first;

  @override
  void initState() {
    super.initState();
    _first = {...widget.icons};
    _tell(first: true);
  }

  @override
  void didUpdateWidget(CloudyStepDrawings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.icons.length != widget.icons.length) _tell(first: false);
  }

  void _tell({required bool first}) {
    if (!widget.joined) return;
    context.findAncestorStateOfType<_CloudyStepDotsState>()?._stand(
      widget.icons.length,
      first: first,
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = CloudyStepDrawings._gap;
    final icons = Wrap(
      spacing: gap,
      clipBehavior: Clip.hardEdge,
      children: [
        for (final icon in widget.icons)
          _Drawing(icon, key: ValueKey(icon), arrives: !_first.contains(icon)),
      ],
    );
    // As near to the one before them as to each other: the words stand further
    // off.
    const nearer = CloudyStepsRail.beside - gap;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return IconTheme(
      data: const IconThemeData(size: CloudyStepsRail.iconEdge),
      child: SizedBox(
        height: CloudyStepsRail.iconEdge,
        child: !widget.joined
            ? icons
            : Transform.translate(
                offset: Offset(rtl ? nearer : -nearer, 0),
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: widget.icons.isEmpty ? 0 : gap,
                  ),
                  child: icons,
                ),
              ),
      ),
    );
  }
}

/// One of them. One that [arrives] is seen once the words that stood there have
/// gone.
class _Drawing extends StatefulWidget {
  const _Drawing(this.icon, {required this.arrives, super.key});

  final CloudyIcons icon;
  final bool arrives;

  @override
  State<_Drawing> createState() => _DrawingState();
}

class _DrawingState extends State<_Drawing>
    with SingleTickerProviderStateMixin {
  // The first letters are gone after half their time; where nothing may travel
  // the line goes as one, which takes longer.
  static const Curve _first = Interval(0.42, 0.9, curve: Curves.easeOut);
  static const Curve _whole = Interval(0.56, 1, curve: Curves.easeOut);

  late final AnimationController _clock = AnimationController(
    vsync: this,
    value: widget.arrives ? 0 : 1,
    duration: CloudyTurning.later + CloudyTurning.time,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    if (widget.arrives) _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seen = cloudyReduceMotion(context) ? _whole : _first;
    return CloudyFade(
      on: _clock,
      shows: () => seen.transform(_clock.value),
      child: CloudyIcon(
        widget.icon,
        size: CloudyIconSize.text,
        tone: CloudyIconTone.faint,
      ),
    );
  }
}
