// The package's implicit clocks. The framework runs a normal controller's
// `forward`, `reverse`, `animateTo` and `animateBack` at 5% of its length while
// the OS remove-animations flag is on, and the SDK's implicit widgets offer no
// other behaviour. The package reads reduced motion from `MediaQuery`, which an
// app can force either way, and Reduce Motion, which it cannot, so every
// implicit clock here keeps its whole length: each widget below is the SDK
// widget of its name with a `preserve` clock, painting as the SDK's state does.
// Internal.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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
    with PreservedClock<AnimatedContainer> {
  AlignmentGeometryTween? _alignment;
  EdgeInsetsGeometryTween? _padding;
  DecorationTween? _decoration;
  DecorationTween? _foregroundDecoration;
  BoxConstraintsTween? _constraints;
  EdgeInsetsGeometryTween? _margin;
  Matrix4Tween? _transform;
  AlignmentGeometryTween? _transformAlignment;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _alignment = visitor(
      _alignment,
      widget.alignment,
      (dynamic v) => AlignmentGeometryTween(begin: v as AlignmentGeometry),
    ) as AlignmentGeometryTween?;
    _padding = visitor(
      _padding,
      widget.padding,
      (dynamic v) => EdgeInsetsGeometryTween(begin: v as EdgeInsetsGeometry),
    ) as EdgeInsetsGeometryTween?;
    _decoration = visitor(
      _decoration,
      widget.decoration,
      (dynamic v) => DecorationTween(begin: v as Decoration),
    ) as DecorationTween?;
    _foregroundDecoration = visitor(
      _foregroundDecoration,
      widget.foregroundDecoration,
      (dynamic v) => DecorationTween(begin: v as Decoration),
    ) as DecorationTween?;
    _constraints = visitor(
      _constraints,
      widget.constraints,
      (dynamic v) => BoxConstraintsTween(begin: v as BoxConstraints),
    ) as BoxConstraintsTween?;
    _margin = visitor(
      _margin,
      widget.margin,
      (dynamic v) => EdgeInsetsGeometryTween(begin: v as EdgeInsetsGeometry),
    ) as EdgeInsetsGeometryTween?;
    _transform = visitor(
      _transform,
      widget.transform,
      (dynamic v) => Matrix4Tween(begin: v as Matrix4),
    ) as Matrix4Tween?;
    _transformAlignment = visitor(
      _transformAlignment,
      widget.transformAlignment,
      (dynamic v) => AlignmentGeometryTween(begin: v as AlignmentGeometry),
    ) as AlignmentGeometryTween?;
  }

  @override
  Widget build(BuildContext context) => Container(
    alignment: _alignment?.evaluate(animation),
    padding: _padding?.evaluate(animation),
    decoration: _decoration?.evaluate(animation),
    foregroundDecoration: _foregroundDecoration?.evaluate(animation),
    constraints: _constraints?.evaluate(animation),
    margin: _margin?.evaluate(animation),
    transform: _transform?.evaluate(animation),
    transformAlignment: _transformAlignment?.evaluate(animation),
    clipBehavior: widget.clipBehavior,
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
          showName: false,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsetsGeometryTween>(
          'padding',
          _padding,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<DecorationTween>(
          'bg',
          _decoration,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<DecorationTween>(
          'fg',
          _foregroundDecoration,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<BoxConstraintsTween>(
          'constraints',
          _constraints,
          showName: false,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsetsGeometryTween>(
          'margin',
          _margin,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<Matrix4Tween>.has('transform', _transform))
      ..add(
        DiagnosticsProperty<AlignmentGeometryTween>(
          'transformAlignment',
          _transformAlignment,
          defaultValue: null,
        ),
      );
  }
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
    with PreservedClock<AnimatedDefaultTextStyle> {
  TextStyleTween? _style;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _style = visitor(
      _style,
      widget.style,
      (dynamic v) => TextStyleTween(begin: v as TextStyle),
    ) as TextStyleTween?;
  }

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: _style!.evaluate(animation),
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
    with PreservedClock<TweenAnimationBuilder<T>> {
  Tween<T>? _tween;

  @override
  void initState() {
    _tween = widget.tween;
    _tween!.begin ??= _tween!.end;
    super.initState();
    if (_tween!.begin != _tween!.end) controller.forward();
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
      widget.builder(context, _tween!.evaluate(animation), widget.child);
}
