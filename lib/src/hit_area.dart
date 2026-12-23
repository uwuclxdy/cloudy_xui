// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The touch target: a control keeps its layout, and on Android a tap in the
// 48x48 rect centred on it reaches it, from every pointer but a mouse and a
// trackpad, which keep the box. The rows that are themselves the target lay
// out at the 44 floor on a touch platform; every control drawn under it (the
// buttons, the fields, the select's trigger and options, the menu's rows at
// 36 or 40, and the small ones: the filter chip, the drawn segmented
// control, the breadcrumb, the chart's legend toggle, the notice strip's
// action, the copy chip) sits under [CloudySmallTargets], which grows its
// ring to 44x44 on iOS too. A ring takes a tap over plain ground and over a
// tappable around the control (a card, a list row); over a neighbouring
// tappable's own pixels (a control box, a platform view, a tap handler, a
// linked text span with a recognizer) the tap stays there. Three surfaces
// escape it: a slider track that handles its own pointer still gives the
// ring's tap to the control whose ring holds it, a raw Listener surface
// taking pointer-down stops the ring so the tap reaches nothing, and a span
// whose recognizer takes no quick tap (a long-press or drag one, or a
// disabled link) fires nothing. Internal except the root layer an app
// installs.
//
// Each control's box is a [CloudyHitArea]; the ring around it is real only
// under a [CloudyHitAreaRouter] at the app root, because a tight parent (a
// row, a list item) ends a hit outside its own box before any child sees it.
// The router sits above every parent, so it can hand a tap that lands on no
// control to the control whose ring holds it. A control grown past its look
// to the coarse floor names that growth a touch band, the same ring inside its
// box, on every platform and with no router. A widget that adds to a
// control's node (a tooltip, a menu's anchor) merges it through
// [RenderCloudyMergedControl], which keeps the ring as the merged node's rect,
// and hands what it adds to an iOS 26+ native control under it instead
// ([CloudyMergedAdditions]).
import 'dart:math' as math;
import 'dart:ui' show CheckedState, SemanticsFlags, Tristate;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart'
    show
        ChangeNotifier,
        DiagnosticsNode,
        FlutterError,
        FlutterErrorDetails,
        clampDouble,
        listEquals,
        precisionErrorTolerance;
import 'package:flutter/gestures.dart'
    show
        HitTestEntry,
        HitTestTarget,
        PointerDeviceKind,
        PointerEvent,
        PointerHoverEvent;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart'
    show Theme, kMinInteractiveDimension;

/// A control's touch target: its box, grown on Android to the 48dp ring, and
/// on iOS under [CloudySmallTargets] to the 44pt ring, that a
/// [CloudyHitAreaRouter] above it routes taps from. Layout and paint stay the
/// child's.
class CloudyHitArea extends SingleChildRenderObjectWidget {
  /// Constructs a [CloudyHitArea].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyHitArea({
    required Widget super.child,
    super.key,
    this.touchBand = EdgeInsets.zero,
  });

  /// How much of the box's outer edge is a finger's alone: a control grown
  /// past its look to the coarse floor, its child inset by this. A cursor
  /// device takes the control on the box inside it.
  final EdgeInsets touchBand;

  static Size _minSize(BuildContext context) =>
      switch (Theme.of(context).platform) {
        TargetPlatform.android => const Size.square(kMinInteractiveDimension),
        TargetPlatform.iOS when CloudySmallTargets.holds(context) =>
          const Size.square(CloudyControls.minTarget),
        _ => Size.zero,
      };

  @override
  RenderCloudyHitArea createRenderObject(BuildContext context) =>
      RenderCloudyHitArea(_minSize(context))..touchBand = touchBand;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyHitArea renderObject,
  ) {
    renderObject
      ..minSize = _minSize(context)
      ..touchBand = touchBand;
  }
}

/// Marks the controls under it as drawn below the touch floor (the buttons,
/// the fields, the select's trigger, the pager's buttons, the menu's and the
/// palette's rows, the filter chip, the drawn segmented control, the
/// breadcrumb, the chart's legend toggle, the notice strip's action, the copy
/// chip): on iOS their [CloudyHitArea] ring reaches the 44pt floor, as every
/// control's reaches 48dp on Android.
/// Internal.
class CloudySmallTargets extends InheritedWidget {
  /// Constructs the marker.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySmallTargets({required super.child, super.key});

  /// Whether a [CloudySmallTargets] sits above [context]. Registers no
  /// dependency: a family builds the marker on every build, so it never
  /// changes under a mounted area.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudySmallTargets>() != null;

  @override
  bool updateShouldNotify(CloudySmallTargets oldWidget) => false;
}

/// The render box behind [CloudyHitArea]: its layout is its child's; its
/// ring reaches [minSize] around the child's centre.
class RenderCloudyHitArea extends RenderProxyBox {
  /// Constructs a [RenderCloudyHitArea].
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyHitArea(this._minSize);

  /// The target floor: 48x48 on Android, 44x44 on iOS under
  /// [CloudySmallTargets], zero (the child's box) elsewhere.
  Size get minSize => _minSize;
  Size _minSize;
  set minSize(Size value) {
    if (value == _minSize) return;
    _minSize = value;
    // The ring is the node's rect. A semantics mark alone leaves this node's
    // own cached rect in place (only a relayout boundary's mark clears a
    // forming node's geometry, and this box is none); a control that changes
    // platform or gains its router in one pump re-reads the ring on the next
    // layout.
    markNeedsLayout();
  }

  /// The box's outer edge a cursor device does not reach
  /// ([CloudyHitArea.touchBand]).
  EdgeInsets touchBand = EdgeInsets.zero;

  RenderCloudyHitAreaRouter? _router;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderCloudyHitAreaRouter) {
        if (!identical(_router, node)) {
          _router = node.._areas.add(this);
        }
        break;
      }
    }
  }

  @override
  void detach() {
    if (_router != null) {
      _router!._areas.remove(this);
      _router = null;
    }
    super.detach();
  }

  Rect get _box => Offset.zero & size;

  // The band is a ring inside the box: a finger's alone, on the same terms.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final inBand =
        _box.contains(position) &&
        !touchBand.deflateRect(_box).contains(position);
    return inBand
        ? _hitTestRing(result, position)
        : super.hitTest(result, position: position);
  }

  Rect get _ring => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: math.max(size.width, _minSize.width),
    height: math.max(size.height, _minSize.height),
  );

  bool get _grows =>
      hasSize && (size.width < _minSize.width || size.height < _minSize.height);

  // A routed point sits this far inside both edges: `Size.contains` excludes
  // a box's far edge, and a sliver's hit test its main-axis far end, which a
  // reversed viewport draws at the box's near edge.
  static const double _edgeInset = 0.5;

  Offset _nearestInside(Offset point) =>
      Offset(_inside(point.dx, size.width), _inside(point.dy, size.height));

  static double _inside(double at, double extent) => extent < 2 * _edgeInset
      ? extent / 2
      : clampDouble(at, _edgeInset, extent - _edgeInset);

  // How far along the way from the nearest point to the box's centre each
  // landing try sits: a rounded box that clips its hit test (a field's
  // corner) misses its gesture beside a corner, while an opaque layer over
  // the clip (a hover region) still answers there; a few px further in the
  // gesture takes it.
  static const List<double> _landingSteps = [0, 1 / 16, 1 / 8, 1 / 4, 1 / 2, 1];

  // The point a ring tap at [point] lands on: walking from the box's nearest
  // point towards its centre, the first whose hit reaches a listener that
  // starts a gesture on pointer-down, else the first the child takes a hit
  // at.
  Offset? _landing(Offset point) {
    final nearest = _nearestInside(point);
    final centre = size.center(Offset.zero);
    Offset? hit;
    for (final t in _landingSteps) {
      final at = Offset.lerp(nearest, centre, t)!;
      final result = BoxHitTestResult();
      if (!child!.hitTest(result, position: at)) continue;
      if (result.path.any(_startsGesture)) return at;
      hit ??= at;
    }
    return hit;
  }

  static bool _startsGesture(HitTestEntry entry) => switch (entry.target) {
    final RenderPointerListener listener => listener.onPointerDown != null,
    _ => false,
  };

  // A routed tap reaches the leaf under the nearest point of the box the
  // child takes (a segment, the slider track), and its events keep their
  // true position.
  // A hit test carries no pointer kind, so each routed target that takes
  // events sits behind a [_TouchTarget], which drops a mouse's and a
  // trackpad's events and every hover and is no [MouseTrackerAnnotation]: a
  // cursor device neither hovers, shows the cursor of, nor clicks a control
  // from its ring.
  bool _hitTestRing(BoxHitTestResult result, Offset position) {
    final landing = _landing(position);
    final routed = BoxHitTestResult();
    if (landing == null || !child!.hitTest(routed, position: landing)) {
      return false;
    }
    for (final entry in routed.path) {
      result.addWithRawTransform(
        transform: entry.transform,
        position: position,
        hitTest: (result, _) {
          result.add(_reAdded(entry));
          return true;
        },
      );
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // The SDK finds a `TapRegion` (its surface's registered set) and a
  // `MetaData` (a `DragTarget`, a scaffold's status-bar check) on a hit
  // test's path by identity or type; both take no events and set no cursor,
  // so they go on the path as themselves.
  static HitTestEntry _reAdded(HitTestEntry entry) => switch (entry) {
    BoxHitTestEntry(target: final RenderBox target, :final localPosition)
        when target is RenderTapRegion || target is RenderMetaData =>
      BoxHitTestEntry(target, localPosition),
    _ => HitTestEntry(_TouchTarget(entry)),
  };

  // The ring is the target only where a router makes it one. It stays the
  // rect even where a tap in a side's band goes elsewhere or nowhere (a
  // neighbour's own box or nearer ring, something painted over), so there the
  // rect overstates the reach by up to that band's depth.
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

// A target a ring routed to, reached by every pointer but a mouse and a
// trackpad (a touch, a stylus either end, an unknown tool), and never by a
// hover: the ring is a finger's floor, and a cursor device keeps the control's
// own box. A hover would reach it with no enter, since it is no annotation.
final class _TouchTarget implements HitTestTarget {
  /// Guards [_entry]'s target.
  // ignore: unnecessary_type_name_in_constructor
  _TouchTarget(this._entry);

  final HitTestEntry _entry;

  static const Set<PointerDeviceKind> _cursorKinds = {
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerHoverEvent || _cursorKinds.contains(event.kind)) return;
    _entry.target.handleEvent(event, _entry);
  }
}

/// One semantics node for a control and the widget around it that adds to
/// it (a tooltip's description, a menu's expanded state). Every package
/// control is a node of its own ([RenderCloudyHitArea]), so the control's
/// node merges into this one, and this node keeps the control's touch ring
/// as its rect. A subclass adds its state in
/// [describeSemanticsConfiguration] and names the misuse in
/// [describeExtraControls].
///
/// A native control under it (iOS 26+) keeps its own node on the control's
/// rect, and a [CloudyControlFamily] under it a node per target, which a
/// merge would fold into one. While [natives] counts either, this node
/// merges and adds nothing ([mergesControl] false), a plain container: a
/// native control's node carries what the family adds
/// ([CloudyMergedAdditions]), a native segment's node the message only, and a
/// drawn family's targets neither. Apple's tab bar, whose only Flutter node
/// is its platform view's with no action and no control role, carries
/// neither and counts through [CloudyNativeChildren.unseen].
abstract class RenderCloudyMergedControl extends RenderProxyBox {
  CloudyNativeChildren? _natives;
  // Whether the one-control check refused the controls now under this node,
  // debug only: it refuses once, and again once they drop to one.
  bool _refused = false;

  /// The controls under this node that keep nodes of their own (a native
  /// control, a [CloudyControlFamily]), counted by each one as it mounts.
  CloudyNativeChildren? get natives => _natives;
  set natives(CloudyNativeChildren? value) {
    if (identical(value, _natives)) return;
    if (attached) _natives?.removeListener(markNeedsSemanticsUpdate);
    _natives = value;
    if (attached) value?.addListener(markNeedsSemanticsUpdate);
    markNeedsSemanticsUpdate();
  }

  /// Whether this node merges its control and adds its state: false while a
  /// native control or a [CloudyControlFamily] sits under it.
  bool get mergesControl => !(_natives?.any ?? false);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _natives?.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    _natives?.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // A boundary either way, so the one-control check below sees every
    // control under it, native ones included.
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = mergesControl;
  }

  /// The debug error for a child holding [controls] controls, more than one,
  /// which would merge into one node.
  List<DiagnosticsNode> describeExtraControls(int controls);

  // The merge runs here, at semantics time, so this is where a second
  // control shows: its node arrives among the children.
  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    assert(() {
      // Apple's tab bar's platform view node counts no control by itself.
      final controls = _countAll(children) + (_natives?.unseen ?? 0);
      if (controls <= 1) {
        _refused = false;
      } else if (!_refused) {
        // Refused once until the controls drop to one, and reported rather
        // than thrown: a throw here leaves the tree half built, and the next
        // flush (a native view's node arriving under a control's) fails the
        // framework's own build check.
        _refused = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts(describeExtraControls(controls)),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'checks the one control in debug builds only');
    super.assembleSemanticsNode(node, config, children);
  }

  // A family's own targets arrive as siblings carrying its tag, and count as
  // one control between them.
  static int _countAll(Iterable<SemanticsNode> nodes, {bool held = false}) {
    var controls = 0;
    final families = <_CloudyFamilyTag, int>{};
    for (final n in nodes) {
      final family = n.tags?.whereType<_CloudyFamilyTag>().firstOrNull;
      if (family == null) {
        controls += _count(n, held: held);
      } else {
        families[family] = (families[family] ?? 0) + _count(n, held: held);
      }
    }
    return controls + families.values.where((c) => c > 0).length;
  }

  static int _count(SemanticsNode n, {bool held = false}) {
    final nodes = <SemanticsNode>[];
    n.visitChildren((child) {
      nodes.add(child);
      return true;
    });
    final data = n.getSemanticsData();
    final acts =
        _actions.any(data.hasAction) ||
        (data.flagsCollection.isEnabled != Tristate.none &&
            _hasControlRole(data.flagsCollection));
    final inner = _countAll(nodes, held: held || acts);
    // A merging node (a tooltip's, a menu anchor's) also reports the actions
    // of the nodes under it: it is a control of its own only when none of
    // them is.
    if (n.mergeAllDescendantsIntoThisNode && inner > 0) return inner;
    // A control is one by what it is, not by what it can do now: a disabled
    // or loading one keeps its role and its enabled state but no action, and
    // may gain the action through its own state, which re-runs no count
    // above it. Drawn and native alike; a platform view's node carries no
    // action and no role, so it counts through `unseen`. An
    // enabled state with no control's role (a disabled meter) is no control.
    // A custom action adds to a control around or under it, and is one with
    // neither. An empty map still sets the action's bit, as a one-row
    // reorderable list does.
    final control =
        acts ||
        (!held &&
            inner == 0 &&
            data.hasAction(SemanticsAction.customAction) &&
            (data.customSemanticsActionIds?.isNotEmpty ?? false));
    final repeated =
        _hasControlRole(data.flagsCollection) &&
        nodes.any((child) => _repeats(child, data, n.rect));
    return inner + (control && !repeated ? 1 : 0);
  }

  // Whether [child], holding a counted action, with no role and no action
  // [above] lacks, has a bounding box over [rect], [above]'s: a
  // `GestureDetector` under a `Semantics(onTap:)` builds a second
  // node for one control, already counted in the parent's inner count. A
  // node's `rect` is in its own space, so a scaled child's reads unscaled.
  static bool _repeats(SemanticsNode child, SemanticsData above, Rect rect) {
    final data = child.getSemanticsData();
    if (_hasControlRole(data.flagsCollection) ||
        !_actions.any(data.hasAction) ||
        data.actions & ~above.actions != 0) {
      return false;
    }
    final transform = child.transform;
    final covered =
        (transform == null
                ? child.rect
                : MatrixUtils.transformRect(transform, child.rect))
            .inflate(precisionErrorTolerance);
    return covered.contains(rect.topLeft) && covered.contains(rect.bottomRight);
  }

  /// Whether [flags] name one of a control's roles.
  static bool _hasControlRole(SemanticsFlags flags) =>
      flags.isButton ||
      flags.isLink ||
      flags.isTextField ||
      flags.isSlider ||
      flags.isToggled != Tristate.none ||
      flags.isChecked != CheckedState.none;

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

/// The root layer that makes every [CloudyHitArea] ring real: 48dp on
/// Android, and 44pt on iOS for the small controls. A tap
/// that lands on no control goes to the control whose ring holds it, nearest
/// first; a tap on a control's own box always stays that control's, and a
/// ring never takes a tap that lands on a neighbouring tappable's own pixels
/// (another control's, a platform view's, a tap handler's, or a linked text
/// span's), nor reaches past anything painted over it, as far as the router
/// can tell paint order; a tappable around the control (a card, a list row)
/// stays under the ring. A slider track that handles its own pointer still
/// gives the ring's tap to the control whose ring holds it, a raw Listener
/// surface taking pointer-down stops the ring so the tap reaches nothing,
/// and a span whose recognizer takes no quick tap (a long-press or drag
/// one, or a disabled link) fires nothing. It reads paint order from child
/// order everywhere but a viewport and a main-axis sliver group, so a parent
/// that paints in
/// another order than it holds its children (a `Flow`, Material's input
/// decorator and chip) can let a ring reach past what it paints over. Every
/// pointer but a mouse and a trackpad (a touch, a stylus either end, an
/// unknown tool) taps a control from its ring; a mouse or a trackpad hovers,
/// shows the cursor of and clicks it on its own box alone, and no pointer
/// hovers it from the ring. A `TapRegion` inside the control still reads a
/// mouse click in the ring as inside, though the control does not fire, and
/// a `DragTarget` inside it still takes a mouse drop there.
/// `CloudyThemeBuilder` installs it; an app that builds its theme another way
/// adds it once:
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
  // on), and none is another tappable's own box. A route, a barrier, a label
  // or a box painted over the ring stops it.
  bool _landsUnder(List<HitTestTarget> targets, RenderCloudyHitArea area) {
    // Each ancestor of the area, mapped to its child on the way down to it.
    final towardArea = <RenderObject, RenderObject>{};
    RenderObject node = area;
    for (var up = area.parent; up != null; node = up, up = up.parent) {
      towardArea[up] = node;
    }
    for (final target in targets) {
      // A linked text span with a recognizer is another tappable's own
      // pixels and hits as no render object: its glyphs keep the tap.
      if (target is TextSpan && target.recognizer != null) return false;
      if (target is! RenderObject || towardArea.containsKey(target)) continue;
      var branch = target;
      RenderObject? up = target;
      while (up != null && !towardArea.containsKey(up)) {
        if (_takesOwnTap(up)) return false;
        branch = up;
        up = up.parent;
      }
      if (up == null || !_paintsFirst(up, branch, towardArea[up]!)) {
        return false;
      }
    }
    return true;
  }

  // A box that takes a tap on its own: another control's box, a platform
  // view (every iOS 26+ native control's host), or a tap handler — a
  // detector holding a tap recognizer (a Material control, the package's
  // interactive card and press) or a semantics tap annotation (a native
  // control family's tap action, or any region a Semantics names
  // tappable). A linked text span with a recognizer keeps its own tap too:
  // _landsUnder stops at it first, because a span hits as no render
  // object and this walk would never see it. A drag-only detector (a
  // scrollable) and plain ground take no tap and stay under the ring. A
  // raw Listener takes input on its own too, unless the semantics handler
  // a non-excluded detector builds sits directly above it — that handler
  // already answers for it, and a drag-only detector's answers null.
  //
  // Three surfaces sit outside the rule: a slider track that runs its own
  // recognizers in handleEvent (Material's Slider, RangeSlider,
  // CupertinoSlider) matches no branch here, so a ring tap on it still
  // routes to the control whose ring holds it; a raw Listener surface that
  // takes only pointer-down (a reorderable item's drag starter, a Material
  // Tooltip's label, a static Material Chip, a SelectableText or a
  // SelectionArea beside the control) counts as its own tap, so the ring
  // stops and the tap reaches nothing; and a span whose recognizer takes no
  // quick tap (a long-press or drag one, or a disabled link) takes the
  // ring's yield and fires nothing.
  static bool _takesOwnTap(RenderObject node) {
    if (node is RenderCloudyHitArea ||
        node is PlatformViewRenderBox ||
        node is RenderAndroidView ||
        node is RenderDarwinPlatformView) {
      return true;
    }
    if (node is RenderSemanticsGestureHandler) return node.onTap != null;
    if (node is RenderSemanticsAnnotations) {
      return node.properties.onTap != null;
    }
    if (node is RenderPointerListener &&
        node.onPointerDown != null &&
        node.parent is! RenderSemanticsGestureHandler) {
      return true;
    }
    return false;
  }

  // Whether [first] paints before [second] among [parent]'s children, so
  // [second] sits over it.
  static bool _paintsFirst(
    RenderObject parent,
    RenderObject first,
    RenderObject second,
  ) {
    for (final child in _inPaintOrder(parent)) {
      if (identical(child, first)) return true;
      if (identical(child, second)) return false;
    }
    return false;
  }

  // A viewport and a main-axis sliver group paint in another order than they
  // hold their children; every other parent reads as child order. That is
  // wrong for a `Flow` (its delegate's order) and for Material's slotted
  // boxes (the input decorator, the chip), none with an API to ask.
  static Iterable<RenderObject> _inPaintOrder(RenderObject parent) {
    if (parent is RenderViewportBase) {
      // Protected, yet the only API that lists a viewport's slivers in paint
      // order (reverse by default).
      // ignore: invalid_use_of_protected_member
      return parent.childrenInPaintOrder;
    }
    final children = <RenderObject>[];
    parent.visitChildren(children.add);
    // A main-axis sliver group paints its last sliver first and names that
    // order through no API.
    return parent is RenderSliverMainAxisGroup ? children.reversed : children;
  }

  // A tap on the box's landing point would reach the area itself: nothing
  // covers it there, and no offstage or ignoring ancestor hides it.
  bool _reaches(RenderCloudyHitArea area, Offset position) {
    final toArea = Matrix4.tryInvert(area.getTransformTo(this));
    if (toArea == null) return false;
    final local = MatrixUtils.transformPoint(toArea, position);
    final landing = area._landing(local);
    if (landing == null) return false;
    final edge = MatrixUtils.transformPoint(area.getTransformTo(this), landing);
    final probe = BoxHitTestResult();
    child?.hitTest(probe, position: edge);
    return probe.path.any((entry) => identical(entry.target, area));
  }
}

/// The controls mounted under one family's [RenderCloudyMergedControl] that
/// keep nodes of their own: a native control (an iOS 26+ platform view) and
/// a [CloudyControlFamily]. It notifies when the first arrives and when the
/// last leaves, and on every change to [unseen]. Internal.
final class CloudyNativeChildren extends ChangeNotifier {
  int _count = 0;
  int _unseen = 0;

  /// Whether a native control or a [CloudyControlFamily] sits under the
  /// family.
  bool get any => _count > 0;

  /// The controls among them whose Flutter nodes carry no action and no
  /// control role (Apple's tab bar, whose platform view node is its only
  /// one), each one control to the one-control count.
  int get unseen => _unseen;

  /// One native control or [CloudyControlFamily] mounted under the family;
  /// [unseen] when its nodes
  /// carry no action and no control role.
  void add({bool unseen = false}) {
    final first = _count++ == 0;
    if (unseen) _unseen++;
    if (first || unseen) notifyListeners();
  }

  /// One native control left, [unseen] as it was added.
  void remove({bool unseen = false}) {
    final last = --_count == 0;
    if (unseen) _unseen--;
    if (last || unseen) notifyListeners();
  }
}

/// Counts a control that keeps its own nodes into the families around
/// [context] ([CloudyMergedAdditions]), out of those in [counted] it left;
/// returns the families it now counts in. Its owner recounts in `activate`
/// and leaves through [cloudyUncount] in `deactivate`, with the same
/// [unseen]. Internal.
List<CloudyNativeChildren> cloudyRecount(
  BuildContext context,
  List<CloudyNativeChildren> counted, {
  bool unseen = false,
}) {
  final now =
      CloudyMergedAdditions.of(context)?.natives ??
      const <CloudyNativeChildren>[];
  if (listEquals(now, counted)) return counted;
  for (final family in counted) {
    family.remove(unseen: unseen);
  }
  for (final family in now) {
    family.add(unseen: unseen);
  }
  return now;
}

/// Takes a control out of the families in [counted] ([cloudyRecount]) and
/// returns the empty list it now counts in. Called from `deactivate`, before
/// the frame's semantics pass: `dispose` runs after it, so the frame
/// a control leaves in would still count it. Internal.
List<CloudyNativeChildren> cloudyUncount(
  List<CloudyNativeChildren> counted, {
  bool unseen = false,
}) {
  for (final family in counted) {
    family.remove(unseen: unseen);
  }
  return const [];
}

/// A family of tap targets that is one control (a segmented control's
/// segments, the tabs, the tab bar's items): a [RenderCloudyMergedControl]
/// around it counts the family as one control and leaves each target its
/// own node, as it does a native control's. Internal.
class CloudyControlFamily extends StatefulWidget {
  /// Constructs a [CloudyControlFamily].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyControlFamily({
    required this.child,
    super.key,
    this.unseen = false,
  });

  /// The family's targets.
  final Widget child;

  /// Whether the targets' Flutter nodes carry no action and no control role
  /// (a platform view's node, the view carrying its own accessibility); the
  /// family still counts as one control.
  final bool unseen;

  @override
  State<CloudyControlFamily> createState() => _CloudyControlFamilyState();
}

class _CloudyControlFamilyState extends State<CloudyControlFamily> {
  final _tag = _CloudyFamilyTag();
  List<CloudyNativeChildren> _counted = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _counted = cloudyRecount(context, _counted, unseen: widget.unseen);
  }

  @override
  void activate() {
    super.activate();
    _counted = cloudyRecount(context, _counted, unseen: widget.unseen);
  }

  @override
  void deactivate() {
    _counted = cloudyUncount(_counted, unseen: widget.unseen);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(tagForChildren: _tag, child: widget.child);
}

/// A node carrying the ambient text direction for a row of nodes under it. A
/// screen reader orders sibling nodes by the nearest node carrying a text
/// direction, so a row laid out under a right-to-left `Directionality` inside
/// a left-to-right app reads last to first without one: Tab and the eye read
/// it from the right. Internal.
class CloudyReadingOrder extends StatelessWidget {
  /// Orders the nodes in [child] by the ambient text direction.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyReadingOrder({required this.child, super.key});

  /// The row.
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    textDirection: Directionality.of(context),
    child: child,
  );
}

// One family's tag, on the first nodes under it; never sent to the platform.
final class _CloudyFamilyTag extends SemanticsTag {
  /// Constructs one family's tag.
  // ignore: unnecessary_type_name_in_constructor
  _CloudyFamilyTag() : super('CloudyControlFamily');
}

/// What a family adds to the one control it wraps (a tooltip's message as
/// its hint, a menu anchor's open state), for a native control under it to
/// carry on its own node, and the family's [natives] it counts itself into.
/// Nested families combine, the nearer one's value winning. Internal.
class CloudyMergedAdditions extends StatelessWidget {
  /// Adds [hint] or [expanded] to the control in [child].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMergedAdditions({
    required this.natives,
    required this.child,
    super.key,
    this.hint,
    this.expanded,
  });

  /// The family's count of the controls under it that keep nodes of their
  /// own: native controls and [CloudyControlFamily]s.
  final CloudyNativeChildren natives;

  /// The tooltip's message, read after the control's label.
  final String? hint;

  /// The menu's open state, for its anchor.
  final bool? expanded;

  /// The wrapped control.
  final Widget child;

  /// The additions around [context], or null outside any family that adds.
  static CloudyMergedAdditionsScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyMergedAdditionsScope>();

  @override
  Widget build(BuildContext context) {
    final outer = of(context);
    return CloudyMergedAdditionsScope._(
      hint: hint ?? outer?.hint,
      expanded: expanded ?? outer?.expanded,
      natives: [natives, ...?outer?.natives],
      child: child,
    );
  }
}

/// [CloudyMergedAdditions] as its control reads them. Internal.
class CloudyMergedAdditionsScope extends InheritedWidget {
  /// Constructs the scope.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMergedAdditionsScope._({
    required this.hint,
    required this.expanded,
    required this.natives,
    required super.child,
  });

  /// The nearest tooltip's message.
  final String? hint;

  /// The nearest menu anchor's open state.
  final bool? expanded;

  /// Every enclosing family's count, nearest first.
  final List<CloudyNativeChildren> natives;

  @override
  bool updateShouldNotify(CloudyMergedAdditionsScope oldWidget) =>
      hint != oldWidget.hint ||
      expanded != oldWidget.expanded ||
      !listEquals(natives, oldWidget.natives);
}
