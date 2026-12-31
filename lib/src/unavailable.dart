// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyUnavailable: a control that cannot be used at this moment. It stays
// where it is and stays readable, gives a little under a finger, and says why;
// the app picks where the reason shows.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Round any control that cannot be used right now, but will be again: it
/// keeps its place, pales, still gives under a finger, and a press calls
/// [onWhy] with the reason instead of running the control.
///
/// ```dart
/// CloudyUnavailable(
///   why: online ? null : 'desktop is offline.',
///   onWhy: (why) {
///     if (why != null) CloudyToast.show(context, title: why);
///   },
///   child: CloudyButton(label: 'Restart', onPressed: restart),
/// )
/// ```
///
/// Leave it in place and hand it a null [why] while the control works: it
/// fades back, and what the control holds (typed text, its focus) stays. A
/// screen reader hears the control's own name and state, then the reason.
/// Leave out a control that will never be possible here.
class CloudyUnavailable extends StatefulWidget {
  /// Wraps [child].
  const CloudyUnavailable({
    required this.why,
    required this.onWhy,
    required this.child,
    super.key,
  });

  /// Why [child] cannot be used now, one short sentence; null while it can.
  final String? why;

  /// Hears the reason on a tap, Enter, Space or a screen reader's tap, and
  /// null once that reason is over: the control works again, or its reason
  /// became another one. Keep what it hands you.
  final ValueChanged<String?> onWhy;

  /// The control, as it is when it works.
  final Widget child;

  @override
  State<CloudyUnavailable> createState() => _CloudyUnavailableState();
}

class _CloudyUnavailableState extends State<CloudyUnavailable>
    with TickerProviderStateMixin {
  late final CloudyGlide _pale = CloudyGlide(
    vsync: this,
    value: widget.why == null ? 0 : 1,
  );
  late final CloudyGlide _down = CloudyGlide(vsync: this);
  final FocusNode _focus = FocusNode(debugLabel: 'CloudyUnavailable');
  final FocusNode _inside = FocusNode(
    debugLabel: 'CloudyUnavailable inside',
    canRequestFocus: false,
    skipTraversal: true,
  );
  // What held the keyboard in the control when it stopped working.
  FocusNode? _held;
  Offset? _landed;

  bool get _off => widget.why != null;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusMoved);
  }

  void _focusMoved() => setState(() {});

  @override
  void didUpdateWidget(CloudyUnavailable oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.why;
    if (was != null && was != widget.why) {
      cloudyOutOfBuild(() {
        if (mounted && widget.why != was) widget.onWhy(null);
      });
    }
    final wasOff = was != null;
    if (wasOff == _off) return;
    _pale.go(context, _off ? 1 : 0, moves: false);
    if (_off) {
      if (!_inside.hasFocus) return;
      _held = FocusManager.instance.primaryFocus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _off) _focus.requestFocus();
      });
    } else {
      _lift();
      final held = _held;
      _held = null;
      if (held == null || !_focus.hasFocus) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && held.context != null) held.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _pale.dispose();
    _down.dispose();
    _focus
      ..removeListener(_focusMoved)
      ..dispose();
    _inside.dispose();
    super.dispose();
  }

  void _say() {
    if (widget.why case final why?) widget.onWhy(why);
  }

  void _land(PointerDownEvent event) {
    _landed = event.position;
    _down.go(context, 1, spring: CloudyMotion.fingerDown);
  }

  void _follow(PointerMoveEvent event) {
    if (_landed case final from?
        when (event.position - from).distance > kTouchSlop) {
      _lift();
    }
  }

  void _lift() {
    if (_landed == null || !mounted) return;
    _landed = null;
    _down.go(context, 0, spring: CloudyMotion.fingerUp);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyUnavailableScope(
      off: _off,
      child: CloudySmallTargets(
        child: _Paling(
          pale: _pale,
          down: _down,
          still: cloudyReduceMotion(context),
          why: widget.why,
          onTap: _off ? _say : null,
          child: CloudyHitArea(
            child: Focus(
              focusNode: _focus,
              canRequestFocus: _off,
              skipTraversal: !_off,
              includeSemantics: false,
              onKeyEvent: (_, event) => _focus.hasPrimaryFocus
                  ? cloudyActivationKey(event, takes: _off).apply(event, _say)
                  : KeyEventResult.ignored,
              child: Listener(
                onPointerDown: _off ? _land : null,
                onPointerMove: _off ? _follow : null,
                onPointerUp: _off ? (_) => _lift() : null,
                onPointerCancel: _off ? (_) => _lift() : null,
                child: GestureDetector(
                  behavior: _off ? HitTestBehavior.opaque : null,
                  excludeFromSemantics: true,
                  onTap: _off ? _say : null,
                  child: cloudyFocusRing(
                    focused:
                        _off &&
                        _focus.hasPrimaryFocus &&
                        FocusManager.instance.highlightMode ==
                            FocusHighlightMode.traditional,
                    color: p.focusRing,
                    radius: CloudyRadii.nested,
                    keyline: p.bg,
                    child: IgnorePointer(
                      ignoring: _off,
                      child: Focus(
                        focusNode: _inside,
                        descendantsAreFocusable: !_off,
                        includeSemantics: false,
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells the package's controls under a [CloudyUnavailable] that they cannot be
/// used now: a coloured one gives up its colour. Internal.
class CloudyUnavailableScope extends InheritedWidget {
  /// Constructs the scope.
  const CloudyUnavailableScope({
    required this.off,
    required super.child,
    super.key,
  });

  /// Whether the control under it is off for now.
  final bool off;

  /// Whether a control at [context] is off for now.
  static bool holds(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CloudyUnavailableScope>()
          ?.off ??
      false;

  @override
  bool updateShouldNotify(CloudyUnavailableScope oldWidget) =>
      off != oldWidget.off;
}

/// Pales and sinks [child] without building or laying it out, and speaks for
/// it while [why] is set.
class _Paling extends SingleChildRenderObjectWidget {
  const _Paling({
    required this.pale,
    required this.down,
    required this.still,
    required this.why,
    required this.onTap,
    required super.child,
  });

  final ValueListenable<double> pale;
  final ValueListenable<double> down;
  final bool still;
  final String? why;
  final VoidCallback? onTap;

  @override
  _RenderPaling createRenderObject(BuildContext context) => _RenderPaling(
    pale,
    down,
    still: still,
    why: why,
    onTap: onTap,
    direction: Directionality.maybeOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderPaling renderObject) =>
      renderObject
        ..take(still: still)
        ..speak(why, onTap, Directionality.maybeOf(context));
}

class _RenderPaling extends RenderProxyBox {
  _RenderPaling(
    this._pale,
    this._down, {
    required this._still,
    required this._why,
    required this._onTap,
    required this._direction,
  });

  /// What is left of a pale control: as far down as the quietest ink on a
  /// block still reads at 4.5:1.
  static const double _left = 0.8;

  /// How far each side sinks: half of a working control's ground. The words go
  /// along, since the control is one pale picture here.
  static const double _sink = 1;

  final ValueListenable<double> _pale;
  final ValueListenable<double> _down;
  bool _still;
  String? _why;
  VoidCallback? _onTap;
  TextDirection? _direction;
  bool _composites = false;

  void take({required bool still}) {
    if (still == _still) return;
    _still = still;
    markNeedsPaint();
  }

  void speak(String? why, VoidCallback? onTap, TextDirection? direction) {
    final same = why == _why && direction == _direction;
    _why = why;
    _onTap = onTap;
    _direction = direction;
    if (!same) markNeedsSemanticsUpdate();
  }

  bool get _isPale => _pale.value > 0;

  void _paled() {
    if (_composites != _isPale) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _composites = child != null && _isPale;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pale.addListener(_paled);
    _down.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _pale.removeListener(_paled);
    _down.removeListener(markNeedsPaint);
    super.detach();
  }

  double get _scale =>
      _still || size.width == 0 ? 1 : 1 - 2 * _sink * _down.value / size.width;

  Matrix4 get _sunk {
    final centre = size.center(Offset.zero);
    return Matrix4.translationValues(centre.dx, centre.dy, 0)
      ..scaleByDouble(_scale, _scale, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_sunk);
  }

  final LayerHandle<TransformLayer> _transform = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _transform.layer = null;
    super.dispose();
  }

  void _paintPale(PaintingContext context, Offset offset) {
    final share = _pale.value.clamp(0.0, 1.0);
    if (share == 0) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushOpacity(
      offset,
      ((1 - (1 - _left) * share) * 255).round(),
      super.paint,
      oldLayer: layer as OpacityLayer?,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      _transform.layer = null;
      _paintPale(context, offset);
      return;
    }
    _transform.layer = context.pushTransform(
      needsCompositing,
      offset,
      _sunk,
      _paintPale,
      oldLayer: _transform.layer,
    );
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final why = _why;
    if (why == null) return;
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true
      ..hint = why
      ..textDirection = _direction
      ..onTap = cloudyReaderTap(() => _onTap?.call());
  }
}
