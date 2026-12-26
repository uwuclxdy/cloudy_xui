// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The one fade: a child drawn as far as a number says, with no build and no
// layout. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How far one of two things that share a place shows when it stands at [at],
/// 0 to 1, and the other at the rest: they hardly overlap, as two texts drawn
/// over each other read as neither.
double cloudyInTurn(double at) => ((at - 0.4) / 0.6).clamp(0.0, 1.0);

/// How large something is that comes out of its middle, once it is [at] 0 to 1
/// of its way.
double cloudyGrown(double at) => 0.6 + 0.4 * at;

/// Shows [child] as far as [shows] says, read anew whenever [on] tells of a
/// change; only by painting. Half shown it is a layer of its own, which a clip
/// above it knows of.
class CloudyFade extends SingleChildRenderObjectWidget {
  /// Fades [child].
  const CloudyFade({
    required this.on,
    required this.shows,
    required super.child,
    super.key,
    this.scale,
    this.there,
    this.said = false,
  });

  /// Tells when to look again; null while nothing changes.
  final Listenable? on;

  /// How much of it shows, 0 to 1.
  final double Function() shows;

  /// How large it is round its middle; its own size when null.
  final double Function()? scale;

  /// Whether a finger and a screen reader find it; null for always.
  final bool Function()? there;

  /// Whether a screen reader finds it all the same.
  final bool said;

  @override
  RenderCloudyFade createRenderObject(BuildContext context) =>
      RenderCloudyFade()..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyFade renderObject,
  ) => renderObject.take(this);
}

/// The box behind [CloudyFade]. Internal.
class RenderCloudyFade extends RenderProxyBox {
  Listenable? _on;
  double Function() _shows = _whole;
  double Function() _scale = _whole;
  bool Function()? _there;
  double _seen = 1;
  double _size = 1;
  bool _told = true;
  bool _said = false;

  static double _whole() => 1;

  /// How much of the child shows.
  double get opacity => _seen;

  /// Reads what [fade] says from now on.
  void take(CloudyFade fade) {
    _shows = fade.shows;
    _scale = fade.scale ?? _whole;
    _there = fade.there;
    _said = fade.said;
    if (!identical(fade.on, _on)) {
      if (attached) {
        _on?.removeListener(_look);
        fade.on?.addListener(_look);
      }
      _on = fade.on;
    }
    _look();
  }

  void _look() {
    final told = _there?.call() ?? true;
    if (told != _told) {
      _told = told;
      markNeedsSemanticsUpdate();
    }
    final seen = _shows().clamp(0.0, 1.0);
    final size = _scale();
    if (seen == _seen && size == _size) return;
    final layered = alwaysNeedsCompositing;
    _seen = seen;
    _size = size;
    if (layered != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _seen > 0 && _seen < 1;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _on?.addListener(_look);
    _look();
  }

  @override
  void detach() {
    _on?.removeListener(_look);
    super.detach();
  }

  @override
  bool paintsChild(RenderBox child) => _seen > 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_size != 1) transform.multiply(_sized);
  }

  Matrix4 get _sized {
    final centre = size.center(Offset.zero);
    return Matrix4.translationValues(centre.dx, centre.dy, 0)
      ..scaleByDouble(_size, _size, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();
  final LayerHandle<TransformLayer> _sizing = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _fade.layer = null;
    _sizing.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _fade.layer = _seen == 0 || _seen == 1
        ? null
        : context.pushOpacity(
            offset,
            (_seen * 255).round(),
            _paintSized,
            oldLayer: _fade.layer,
          );
    if (_seen == 1) _paintSized(context, offset);
  }

  void _paintSized(PaintingContext context, Offset offset) {
    if (_size == 1) {
      _sizing.layer = null;
      super.paint(context, offset);
      return;
    }
    _sizing.layer = context.pushTransform(
      needsCompositing,
      offset,
      _sized,
      super.paint,
      oldLayer: _sizing.layer,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _told && super.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_told || _said) super.visitChildrenForSemantics(visitor);
  }
}

/// Keeps [child]'s place and lets it come and go there: gone, it takes no
/// finger and says nothing to a screen reader.
class CloudyPresence extends StatefulWidget {
  /// Shows [child] while [here].
  const CloudyPresence({
    required this.here,
    required this.child,
    super.key,
    this.grows = false,
    this.said = false,
  });

  /// Whether it is there.
  final bool here;

  /// Whether it also changes its size, as what a `CloudySwap` grows does.
  final bool grows;

  /// Whether a screen reader finds it all the while.
  final bool said;

  /// What comes and goes.
  final Widget child;

  @override
  State<CloudyPresence> createState() => _CloudyPresenceState();
}

class _CloudyPresenceState extends State<CloudyPresence>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _shown = CloudyGlide(
    vsync: this,
    value: widget.here ? 1 : 0,
  );

  @override
  void didUpdateWidget(CloudyPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.here != widget.here) {
      _shown.go(context, widget.here ? 1 : 0, moves: false);
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyFade(
    on: _shown,
    shows: () => _shown.value,
    // Unseen it has its full size: a screen reader draws a frame round it.
    scale: !widget.grows || cloudyReduceMotion(context)
        ? null
        : () => _shown.value == 0 ? 1 : cloudyGrown(_shown.value),
    there: () => _shown.goal == 1,
    said: widget.said,
    child: widget.child,
  );
}
