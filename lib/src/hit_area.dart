// The Android touch target ("44 look, 48 hit on Android"): a control keeps its
// 44px look and layout everywhere, and on Android a tap in the 48x48 rect
// centred on it reaches it. Internal except the root layer an app installs.
//
// Each control's box is a [CloudyHitArea]; the ring around it is real only
// under a [CloudyHitAreaRouter] at the app root, because a tight parent (a
// row, a list item) ends a hit outside its own box before any child sees it.
// The router sits above every parent, so it can hand a tap that lands on no
// control to the control whose ring holds it. A widget that adds to a
// control's node (a tooltip, a menu's anchor) merges it through
// [RenderCloudyMergedControl], which keeps the ring as the merged node's rect.
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show DiagnosticsNode, FlutterError, clampDouble;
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

/// One semantics node for a control and the widget around it that adds to
/// it (a tooltip's description, a menu's expanded state). Every package
/// control is a node of its own ([RenderCloudyHitArea]), so the control's
/// node merges into this one, and this node keeps the control's Android 48dp
/// ring as its rect. A subclass adds its state in
/// [describeSemanticsConfiguration] and names the misuse in
/// [describeExtraControls].
abstract class RenderCloudyMergedControl extends RenderProxyBox {
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true;
  }

  /// The debug error for a child holding [controls] controls, more than one,
  /// which would merge into one node.
  List<DiagnosticsNode> describeExtraControls(int controls);

  // The merge runs here, at semantics time, so this is where a second
  // control shows: its node arrives among the merged children.
  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    assert(() {
      int count(SemanticsNode n) {
        var inner = 0;
        n.visitChildren((child) {
          inner += count(child);
          return true;
        });
        // A merging node (a tooltip's, a menu anchor's) also reports the
        // actions of the nodes under it: it is a control of its own only
        // when none of them is.
        if (n.mergeAllDescendantsIntoThisNode && inner > 0) return inner;
        final acts = _actions.any(n.getSemanticsData().hasAction);
        return inner + (acts ? 1 : 0);
      }

      final controls = children.fold(0, (sum, n) => sum + count(n));
      if (controls > 1) {
        throw FlutterError.fromParts(describeExtraControls(controls));
      }
      return true;
    }(), 'checks the one control in debug builds only');
    super.assembleSemanticsNode(node, config, children);
  }

  /// The actions that make a node a control a user acts on.
  static const List<SemanticsAction> _actions = [
    SemanticsAction.tap,
    SemanticsAction.longPress,
    SemanticsAction.increase,
    SemanticsAction.decrease,
    SemanticsAction.setText,
  ];

  // The box, grown to every control ring inside it.
  @override
  Rect get semanticBounds {
    var bounds = paintBounds;
    void visit(RenderObject node) {
      if (node is RenderCloudyHitArea) {
        bounds = bounds.expandToInclude(
          MatrixUtils.transformRect(
            node.getTransformTo(this),
            node.semanticBounds,
          ),
        );
      }
      node.visitChildren(visit);
    }

    visitChildren(visit);
    return bounds;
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
      if (_landsUnder(targets, area) && _reaches(area, position)) {
        return area;
      }
    }
    return null;
  }

  // The tap hit nothing above the area: each render object it hit is an
  // ancestor of the area or painted before it (a surface the control sits
  // on), and none is another control's own box. A route, a barrier, a label
  // or a box painted over the ring stops it.
  bool _landsUnder(List<HitTestTarget> targets, RenderCloudyHitArea area) {
    // Each ancestor of the area, mapped to its child on the way down to it.
    final towardArea = <RenderObject, RenderObject>{};
    RenderObject node = area;
    for (var up = area.parent; up != null; node = up, up = up.parent) {
      towardArea[up] = node;
    }
    for (final target in targets) {
      if (target is! RenderObject || towardArea.containsKey(target)) continue;
      if (target is RenderCloudyHitArea) return false;
      var branch = target;
      var fork = target.parent;
      while (fork != null && !towardArea.containsKey(fork)) {
        branch = fork;
        fork = fork.parent;
      }
      if (fork == null || !_paintsFirst(fork, branch, towardArea[fork]!)) {
        return false;
      }
    }
    return true;
  }

  // Whether [first] paints before [second] among [parent]'s children (a
  // stack's, a row's, the overlay's routes: child order is paint order), so
  // [second] sits over it.
  static bool _paintsFirst(
    RenderObject parent,
    RenderObject first,
    RenderObject second,
  ) {
    var seenFirst = false;
    var firstBeforeSecond = false;
    parent.visitChildren((child) {
      if (identical(child, first)) seenFirst = true;
      if (identical(child, second)) firstBeforeSecond = seenFirst;
    });
    return firstBeforeSecond;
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
