// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPointerTrail: the web ambient layer's comet tail and light halo
// (cursor.md items 9 and 10, cursor-v1.css `#cursor-comet` / `#cursor-halo`,
// cursor-v1.js `cometFrame`), drawn over the app behind the OS arrow. No drawn
// ring and no dot grid: the OS cursor stays. A mouse draws it; touch, a stylus
// and reduced motion draw nothing, exactly where the web builds no ring.
//
// The comet records every mouse move and ticks only while a point younger
// than the 260ms tail remains, then parks. The halo shows while the cursor
// Flutter's MouseTracker resolves under the pointer is the click hand (the
// web keys it off `cursor: pointer`), re-derived after every frame as the
// tracker re-derives its own, so it follows anything that moves under a still
// pointer.
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The comet tail and the light halo, trailing a mouse over [child].
///
/// `CloudyThemeBuilder` installs it; an app that builds its theme another way
/// adds it once, above every route and dialog:
///
/// ```dart
/// MaterialApp(builder: (context, child) => CloudyPointerTrail(child: child!))
/// ```
///
/// It adds no hit testing: every tap and hover reaches [child] as before. A
/// trail under another trail draws nothing, so installing it twice paints
/// once.
class CloudyPointerTrail extends StatefulWidget {
  /// Constructs a [CloudyPointerTrail].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPointerTrail({required this.child, super.key});

  /// The app the trail draws over.
  final Widget child;

  @override
  State<CloudyPointerTrail> createState() => _CloudyPointerTrailState();
}

// cursor-v1.js `TAIL_MS`.
const Duration _tail = Duration(milliseconds: 260);

class _CometPoint {
  /// Constructs a point recorded at [position].
  // ignore: unnecessary_type_name_in_constructor
  _CometPoint(this.position);

  final Offset position;
  Duration age = Duration.zero;
}

class _TrailModel extends ChangeNotifier {
  final List<_CometPoint> points = [];

  /// The pointer's last position in global coordinates; null once it left.
  Offset? pointer;

  /// Where the halo sits: the pointer's last position, kept after it left so
  /// the halo fades out where it was.
  Offset? haloAt;

  void changed() => notifyListeners();
}

class _CloudyPointerTrailState extends State<CloudyPointerTrail>
    with TickerProviderStateMixin {
  final _TrailModel _model = _TrailModel();
  late final Ticker _comet = createTicker(_tick);
  Duration _lastTick = Duration.zero;
  // The trail runs whenever the package's reduced-motion reading is off, which
  // an app can force through `MediaQuery` (Reduce Motion overrides it), so the
  // OS disable-animations flag must not cut the halo to the 5% a normal
  // controller runs under it.
  late final AnimationController _halo = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
    reverseDuration: CloudyMotion.outNear,
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _active = false;
  bool _showing = false;
  bool _standingDown = false;
  late int _viewId;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _afterEachFrame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewId = View.of(context).viewId;
    final nested = context.getInheritedWidgetOfExactType<_TrailScope>() != null;
    final active = !nested && !cloudyReduceMotion(context);
    if (active == _active) return;
    _active = active;
    if (!active) _clear();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _comet.dispose();
    _halo.dispose();
    _model.dispose();
    super.dispose();
  }

  void _clear() {
    _model.points.clear();
    _model.pointer = null;
    _model.haloAt = null;
    _comet.stop();
    _showing = false;
    _halo.value = 0;
    _model.changed();
  }

  // The global route sees every pointer event, so the trail tracks the mouse
  // without taking a hit test entry of its own (cursor-v1.js listens on
  // window).
  void _onPointer(PointerEvent event) {
    // The route hears every window; the model holds this view's positions.
    if (!_active || event.viewId != _viewId) return;
    if (event.kind != PointerDeviceKind.mouse) {
      // A finger stands the halo down until the mouse moves again.
      if (event is PointerDownEvent) {
        _standingDown = true;
        _setHalo(show: false);
      }
      return;
    }
    if (event is PointerRemovedEvent) {
      _model.pointer = null;
      _setHalo(show: false);
      _model.changed();
      return;
    }
    if (event is! PointerHoverEvent && event is! PointerMoveEvent) return;
    _standingDown = false;
    _model.pointer = event.position;
    _model.haloAt = event.position;
    _model.points.add(_CometPoint(event.position));
    if (!_comet.isActive) {
      _lastTick = Duration.zero;
      _comet.start();
    }
    _model.changed();
  }

  void _tick(Duration elapsed) {
    final step = elapsed - _lastTick;
    _lastTick = elapsed;
    for (final p in _model.points) {
      p.age += step;
    }
    _model.points.removeWhere((p) => p.age >= _tail);
    if (_model.points.isEmpty) _comet.stop();
    _model.changed();
  }

  // Post-frame callbacks never request a frame, so this costs nothing while
  // the screen is still; MouseTracker re-derives its cursor at the same point.
  void _afterEachFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pointer = _model.pointer;
      _setHalo(
        show:
            _active &&
            !_standingDown &&
            pointer != null &&
            _cursorAt(pointer) == SystemMouseCursors.click,
      );
      _afterEachFrame();
    }, debugLabel: 'CloudyPointerTrail.halo');
  }

  // MouseTracker's own rule (mouse_tracker.dart `_handleDeviceUpdate`,
  // mouse_cursor.dart `firstNonDeferred`, the tracker's basic fallback): the
  // first cursor along the hit test path that does not defer, else the basic
  // arrow. The deferral test reads the cursor as declared; what the OS then
  // shows is its session's cursor, and a WidgetStateMouseCursor's session is
  // the cursor it resolves for no state (widget_state.dart `createSession`).
  MouseCursor _cursorAt(Offset position) {
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(result, position, _viewId);
    for (final entry in result.path) {
      final Object target = entry.target;
      if (target is MouseTrackerAnnotation &&
          target.cursor != MouseCursor.defer) {
        var cursor = target.cursor;
        while (cursor is WidgetStateMouseCursor) {
          cursor = cursor.resolve(const <WidgetState>{});
        }
        return cursor;
      }
    }
    return SystemMouseCursors.basic;
  }

  // cursor-v1.css: the halo arrives on --dur-near with --ease-out and leaves on
  // --dur-out-near with --ease.
  void _setHalo({required bool show}) {
    if (show == _showing) return;
    _showing = show;
    if (show) {
      _halo.animateTo(1, curve: CloudyMotion.easeOut);
    } else {
      _halo.animateBack(0, curve: CloudyMotion.standard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cursor = Theme.of(context).brightness == Brightness.dark
        ? cloudyCursorDark
        : cloudyCursorLight;
    return _TrailScope(
      // Non-directional on purpose: CloudyThemeBuilder installs the trail
      // above MaterialApp, where no Directionality exists yet.
      child: Stack(
        fit: StackFit.passthrough,
        alignment: Alignment.topLeft,
        textDirection: TextDirection.ltr,
        children: [
          // The comet repaints every frame it runs; the app keeps its layer.
          RepaintBoundary(child: widget.child),
          Positioned.fill(
            child: _TrailPaint(model: _model, halo: _halo, cursor: cursor),
          ),
        ],
      ),
    );
  }
}

class _TrailScope extends InheritedWidget {
  /// Constructs the marker a nested trail reads.
  // ignore: unnecessary_type_name_in_constructor
  const _TrailScope({required super.child});

  @override
  bool updateShouldNotify(_TrailScope oldWidget) => false;
}

class _TrailPaint extends LeafRenderObjectWidget {
  /// Constructs the paint layer over the app.
  // ignore: unnecessary_type_name_in_constructor
  const _TrailPaint({
    required this.model,
    required this.halo,
    required this.cursor,
  });

  final _TrailModel model;
  final Animation<double> halo;
  final CloudyCursor cursor;

  @override
  _RenderTrail createRenderObject(BuildContext context) =>
      _RenderTrail(model, halo, cursor);

  @override
  void updateRenderObject(BuildContext context, _RenderTrail renderObject) {
    renderObject.cursor = cursor;
  }
}

class _RenderTrail extends RenderBox {
  /// Constructs the render box; it repaints when the model or halo moves.
  // ignore: unnecessary_type_name_in_constructor
  _RenderTrail(this._model, this._halo, this._cursor);

  final _TrailModel _model;
  final Animation<double> _halo;

  CloudyCursor get cursor => _cursor;
  CloudyCursor _cursor;
  set cursor(CloudyCursor value) {
    if (identical(value, _cursor)) return;
    _cursor = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _model.addListener(markNeedsPaint);
    _halo.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _model.removeListener(markNeedsPaint);
    _halo.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  // cursor-v1.css `#cursor-halo`: radial-gradient(circle 46px ...), hollow to
  // 10px, the ink at 15px, then color-mix(in oklab, ink N%, transparent),
  // which is the ink at alpha N.
  static const double _haloRadius = 46;
  static const List<double> _haloStops = [0, 10, 15, 20, 26, 32, 39, 46];
  static const List<double> _haloAlphas = [0, 0, 1, 0.70, 0.40, 0.18, 0.06, 0];

  @override
  void paint(PaintingContext context, Offset offset) {
    final haloAt = _model.haloAt;
    final points = _model.points;
    final opacity = _halo.value;
    final haloShows = haloAt != null && opacity > 0;
    if (!haloShows && points.length < 2) return;
    // A cached raster of this picture would be drawn srcOver, dropping the
    // halo's blend; the trail changes whenever it shows anyway.
    context.setWillChangeHint();
    final toLocal = Matrix4.tryInvert(getTransformTo(null));
    if (toLocal == null) return;
    Offset local(Offset global) =>
        MatrixUtils.transformPoint(toLocal, global) + offset;
    final canvas = context.canvas
      ..save()
      // Each trail draws only inside its own box, so trails side by side read
      // as one layer over the whole view.
      ..clipRect(offset & size);
    if (haloShows) _paintHalo(canvas, local(haloAt), opacity);
    if (points.length >= 2) {
      _paintComet(canvas, [for (final p in points) local(p.position)]);
    }
    canvas.restore();
  }

  void _paintHalo(Canvas canvas, Offset center, double opacity) {
    final ink = _cursor.haloInk;
    final peak = _cursor.haloPeak * opacity;
    // Every stop is the ink itself, so the falloff never passes through
    // another colour however the engine interpolates.
    final shader = ui.Gradient.radial(
      center,
      _haloRadius,
      [for (final a in _haloAlphas) ink.withValues(alpha: a * peak)],
      [for (final s in _haloStops) s / _haloRadius],
    );
    canvas.drawCircle(
      center,
      _haloRadius,
      Paint()
        ..shader = shader
        ..blendMode = _cursor.haloBlend,
    );
  }

  // cursor-v1.js `cometFrame`: alpha falls as the square toward the tail, the
  // stroke tapers 1px to 3px, and a 2.2px dot marks the head.
  void _paintComet(Canvas canvas, List<Offset> points) {
    final comet = _cursor.comet;
    final n = points.length;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < n - 1; i++) {
      final p = i / (n - 1);
      stroke
        ..color = comet.withValues(alpha: p * p)
        ..strokeWidth = 1 + 2 * p;
      canvas.drawLine(points[i], points[i + 1], stroke);
    }
    canvas.drawCircle(points[n - 1], 2.2, Paint()..color = comet);
  }
}
