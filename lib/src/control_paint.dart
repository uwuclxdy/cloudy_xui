// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the drawn controls share: a number a painter follows without a build,
// the line a value stands on, a ground and an ink that fade from one state to
// the next, and contents that take turns. None builds while it moves, and only
// a word that changes its width lays out. What a finger does to them stands in
// finger.dart. Internal.
//
// The fades paint into the canvas they are given, so what they hold must need
// no layer of its own: words, icons, a painter.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.

import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Holds a glide that follows [to] and hands it to [builder] once per build:
/// a painter repaints on it, so the move itself builds nothing.
class CloudyFollow extends StatefulWidget {
  /// Follows [to].
  const CloudyFollow({
    required this.to,
    required this.builder,
    super.key,
    this.moves = true,
    this.spring = CloudyMotion.travel,
  });

  /// Where the number heads; the first build stands there.
  final double to;

  /// See [CloudyGlide.go].
  final bool moves;

  /// The spring it runs.
  final SpringDescription spring;

  /// Builds what repaints on the glide.
  final Widget Function(BuildContext context, CloudyGlide glide) builder;

  @override
  State<CloudyFollow> createState() => _CloudyFollowState();
}

class _CloudyFollowState extends State<CloudyFollow>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _glide = CloudyGlide(vsync: this, value: widget.to);

  @override
  void didUpdateWidget(CloudyFollow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.to == widget.to) return;
    _glide.go(context, widget.to, spring: widget.spring, moves: widget.moves);
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _glide);
}

/// The line a value stands on, along the middle of [size]: thick in [ink] from
/// the start as far as [at], thin in [free] from there to the end.
void cloudyPaintLine(
  Canvas canvas,
  Size size, {
  required double at,
  required Color ink,
  required Color free,
}) {
  final y = size.height / 2;
  canvas.drawRRect(
    RRect.fromLTRBR(
      at,
      y - 0.75,
      size.width,
      y + 0.75,
      const Radius.circular(0.75),
    ),
    Paint()..color = free,
  );
  if (at <= 0) return;
  canvas.drawRRect(
    RRect.fromLTRBR(0, y - 2, at, y + 2, const Radius.circular(2)),
    Paint()..color = ink,
  );
}

/// What of a line is left to go: thin, and told from the ground by 3:1.
Color cloudyFreeLine(CloudyPalette p) => p.text4.withValues(alpha: 0.65);

/// The ink of words whose ground fades with them, [t] of the way [from] one
/// state [to] the next. Dark words that turn light would meet their ground's
/// tone half way and be gone for some frames: they turn over at once, where
/// either reads.
Color cloudyInkBetween(
  Color from,
  Color to,
  double t,
  Map<int, CloudyChannels> declared,
) {
  final turnsOver =
      (from.computeLuminance() > _middle) != (to.computeLuminance() > _middle);
  final share = turnsOver ? ((t - 0.5) / _turnover + 0.5).clamp(0.0, 1.0) : t;
  return cloudyOklabLerp(from, to, share, declared);
}

// The luminance as far from black as from white by contrast, and how much of
// the way the turn takes.
const double _middle = 0.18;
const double _turnover = 0.05;

/// The two colours one state of a control wears.
typedef CloudyStateTone = ({Color fill, Color ink});

/// Fades a control's ground and ink when its [state] changes. What lies under
/// it paints the new ground at once (a pressable, which tones it under a
/// finger); this lays the old one over that and fades it. Another colour under
/// the same state (the theme's own fade) is taken as it comes.
class CloudyToneFade extends StatefulWidget {
  /// Fades to [tone].
  const CloudyToneFade({
    required this.state,
    required this.tone,
    required this.corners,
    required this.child,
    super.key,
    this.inks = true,
    this.spring = CloudyMotion.travel,
  });

  /// What the tone stands for.
  final Object state;

  /// The colours of [state]; [child] wears them already.
  final CloudyStateTone tone;

  /// The ground's corners.
  final BorderRadius corners;

  /// Whether [child] is drawn in one ink, which fades with the ground.
  final bool inks;

  /// The spring the fade to [state] runs.
  final SpringDescription spring;

  /// The words and icons on the ground.
  final Widget child;

  @override
  State<CloudyToneFade> createState() => _CloudyToneFadeState();
}

class _CloudyToneFadeState extends State<CloudyToneFade>
    with SingleTickerProviderStateMixin {
  // The two tones the glide runs between, and which of them it heads for. A
  // state that turns back runs the same glide the other way.
  late final List<Object> _states = [widget.state, widget.state];
  late final List<CloudyStateTone> _tones = [widget.tone, widget.tone];
  int _to = 1;
  late final CloudyGlide _glide = CloudyGlide(vsync: this, value: 1);

  CloudyStateTone _now(Map<int, CloudyChannels> declared) {
    final t = _glide.value.clamp(0.0, 1.0);
    return (
      fill: cloudyOklabLerp(_tones[0].fill, _tones[1].fill, t, declared),
      ink: cloudyInkBetween(_tones[0].ink, _tones[1].ink, t, declared),
    );
  }

  @override
  void didUpdateWidget(CloudyToneFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      final back = 1 - _to;
      if (_states[back] == widget.state && _glide.moving) {
        _to = back;
      } else {
        _tones[0] = _now(CloudyTokens.of(context).palette.declared);
        _states[0] = oldWidget.state;
        _to = 1;
        _glide.hold(0);
      }
      _states[_to] = widget.state;
      _glide.go(context, _to.toDouble(), spring: widget.spring, moves: false);
    }
    _tones[_to] = widget.tone;
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ToneFade(
    glide: _glide,
    from: _tones[1 - _to],
    to: _tones[_to],
    towardsOne: _to == 1,
    corners: widget.corners,
    inks: widget.inks,
    declared: CloudyTokens.of(context).palette.declared,
    child: widget.child,
  );
}

class _ToneFade extends SingleChildRenderObjectWidget {
  const _ToneFade({
    required this.glide,
    required this.from,
    required this.to,
    required this.towardsOne,
    required this.corners,
    required this.inks,
    required this.declared,
    required super.child,
  });

  final ValueListenable<double> glide;
  final CloudyStateTone from;
  final CloudyStateTone to;
  final bool towardsOne;
  final BorderRadius corners;
  final bool inks;
  final Map<int, CloudyChannels> declared;

  @override
  _RenderToneFade createRenderObject(BuildContext context) =>
      _RenderToneFade(this);

  @override
  void updateRenderObject(BuildContext context, _RenderToneFade renderObject) =>
      renderObject.take(this);
}

class _RenderToneFade extends RenderProxyBox {
  _RenderToneFade(this._look);

  _ToneFade _look;

  void take(_ToneFade look) {
    final old = _look;
    _look = look;
    if (old.from == look.from &&
        old.to == look.to &&
        old.towardsOne == look.towardsOne &&
        old.corners == look.corners &&
        old.inks == look.inks) {
      return;
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.glide.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _look.glide.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final at = _look.glide.value.clamp(0.0, 1.0);
    final t = _look.towardsOne ? at : 1 - at;
    final from = _look.from;
    final to = _look.to;
    final ground = from.fill.withValues(alpha: from.fill.a * (1 - t));
    if (ground.a > 0) {
      context.canvas.drawRRect(
        _look.corners.toRRect(offset & size),
        Paint()..color = ground,
      );
    }
    if (!_look.inks || t == 1 || from.ink == to.ink) {
      super.paint(context, offset);
      return;
    }
    cloudyPaintInked(
      context,
      (offset & size).inflate(size.shortestSide),
      cloudyInkBetween(from.ink, to.ink, t, _look.declared),
      () => super.paint(context, offset),
    );
  }
}

/// Runs [draw] with everything it draws in [ink].
void cloudyPaintInked(
  PaintingContext context,
  Rect bounds,
  Color ink,
  VoidCallback draw,
) {
  context.canvas.saveLayer(
    bounds,
    Paint()..colorFilter = ColorFilter.mode(ink, BlendMode.srcIn),
  );
  draw();
  context.canvas.restore();
}

/// How far the ring of something under way, or the word it stands for, shows
/// when it is [at], 0 to 1, and the other at the rest: never both.
double cloudyApart(double at) => (2 * at - 1).clamp(0.0, 1.0);

/// Lays the busy mark over [child]; while [busy] changes, one makes room before
/// the other comes. The box stays [child]'s.
class CloudyBusyMark extends StatefulWidget {
  /// Constructs the mark over [child].
  const CloudyBusyMark({
    required this.busy,
    required this.ink,
    required this.child,
    super.key,
    this.grown = 1,
  });

  /// How much larger than its own size the mark is, beside large text.
  final double grown;

  /// Whether the mark stands for [child].
  final bool busy;

  /// The mark's colour.
  final Color ink;

  /// The words or the icon.
  final Widget child;

  @override
  State<CloudyBusyMark> createState() => _CloudyBusyMarkState();
}

class _CloudyBusyMarkState extends State<CloudyBusyMark>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _busy = CloudyGlide(
    vsync: this,
    value: widget.busy ? 1 : 0,
  )..addListener(_moved);

  // The mark stays in the tree while it leaves.
  late bool _marked = widget.busy;

  // It goes in the ink it stood in, on a ground that may be on its way already.
  late Color _ink = widget.ink;

  void _moved() {
    if (_marked && !widget.busy && _busy.value == 0) {
      setState(() => _marked = false);
    }
  }

  @override
  void didUpdateWidget(CloudyBusyMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.busy) _ink = widget.ink;
    if (oldWidget.busy == widget.busy) return;
    if (widget.busy) _marked = true;
    _busy.go(context, widget.busy ? 1 : 0, moves: false);
  }

  @override
  void dispose() {
    _busy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      CloudyFade(
        on: _busy,
        shows: () => cloudyApart(1 - _busy.value),
        child: widget.child,
      ),
      // Out of the layout: a child narrower than the mark keeps its box.
      if (_marked)
        Positioned.fill(
          child: OverflowBox(
            minWidth: 0,
            minHeight: 0,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: CloudyFade(
              on: _busy,
              shows: () => cloudyApart(_busy.value),
              scale: () => widget.grown,
              child: CloudySpinner(
                variant: CloudySpinnerVariant.button,
                color: _ink,
              ),
            ),
          ),
        ),
    ],
  );
}
