// The Android touch target ("44 look, 48 hit on Android"): a control keeps its
// 44px look and layout everywhere, and on Android a tap in the 48x48 rect
// centred on it reaches it. Internal except the root layer an app installs.
//
// Each control's box is a [CloudyHitArea]; the ring around it is real only
// under a [CloudyHitAreaRouter] at the app root, because a tight parent (a
// row, a list item) ends a hit outside its own box before any child sees it.
// The router sits above every parent, so it can hand a tap that lands on no
// control to the control whose ring holds it.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart'
    show Theme, kMinInteractiveDimension;

/// A control's touch target: its box, grown on Android to the 48dp ring a
/// [CloudyHitAreaRouter] above it routes taps from. Layout and paint stay the
/// child's.
class CloudyHitArea extends SingleChildRenderObjectWidget {
  /// Constructs a [CloudyHitArea].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyHitArea({required Widget super.child, super.key});

  static Size _minSize(BuildContext context) =>
      Theme.of(context).platform == TargetPlatform.android
      ? const Size.square(kMinInteractiveDimension)
      : Size.zero;

  @override
  RenderCloudyHitArea createRenderObject(BuildContext context) =>
      RenderCloudyHitArea(_minSize(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyHitArea renderObject,
  ) {
    renderObject.minSize = _minSize(context);
  }
}

/// The render box behind [CloudyHitArea]: its layout is its child's; its
/// ring reaches [minSize] around the child's centre.
class RenderCloudyHitArea extends RenderProxyBox {
  /// Constructs a [RenderCloudyHitArea].
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyHitArea(this._minSize);

  /// The target floor: 48x48 on Android, zero (the child's box) elsewhere.
  Size get minSize => _minSize;
  Size _minSize;
  set minSize(Size value) {
    if (value == _minSize) return;
    _minSize = value;
    markNeedsSemanticsUpdate();
  }

  RenderCloudyHitAreaRouter? _router;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderCloudyHitAreaRouter) {
        _router = node.._areas.add(this);
        break;
      }
    }
  }

  @override
  void detach() {
    _router?._areas.remove(this);
    _router = null;
    super.detach();
  }

  Rect get _box => Offset.zero & size;

  Rect get _ring => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: math.max(size.width, _minSize.width),
    height: math.max(size.height, _minSize.height),
  );

  bool get _grows =>
      hasSize && (size.width < _minSize.width || size.height < _minSize.height);

  // `Size.contains` excludes the far edge, so a point on it routes this far in.
  static const double _edgeInset = 0.5;

  Offset _nearestInside(Offset point) => Offset(
    clampDouble(point.dx, 0, math.max(0, size.width - _edgeInset)),
    clampDouble(point.dy, 0, math.max(0, size.height - _edgeInset)),
  );

  // A routed tap reaches the leaf under the nearest point of the box (a
  // segment, the slider track), and its events keep their true position.
  bool _hitTestRing(BoxHitTestResult result, Offset position) {
    if (!child!.hitTest(result, position: _nearestInside(position))) {
      return false;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // The ring is the target only where a router makes it one.
  @override
  Rect get semanticBounds => _router != null && _grows ? _ring : _box;

  // The control's node is this box's own, so its rect is the ring; the
  // child's semantics merge into it.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }
}

/// The root layer that makes every Android [CloudyHitArea] ring real. A tap
/// that lands on no control goes to the control whose ring holds it, nearest
/// first; a tap on a control's own box always stays that control's, and a
/// ring never reaches past anything painted over it. `CloudyThemeBuilder`
/// installs it; an app that builds its theme another way adds it once:
///
/// ```dart
/// MaterialApp(builder: (context, child) => CloudyHitAreaRouter(child: child!))
/// ```
class CloudyHitAreaRouter extends SingleChildRenderObjectWidget {
  /// Constructs a [CloudyHitAreaRouter].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyHitAreaRouter({required Widget super.child, super.key});

  @override
  RenderCloudyHitAreaRouter createRenderObject(BuildContext context) =>
      RenderCloudyHitAreaRouter();
}

/// The render box behind [CloudyHitAreaRouter].
class RenderCloudyHitAreaRouter extends RenderProxyBox {
  final Set<RenderCloudyHitArea> _areas = {};

  // The routed control's entries go in first, so its recognizers join the
  // gesture arena ahead of every ancestor's (a tappable card around it, the
  // list it scrolls in) exactly as a tap on its own box would.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final area = _routeFor(position);
    if (area != null) {
      result.addWithPaintTransform(
        transform: area.getTransformTo(this),
        position: position,
        hitTest: area._hitTestRing,
      );
    }
    return super.hitTest(result, position: position) || area != null;
  }

  RenderCloudyHitArea? _routeFor(Offset position) {
    if (_areas.isEmpty || !size.contains(position)) return null;
    final candidates = <(double, RenderCloudyHitArea)>[];
    for (final area in _areas) {
      if (!area._grows) continue;
      final toArea = Matrix4.tryInvert(area.getTransformTo(this));
      if (toArea == null) continue;
      final local = MatrixUtils.transformPoint(toArea, position);
      if (!area._ring.contains(local) || area._box.contains(local)) continue;
      candidates.add(((local - area._nearestInside(local)).distance, area));
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    final landed = BoxHitTestResult();
    child?.hitTest(landed, position: position);
    final targets = [for (final entry in landed.path) entry.target];
    for (final (_, area) in candidates) {
      if (_landsOnlyAround(targets, area) && _reaches(area, position)) {
        return area;
      }
    }
    return null;
  }

  // The tap hit nothing but the area's own ancestors: no other control, no
  // label, no route or barrier painted over it.
  bool _landsOnlyAround(List<HitTestTarget> targets, RenderCloudyHitArea area) {
    final ancestors = <RenderObject>{};
    for (var node = area.parent; node != null; node = node.parent) {
      ancestors.add(node);
    }
    return targets.every(ancestors.contains);
  }

  // A tap on the box's nearest point would reach the area itself: nothing
  // covers it there, and no offstage or ignoring ancestor hides it.
  bool _reaches(RenderCloudyHitArea area, Offset position) {
    final toArea = Matrix4.tryInvert(area.getTransformTo(this));
    if (toArea == null) return false;
    final local = MatrixUtils.transformPoint(toArea, position);
    final edge = MatrixUtils.transformPoint(
      area.getTransformTo(this),
      area._nearestInside(local),
    );
    final probe = BoxHitTestResult();
    child?.hitTest(probe, position: edge);
    return probe.path.any((entry) => identical(entry.target, area));
  }
}
