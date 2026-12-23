// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The package's implicit clocks. The framework runs a normal controller's
// `forward`, `reverse`, `animateTo` and `animateBack` at 5% of its length while
// the OS remove-animations flag is on, and the SDK's implicit widgets offer no
// other behaviour. The package reads reduced motion from `MediaQuery`, which an
// app can force either way, and Reduce Motion, which it cannot, so every
// implicit clock here keeps its whole length: each widget below is the SDK
// widget of its name with a `preserve` clock.
//
// The opacity, scale, rotation and align twins paint as the SDK's states do.
// The container, text-style and tween twins run their properties as the web's
// CSS transitions (CSS Transitions 1 §3): each property, and each part the web
// transitions on its own (a decoration's fill, border and shadows), keeps its
// own transition on the state's one clock, so a target change on one never
// restarts another; each starts from the value on screen; a colour mixes in
// Oklab on the tokens' declared channels (CSS Color 4 §12); and a colour, a
// border or a shadow sent back to where it started runs for the reversing
// shortening factor's share of its length (§3.1). A move keeps the SDK's
// whole length from the value on screen, the spring it may ride included.
// Internal.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;

/// A transition's value from `a` to `b` at eased progress `t`.
typedef CssLerp<T> = T Function(T a, T b, double t);

/// What one animated property runs on: one CSS transition, or one per part
/// where the web runs the parts as separate transitions (a decoration's fill,
/// border and shadows; a table's rows).
abstract interface class CssProperty<T> {
  /// The value on screen now.
  T get value;

  /// Runs toward [target] from the value on screen over [duration] on
  /// [curve]; an unchanged target keeps the running transition.
  void retarget(T target, Duration duration, Curve curve);
}

/// The clock one state's CSS transitions share: a preserved controller that
/// runs while any of them does. Each transition keeps its own start and
/// length on the clock's time.
class CssClock {
  /// A clock on a state's controller, its colours mixing on the channels
  /// its second argument answers.
  // ignore: unnecessary_type_name_in_constructor
  CssClock(this._controller, this._declared);

  final AnimationController _controller;
  final Map<int, CloudyChannels> Function() _declared;
  final List<CssTransition<Object?>> _transitions = [];

  // The clock's time: [_offset] at the controller's last start plus the
  // share of [_run] its linear value has covered since.
  Duration _offset = Duration.zero;
  Duration _run = Duration.zero;

  Duration get _now => _offset + _run * _controller.value;

  /// A transition resting at [value]. With [shortens], a reversal runs for
  /// its shortening factor's share of the length.
  CssTransition<T> add<T>(T value, CssLerp<T> lerp, {bool shortens = false}) {
    final transition = CssTransition<T>._(this, value, lerp, shortens);
    _transitions.add(transition);
    return transition;
  }

  /// A colour transition resting at [value]: Oklab, shortened on a reversal.
  CssTransition<Color?> color(Color? value) =>
      add(value, lerpColor, shortens: true);

  /// Drops [transition]: its property left.
  void remove(CssTransition<Object?> transition) {
    _transitions.remove(transition);
    _schedule();
  }

  /// [transition] driven toward [target] as an SDK implicit widget's slot: a
  /// null target drops it, and an empty slot rests at its first target.
  CssTransition<T>? drive<T extends Object>(
    CssTransition<T>? transition,
    T? target, {
    required Duration duration,
    required Curve curve,
    required CssLerp<T> lerp,
  }) {
    if (target == null) {
      if (transition != null) remove(transition);
      return null;
    }
    if (transition == null) return add(target, lerp);
    return transition..retarget(target, duration, curve);
  }

  /// [cloudyOklabLerp] on the declared channels; a null end is the other
  /// end's colour, transparent.
  Color? lerpColor(Color? a, Color? b, double t) {
    if (a == null && b == null) return null;
    return cloudyOklabLerp(
      a ?? b!.withValues(alpha: 0),
      b ?? a!.withValues(alpha: 0),
      t,
      _declared(),
    );
  }

  /// Keeps the controller running until the last transition ends.
  void _schedule() {
    final now = _now;
    var until = now;
    for (final t in _transitions) {
      final end = t._start + t._length;
      if (end > until) until = end;
    }
    if (until == now) {
      if (_controller.isAnimating) {
        _offset = now;
        _run = Duration.zero;
        _controller.value = 1;
      }
      return;
    }
    // The run in flight may end after the latest live end: a shortening or a
    // landing moved it earlier, so the controller is restarted to stop there
    // and `onEnd` fires on time. Only a run that still covers every end holds.
    if (_controller.isAnimating && until == _offset + _run) return;
    _offset = now;
    _run = until - now;
    _controller
      ..duration = _run
      ..forward(from: 0);
  }
}

/// Whether two targets of a transition are the same value: a list by its
/// contents, since a decoration's shadow list is rebuilt fresh on every build
/// and a list's own `==` is identity; everything else by its `==`.
bool _sameTarget<T>(T a, T b) {
  if (a is List<Object?> && b is List<Object?>) return listEquals(a, b);
  return a == b;
}

/// One property's CSS transition on a [CssClock] (CSS Transitions 1 §3).
class CssTransition<T> implements CssProperty<T> {
  /// Built by [CssClock.add], resting at the value given.
  // ignore: unnecessary_type_name_in_constructor
  CssTransition._(this._clock, T value, this._lerp, this._shortens)
    : _from = value,
      _to = value,
      _reversing = value;

  final CssClock _clock;
  final CssLerp<T> _lerp;
  final bool _shortens;
  T _from;
  T _to;

  // The reversing-adjusted start value: a target equal to it reverses the
  // run (§3.1).
  T _reversing;

  // The reversing shortening factor.
  double _factor = 1;
  Duration _start = Duration.zero;
  Duration _length = Duration.zero;
  Curve _curve = Curves.linear;

  /// The value the transition runs toward.
  T get target => _to;

  /// Whether the transition is still short of its target.
  bool get running => _clock._now < _start + _length;

  double _eased(Duration now) {
    if (_length <= Duration.zero) return 1;
    final run = (now - _start).inMicroseconds / _length.inMicroseconds;
    return run >= 1 ? 1 : _curve.transform(math.max(0, run));
  }

  T _at(Duration now) {
    final eased = _eased(now);
    return eased == 1 ? _to : _lerp(_from, _to, eased);
  }

  @override
  T get value => _at(_clock._now);

  @override
  void retarget(T target, Duration duration, Curve curve) {
    if (_sameTarget(target, _to)) return;
    final now = _clock._now;
    final from = _at(now);
    if (_shortens && running && _sameTarget(target, _reversing)) {
      // The eased progress at the reversal, compounded with the factor of
      // the run it reverses.
      _factor = clampDouble((_eased(now) * _factor + 1 - _factor).abs(), 0, 1);
      _reversing = _to;
    } else {
      _factor = 1;
      _reversing = from;
    }
    _from = from;
    _to = target;
    _start = now;
    _curve = curve;
    _length = duration * _factor;
    _clock._schedule();
  }

  /// Lands on [target] at once, as a property whose transition the web
  /// cancels (`transition: none`).
  void land(T target) {
    _from = target;
    _to = target;
    _reversing = target;
    _factor = 1;
    _start = _clock._now;
    _length = Duration.zero;
    _clock._schedule();
  }
}

/// A tween over several properties or elements the web runs as separate
/// transitions (a table's row grounds, one per row): a
/// [TweenAnimationBuilderPreserved] drives it through the [CssProperty] it
/// builds.
abstract class CssTween<T> extends Tween<T> {
  /// Constructs a [CssTween].
  // ignore: unnecessary_type_name_in_constructor
  CssTween({super.begin, super.end});

  /// The property resting at [value], on [clock].
  CssProperty<T> property(CssClock clock, T value);
}

/// An implicit state whose properties run as CSS transitions on its
/// [PreservedClock], [css].
mixin CssTransitionClock<T extends ImplicitlyAnimatedWidget>
    on PreservedClock<T> {
  Map<int, CloudyChannels> _declared = const {};

  /// The clock every transition of this state runs on.
  late final CssClock css = CssClock(controller, () => _declared);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _declared =
        Theme.of(context).extension<CloudyTokens>()?.palette.declared ??
        const {};
  }

  // The clock starts every transition itself: no SDK tween is visited, so
  // the SDK's own restart never fires.
  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {}
}

/// A decoration's transitions: a [BoxDecoration]'s fill, border, radius,
/// shadows and gradient each their own, as the web's `background`,
/// `border-color`, `border-radius` and `box-shadow`; any other decoration one,
/// on [Decoration.lerp]. A change between the two kinds lands.
class _DecorationProperty implements CssProperty<Decoration> {
  /// Rests at the value given.
  // ignore: unnecessary_type_name_in_constructor
  _DecorationProperty(this._clock, Decoration value) : _target = value {
    _rest(value);
  }

  final CssClock _clock;
  Decoration _target;
  CssTransition<Color?>? _color;
  CssTransition<BoxBorder?>? _border;
  CssTransition<BorderRadiusGeometry?>? _radius;
  CssTransition<List<BoxShadow>?>? _shadows;
  CssTransition<Gradient?>? _gradient;
  CssTransition<Decoration>? _whole;

  List<CssTransition<Object?>> get _parts => [
    ?_color,
    ?_border,
    ?_radius,
    ?_shadows,
    ?_gradient,
    ?_whole,
  ];

  void _rest(Decoration value) {
    _parts.forEach(_clock.remove);
    _target = value;
    if (value is BoxDecoration) {
      _whole = null;
      _color = _clock.color(value.color);
      _border = _clock.add(
        value.border,
        (a, b, t) => _lerpBorder(a, b, t, _clock),
        shortens: true,
      );
      _radius = _clock.add(value.borderRadius, BorderRadiusGeometry.lerp);
      _shadows = _clock.add(
        value.boxShadow,
        (a, b, t) => _lerpShadows(a, b, t, _clock),
        shortens: true,
      );
      _gradient = _clock.add(value.gradient, Gradient.lerp);
    } else {
      _color = null;
      _border = null;
      _radius = null;
      _shadows = null;
      _gradient = null;
      _whole = _clock.add(value, (a, b, t) => Decoration.lerp(a, b, t)!);
    }
  }

  /// Drops every transition: the decoration left.
  void dispose() => _parts.forEach(_clock.remove);

  @override
  Decoration get value {
    final whole = _whole;
    if (whole != null) return whole.value;
    final box = _target as BoxDecoration;
    return BoxDecoration(
      color: _color!.value,
      image: box.image,
      border: _border!.value,
      borderRadius: box.shape == BoxShape.circle ? null : _radius!.value,
      boxShadow: _shadows!.value,
      gradient: _gradient!.value,
      backgroundBlendMode: box.backgroundBlendMode,
      shape: box.shape,
    );
  }

  @override
  void retarget(Decoration target, Duration duration, Curve curve) {
    if (target == _target) return;
    if ((target is BoxDecoration) != (_target is BoxDecoration)) {
      _rest(target);
      return;
    }
    _target = target;
    if (target is! BoxDecoration) {
      _whole!.retarget(target, duration, curve);
      return;
    }
    _color!.retarget(target.color, duration, curve);
    _border!.retarget(target.border, duration, curve);
    _radius!.retarget(target.borderRadius, duration, curve);
    _shadows!.retarget(target.boxShadow, duration, curve);
    _gradient!.retarget(target.gradient, duration, curve);
  }
}

/// [_DecorationProperty] in an SDK implicit widget's slot, as
/// [CssClock.drive] holds a transition.
_DecorationProperty? _driveDecoration(
  CssClock clock,
  _DecorationProperty? property,
  Decoration? target,
  Duration duration,
  Curve curve,
) {
  if (target == null) {
    property?.dispose();
    return null;
  }
  if (property == null) return _DecorationProperty(clock, target);
  return property..retarget(target, duration, curve);
}

/// [BoxBorder.lerp] with each side's colour in Oklab. A missing border is the
/// other's at no width.
BoxBorder? _lerpBorder(BoxBorder? a, BoxBorder? b, double t, CssClock clock) {
  if (a == null && b == null) return null;
  if (a is! Border? || b is! Border?) return BoxBorder.lerp(a, b, t);
  final x = a ?? _noWidth(b!);
  final y = b ?? _noWidth(x);
  BorderSide side(BorderSide p, BorderSide q) {
    final lerped = BorderSide.lerp(p, q, t);
    if (lerped == BorderSide.none) return lerped;
    // [BorderSide.lerp]'s own rule: a side that paints nothing is clear.
    Color ink(BorderSide s) =>
        s.style == BorderStyle.solid ? s.color : s.color.withAlpha(0);
    return lerped.copyWith(color: clock.lerpColor(ink(p), ink(q), t));
  }

  return Border(
    top: side(x.top, y.top),
    right: side(x.right, y.right),
    bottom: side(x.bottom, y.bottom),
    left: side(x.left, y.left),
  );
}

Border _noWidth(Border b) => Border(
  top: b.top.scale(0),
  right: b.right.scale(0),
  bottom: b.bottom.scale(0),
  left: b.left.scale(0),
);

/// [BoxShadow.lerpList] with each colour in Oklab; the shorter list is padded
/// with clear, zero-length shadows, as CSS pads a `box-shadow` list.
List<BoxShadow>? _lerpShadows(
  List<BoxShadow>? a,
  List<BoxShadow>? b,
  double t,
  CssClock clock,
) {
  if (a == null && b == null) return null;
  final x = a ?? const <BoxShadow>[];
  final y = b ?? const <BoxShadow>[];
  BoxShadow clear(BoxShadow s) =>
      BoxShadow(color: s.color.withValues(alpha: 0), blurStyle: s.blurStyle);
  BoxShadow lerp(BoxShadow p, BoxShadow q) => BoxShadow(
    color: clock.lerpColor(p.color, q.color, t)!,
    offset: Offset.lerp(p.offset, q.offset, t)!,
    blurRadius: lerpDouble(p.blurRadius, q.blurRadius, t)!,
    spreadRadius: lerpDouble(p.spreadRadius, q.spreadRadius, t)!,
    blurStyle: p.blurStyle == BlurStyle.normal ? q.blurStyle : p.blurStyle,
  );
  return [
    for (var i = 0; i < math.max(x.length, y.length); i++)
      lerp(
        i < x.length ? x[i] : clear(y[i]),
        i < y.length ? y[i] : clear(x[i]),
      ),
  ];
}

/// Swaps an implicit state's clock for one the OS remove-animations flag
/// never shortens.
mixin PreservedClock<T extends ImplicitlyAnimatedWidget>
    on ImplicitlyAnimatedWidgetState<T> {
  // A controller's behaviour is final, so the state's own clock is rebuilt
  // whole, as `ImplicitlyAnimatedWidgetState.controller` builds it.
  late final AnimationController _clock = AnimationController(
    duration: widget.duration,
    debugLabel: kDebugMode ? widget.toStringShort() : null,
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  AnimationController get controller => _clock;
}

/// An [AnimatedContainer] on a [PreservedClock].
class AnimatedContainerPreserved extends AnimatedContainer {
  /// Constructs an [AnimatedContainerPreserved].
  // ignore: unnecessary_type_name_in_constructor
  AnimatedContainerPreserved({
    required super.duration,
    super.key,
    super.alignment,
    super.padding,
    super.color,
    super.decoration,
    super.foregroundDecoration,
    super.width,
    super.height,
    super.constraints,
    super.margin,
    super.transform,
    super.transformAlignment,
    super.child,
    super.clipBehavior,
    super.curve,
    super.onEnd,
  });

  @override
  AnimatedWidgetBaseState<AnimatedContainer> createState() => _ContainerState();
}

class _ContainerState extends AnimatedWidgetBaseState<AnimatedContainer>
    with
        PreservedClock<AnimatedContainer>,
        CssTransitionClock<AnimatedContainer> {
  CssTransition<AlignmentGeometry>? _alignment;
  CssTransition<EdgeInsetsGeometry>? _padding;
  _DecorationProperty? _decoration;
  _DecorationProperty? _foregroundDecoration;
  CssTransition<BoxConstraints>? _constraints;
  CssTransition<EdgeInsetsGeometry>? _margin;
  CssTransition<Matrix4>? _transform;
  CssTransition<AlignmentGeometry>? _transformAlignment;

  @override
  void initState() {
    super.initState();
    _drive();
  }

  @override
  void didUpdateWidget(AnimatedContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _drive();
  }

  void _drive() {
    final duration = widget.duration;
    final curve = widget.curve;
    _alignment = css.drive(
      _alignment,
      widget.alignment,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => AlignmentGeometry.lerp(a, b, t)!,
    );
    _padding = css.drive(
      _padding,
      widget.padding,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => EdgeInsetsGeometry.lerp(a, b, t)!,
    );
    _decoration = _driveDecoration(
      css,
      _decoration,
      widget.decoration,
      duration,
      curve,
    );
    _foregroundDecoration = _driveDecoration(
      css,
      _foregroundDecoration,
      widget.foregroundDecoration,
      duration,
      curve,
    );
    _constraints = css.drive(
      _constraints,
      widget.constraints,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => BoxConstraints.lerp(a, b, t)!,
    );
    _margin = css.drive(
      _margin,
      widget.margin,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => EdgeInsetsGeometry.lerp(a, b, t)!,
    );
    _transform = css.drive(
      _transform,
      widget.transform,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => Matrix4Tween(begin: a, end: b).lerp(t),
    );
    _transformAlignment = css.drive(
      _transformAlignment,
      widget.transformAlignment,
      duration: duration,
      curve: curve,
      lerp: (a, b, t) => AlignmentGeometry.lerp(a, b, t)!,
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    alignment: _alignment?.value,
    padding: _padding?.value,
    decoration: _decoration?.value,
    foregroundDecoration: _foregroundDecoration?.value,
    constraints: _constraints?.value,
    margin: _margin?.value,
    transform: _transform?.value,
    transformAlignment: _transformAlignment?.value,
    clipBehavior: widget.clipBehavior,
    child: widget.child,
  );
}

/// An [AnimatedOpacity] on a [PreservedClock].
class AnimatedOpacityPreserved extends AnimatedOpacity {
  /// Constructs an [AnimatedOpacityPreserved].
  // ignore: unnecessary_type_name_in_constructor
  const AnimatedOpacityPreserved({
    required super.opacity,
    required super.duration,
    super.key,
    super.child,
    super.curve,
    super.onEnd,
    super.alwaysIncludeSemantics,
  });

  @override
  ImplicitlyAnimatedWidgetState<AnimatedOpacity> createState() =>
      _OpacityState();
}

class _OpacityState extends ImplicitlyAnimatedWidgetState<AnimatedOpacity>
    with PreservedClock<AnimatedOpacity> {
  Tween<double>? _opacity;
  late Animation<double> _opacityAnimation;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _opacity = visitor(
      _opacity,
      widget.opacity,
      (dynamic v) => Tween<double>(begin: v as double),
    ) as Tween<double>?;
  }

  @override
  void didUpdateTweens() => _opacityAnimation = animation.drive(_opacity!);

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacityAnimation,
    alwaysIncludeSemantics: widget.alwaysIncludeSemantics,
    child: widget.child,
  );
}

/// An [AnimatedScale] on a [PreservedClock].
class AnimatedScalePreserved extends AnimatedScale {
  /// Constructs an [AnimatedScalePreserved].
  // ignore: unnecessary_type_name_in_constructor
  const AnimatedScalePreserved({
    required super.scale,
    required super.duration,
    super.key,
    super.child,
    super.alignment,
    super.filterQuality,
    super.curve,
    super.onEnd,
  });

  @override
  ImplicitlyAnimatedWidgetState<AnimatedScale> createState() => _ScaleState();
}

class _ScaleState extends ImplicitlyAnimatedWidgetState<AnimatedScale>
    with PreservedClock<AnimatedScale> {
  Tween<double>? _scale;
  late Animation<double> _scaleAnimation;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _scale = visitor(
      _scale,
      widget.scale,
      (dynamic v) => Tween<double>(begin: v as double),
    ) as Tween<double>?;
  }

  @override
  void didUpdateTweens() => _scaleAnimation = animation.drive(_scale!);

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _scaleAnimation,
    alignment: widget.alignment,
    filterQuality: widget.filterQuality,
    child: widget.child,
  );
}

/// An [AnimatedRotation] on a [PreservedClock].
class AnimatedRotationPreserved extends AnimatedRotation {
  /// Constructs an [AnimatedRotationPreserved].
  // ignore: unnecessary_type_name_in_constructor
  const AnimatedRotationPreserved({
    required super.turns,
    required super.duration,
    super.key,
    super.child,
    super.alignment,
    super.filterQuality,
    super.curve,
    super.onEnd,
  });

  @override
  ImplicitlyAnimatedWidgetState<AnimatedRotation> createState() =>
      _RotationState();
}

class _RotationState extends ImplicitlyAnimatedWidgetState<AnimatedRotation>
    with PreservedClock<AnimatedRotation> {
  Tween<double>? _turns;
  late Animation<double> _turnsAnimation;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _turns = visitor(
      _turns,
      widget.turns,
      (dynamic v) => Tween<double>(begin: v as double),
    ) as Tween<double>?;
  }

  @override
  void didUpdateTweens() => _turnsAnimation = animation.drive(_turns!);

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turnsAnimation,
    alignment: widget.alignment,
    filterQuality: widget.filterQuality,
    child: widget.child,
  );
}

/// An [AnimatedAlign] on a [PreservedClock].
class AnimatedAlignPreserved extends AnimatedAlign {
  /// Constructs an [AnimatedAlignPreserved].
  // ignore: unnecessary_type_name_in_constructor
  const AnimatedAlignPreserved({
    required super.alignment,
    required super.duration,
    super.key,
    super.child,
    super.heightFactor,
    super.widthFactor,
    super.curve,
    super.onEnd,
  });

  @override
  AnimatedWidgetBaseState<AnimatedAlign> createState() => _AlignState();
}

class _AlignState extends AnimatedWidgetBaseState<AnimatedAlign>
    with PreservedClock<AnimatedAlign> {
  AlignmentGeometryTween? _alignment;
  Tween<double>? _heightFactor;
  Tween<double>? _widthFactor;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _alignment = visitor(
      _alignment,
      widget.alignment,
      (dynamic v) => AlignmentGeometryTween(begin: v as AlignmentGeometry),
    ) as AlignmentGeometryTween?;
    if (widget.heightFactor != null) {
      _heightFactor = visitor(
        _heightFactor,
        widget.heightFactor,
        (dynamic v) => Tween<double>(begin: v as double),
      ) as Tween<double>?;
    }
    if (widget.widthFactor != null) {
      _widthFactor = visitor(
        _widthFactor,
        widget.widthFactor,
        (dynamic v) => Tween<double>(begin: v as double),
      ) as Tween<double>?;
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: _alignment!.evaluate(animation)!,
    heightFactor: _heightFactor?.evaluate(animation),
    widthFactor: _widthFactor?.evaluate(animation),
    child: widget.child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder description) {
    super.debugFillProperties(description);
    description
      ..add(
        DiagnosticsProperty<AlignmentGeometryTween>(
          'alignment',
          _alignment,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Tween<double>>(
          'widthFactor',
          _widthFactor,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Tween<double>>(
          'heightFactor',
          _heightFactor,
          defaultValue: null,
        ),
      );
  }
}

/// An [AnimatedDefaultTextStyle] on a [PreservedClock].
class AnimatedDefaultTextStylePreserved extends AnimatedDefaultTextStyle {
  /// Constructs an [AnimatedDefaultTextStylePreserved].
  // ignore: unnecessary_type_name_in_constructor
  const AnimatedDefaultTextStylePreserved({
    required super.child,
    required super.style,
    required super.duration,
    super.key,
    super.textAlign,
    super.softWrap,
    super.overflow,
    super.maxLines,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.curve,
    super.onEnd,
  });

  @override
  AnimatedWidgetBaseState<AnimatedDefaultTextStyle> createState() =>
      _TextStyleState();
}

class _TextStyleState extends AnimatedWidgetBaseState<AnimatedDefaultTextStyle>
    with
        PreservedClock<AnimatedDefaultTextStyle>,
        CssTransitionClock<AnimatedDefaultTextStyle> {
  // The web's `color` transition apart from the rest of the style.
  late final CssTransition<TextStyle> _style;
  late final CssTransition<Color?> _color;

  @override
  void initState() {
    super.initState();
    _style = css.add(widget.style, (a, b, t) => TextStyle.lerp(a, b, t)!);
    _color = css.color(widget.style.color);
  }

  @override
  void didUpdateWidget(AnimatedDefaultTextStyle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _style.retarget(widget.style, widget.duration, widget.curve);
    _color.retarget(widget.style.color, widget.duration, widget.curve);
  }

  TextStyle get _value {
    final style = _style.value;
    final color = _color.value;
    return color == null || style.foreground != null
        ? style
        : style.copyWith(color: color);
  }

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: _value,
    textAlign: widget.textAlign,
    softWrap: widget.softWrap,
    overflow: widget.overflow,
    maxLines: widget.maxLines,
    textWidthBasis: widget.textWidthBasis,
    textHeightBehavior: widget.textHeightBehavior,
    child: widget.child,
  );
}

/// A [TweenAnimationBuilder] on a [PreservedClock].
class TweenAnimationBuilderPreserved<T extends Object?>
    extends TweenAnimationBuilder<T> {
  /// Constructs a [TweenAnimationBuilderPreserved].
  // ignore: unnecessary_type_name_in_constructor
  const TweenAnimationBuilderPreserved({
    required super.tween,
    required super.duration,
    required super.builder,
    super.key,
    super.curve,
    super.onEnd,
    super.child,
  });

  @override
  ImplicitlyAnimatedWidgetState<ImplicitlyAnimatedWidget> createState() =>
      _TweenState<T>();
}

class _TweenState<T extends Object?>
    extends AnimatedWidgetBaseState<TweenAnimationBuilder<T>>
    with
        PreservedClock<TweenAnimationBuilder<T>>,
        CssTransitionClock<TweenAnimationBuilder<T>> {
  // The first tween, as the SDK's builder keeps it: its end is kept on the
  // run's target, so the SDK's visitor never restarts the run.
  Tween<T>? _tween;
  late final CssProperty<T> _property;

  @override
  void initState() {
    final tween = _tween = widget.tween;
    tween.begin ??= tween.end;
    super.initState();
    final begin = tween.begin as T;
    _property = switch (tween) {
      CssTween<T>() => tween.property(css, begin),
      ColorTween() => css.color(begin as Color?) as CssProperty<T>,
      DecorationTween() =>
        _DecorationProperty(css, begin as Decoration) as CssProperty<T>,
      // Any other tween lerps on its own rule, reading the ends it is given.
      _ => css.add<T>(begin, (a, b, t) {
        tween
          ..begin = a
          ..end = b;
        return tween.transform(t);
      }),
    };
    if (begin != tween.end) {
      _property.retarget(tween.end as T, widget.duration, widget.curve);
    }
  }

  @override
  void didUpdateWidget(TweenAnimationBuilder<T> oldWidget) {
    final tween = _tween!;
    final target = widget.tween.end as T;
    _property.retarget(target, widget.duration, widget.curve);
    // The visitor below finds the target in place, so the SDK's own restart
    // never fires; the run's start comes from the property, never this tween.
    tween.end = target;
    super.didUpdateWidget(oldWidget);
  }

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    assert(
      widget.tween.end != null,
      'Tween provided to TweenAnimationBuilder must have non-null Tween.end '
      'value.',
    );
    // The tween exists from `initState` on, so the visitor never builds one.
    _tween = visitor(
      _tween,
      widget.tween.end,
      (dynamic _) => throw StateError('a tween is always present'),
    ) as Tween<T>?;
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _property.value, widget.child);
}
