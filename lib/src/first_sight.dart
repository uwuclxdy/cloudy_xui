// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The moment a part of a page is seen for the first time, for what draws
// itself once: whatever brought it on screen, a scroll, a layout, a tab, a
// route. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How many frames an armed [CloudyFirstSight] has looked at the screen, for
/// the test that pins what it costs.
@visibleForTesting
int debugCloudyFirstSightLooks = 0;

/// Calls [onSeen] once a person can see [child]: its middle stands in the upper
/// nine tenths of the screen, or some of it stands on screen and no list can
/// bring it up any further.
///
/// Only an [armed] one looks, in each frame that puts it on the screen; one in
/// a tab that is not shown, or far down in a list, costs nothing.
class CloudyFirstSight extends StatelessWidget {
  /// Watches for [child].
  const CloudyFirstSight({
    required this.armed,
    required this.onSeen,
    required this.child,
    super.key,
  });

  /// Whether anybody waits for it.
  final bool armed;

  /// Runs after the frame in which it is seen, and after each one that follows
  /// while it is still [armed].
  final VoidCallback onSeen;

  /// What is seen.
  final Widget child;

  // Within a pixel of the end that lifts it, in every list that goes up and
  // down. The positions are read now: a list may have another one since.
  static bool _stuck(BuildContext context) {
    for (
      var list = context.findAncestorStateOfType<ScrollableState>();
      list != null;
      list = list.context.findAncestorStateOfType<ScrollableState>()
    ) {
      final at = list.position;
      if (!at.hasContentDimensions || !at.hasPixels) continue;
      final ended = switch (list.axisDirection) {
        AxisDirection.down => at.pixels >= at.maxScrollExtent - 1,
        AxisDirection.up => at.pixels <= at.minScrollExtent + 1,
        AxisDirection.left || AxisDirection.right => true,
      };
      if (!ended) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => _Sight(
    // A clock that stands still could not run what waits for this.
    armed: armed && TickerMode.valuesOf(context).enabled,
    view: View.of(context),
    onLook: ({required well}) {
      if (!context.mounted) return;
      if (well || _stuck(context)) onSeen();
    },
    child: child,
  );
}

typedef _OnLook = void Function({required bool well});

class _Sight extends SingleChildRenderObjectWidget {
  const _Sight({
    required this.armed,
    required this.view,
    required this.onLook,
    required super.child,
  });

  final bool armed;
  final ui.FlutterView view;
  final _OnLook onLook;

  @override
  _RenderSight createRenderObject(BuildContext context) => _RenderSight(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSight renderObject) =>
      renderObject.take(this);
}

class _RenderSight extends RenderProxyBox {
  _RenderSight(this._sight);

  _Sight _sight;

  void take(_Sight sight) {
    final turned = sight.armed != _sight.armed;
    _sight = sight;
    (layer as _SightLayer?)?.sight = sight;
    if (!turned) return;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  // Compositing makes every clip above it a layer, where it can be read.
  @override
  bool get alwaysNeedsCompositing => _sight.armed;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_sight.armed) {
      layer = null;
      return super.paint(context, offset);
    }
    final looks = (layer as _SightLayer?) ?? _SightLayer()
      ..box = offset & size
      ..sight = _sight;
    layer = looks;
    context.pushLayer(looks, super.paint, offset);
  }
}

class _SightLayer extends ContainerLayer {
  Rect box = Rect.zero;
  _Sight? sight;
  bool _told = false;

  // Added anew in every frame, so that it notices whatever moves it.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    super.addToScene(builder);
    assert(() {
      debugCloudyFirstSightLooks++;
      return true;
    }(), 'counts in debug builds only');
    final sight = this.sight;
    if (_told || sight == null) return;
    final screen = Offset.zero & sight.view.physicalSize;
    if (!_shows(box, screen)) return;
    final well = _shows(
      Rect.fromLTRB(box.left, box.center.dy, box.right, box.bottom),
      Rect.fromLTWH(0, 0, screen.width, screen.height * 0.9),
    );
    _told = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _told = false;
      sight.onLook(well: well);
    });
  }

  // Whether any of [part] is left inside [screen], in the pixels of the
  // screen, after every clip and every move above it.
  bool _shows(Rect part, Rect screen) {
    var left = part;
    Layer below = this;
    for (var above = parent; above != null; above = above.parent) {
      final clip = switch (above) {
        ClipRectLayer(:final clipRect) => clipRect,
        ClipRRectLayer(:final clipRRect) => clipRRect?.outerRect,
        ClipRSuperellipseLayer(:final clipRSuperellipse) =>
          clipRSuperellipse?.outerRect,
        ClipPathLayer(:final clipPath) => clipPath?.getBounds(),
        _ => null,
      };
      if (clip != null) left = left.intersect(clip);
      if (left.isEmpty) return false;
      final way = Matrix4.identity();
      above.applyTransform(below, way);
      left = MatrixUtils.transformRect(way, left);
      below = above;
    }
    return !left.intersect(screen).isEmpty;
  }
}
