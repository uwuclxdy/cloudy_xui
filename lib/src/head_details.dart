// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How a page's head opens downwards into what else it knows: head and details
// are one piece of one tone, from the screen's upper edge to a round lower one.
// That edge travels; what lies above it stands in its last place from the first
// picture on, and comes out of the ground a little before the edge reaches the
// next line, so no letter is ever cut.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

double _ramp(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// The tone of a head and its details with [shown] of them out: the page's own
/// at first, a block's before they are half way. Internal.
Color cloudyHeadGround(CloudyPalette p, double shown) =>
    cloudyOklabLerp(p.bg, p.surface1, _ramp(shown, 0, 0.4), p.declared);

/// The ground of the head itself, under everything it says. Internal.
class CloudyHeadGround extends CustomPainter {
  /// Paints it for as much as [shown] says.
  CloudyHeadGround(this.shown, this.palette) : super(repaint: shown);

  /// How much of the details is out.
  final ValueListenable<double> shown;

  /// The page's colours.
  final CloudyPalette palette;

  // What lies on it answers a finger, not the ground.
  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown.value <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = cloudyHeadGround(palette, shown.value),
    );
  }

  @override
  bool shouldRepaint(CloudyHeadGround oldDelegate) =>
      oldDelegate.shown != shown || oldDelegate.palette != palette;
}

/// The page under open details, dimmed; the head in [head] is not. Internal.
class CloudyHeadDim extends CustomPainter {
  /// Dims with [color] for as much as [shown] says.
  CloudyHeadDim(this.shown, this.color, {required this.head})
    : super(repaint: shown);

  /// How much of the details is out.
  final ValueListenable<double> shown;

  /// The scrim.
  final Color color;

  /// Where the head stands.
  final Rect head;

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final share = shown.value.clamp(0.0, 1.0);
    if (share == 0) return;
    final paint = Paint()..color = color.withValues(alpha: color.a * share);
    canvas.drawRect(
      Rect.fromLTRB(0, head.bottom, size.width, size.height),
      paint,
    );
    // Beside a head that is not as wide as the window.
    if (head.left > 0) {
      canvas.drawRect(Rect.fromLTRB(0, 0, head.left, head.bottom), paint);
    }
    if (head.right < size.width) {
      canvas.drawRect(
        Rect.fromLTRB(head.right, 0, size.width, head.bottom),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(CloudyHeadDim oldDelegate) =>
      oldDelegate.shown != shown ||
      oldDelegate.color != color ||
      oldDelegate.head != head;
}

/// What a head opens into, hung from its lower edge: [child] on the head's own
/// ground, uncovered from above. [still], it fades in where it ends. Internal.
class CloudyHeadDetails extends SingleChildRenderObjectWidget {
  /// Uncovers [child] for as much as [shown] says.
  const CloudyHeadDetails({
    required this.shown,
    required this.palette,
    required this.still,
    required super.child,
    super.key,
  });

  /// How much of it is out.
  final ValueListenable<double> shown;

  /// The page's colours.
  final CloudyPalette palette;

  /// Whether nothing may travel.
  final bool still;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDetails(shown, palette, still: still);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderDetails)
        .._palette = palette
        .._still = still
        ..markNeedsPaint();
}

class _RenderDetails extends RenderShiftedBox {
  _RenderDetails(this._shown, this._palette, {required this._still})
    : super(null);

  final ValueListenable<double> _shown;
  CloudyPalette _palette;
  bool _still;

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _shown.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _shown.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
      parentUsesSize: true,
    );
  }

  // How far down the lower edge is.
  double get _down =>
      child!.size.height * (_still ? 1 : math.max(0, _shown.value));

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _fade.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shown.value <= 0) return;
    if (!_still) {
      _fade.layer = null;
      return _paintDown(context, offset);
    }
    _fade.layer = context.pushOpacity(
      offset,
      (_ramp(_shown.value, 0, 0.45) * 255).round(),
      _paintDown,
      oldLayer: _fade.layer,
    );
  }

  // How far over the edge a line begins to come out of the ground.
  static const double _soft = 44;

  void _paintDown(PaintingContext context, Offset offset) {
    final down = _down;
    final ground = cloudyHeadGround(_palette, _shown.value);
    // A pixel under the head, so no gap shows where the two meet.
    final piece = Rect.fromLTRB(0, -1, size.width, down);
    final round = Radius.circular(math.min(CloudyRadii.dock, down));
    final outline = RRect.fromRectAndCorners(
      piece,
      bottomLeft: round,
      bottomRight: round,
    );
    context.canvas.drawRRect(outline.shift(offset), Paint()..color = ground);
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      piece,
      outline,
      (context, offset) {
        context.paintChild(child!, offset);
        if (_still) {
          // The ground is there before its words, or they would be read through
          // those of the page.
          final cover = 1 - _ramp(_shown.value, 0.4, 1);
          if (cover == 0) return;
          return context.canvas.drawRect(
            piece.shift(offset),
            Paint()..color = ground.withValues(alpha: cover),
          );
        }
        // The softer the more there is still to come; none once all of it is
        // out.
        final soft = _soft * _ramp(1 - _shown.value, 0, 0.25);
        if (soft <= 0) return;
        final edge = Rect.fromLTRB(
          0,
          down - soft * 1.5,
          size.width,
          down,
        ).shift(offset);
        context.canvas.drawRect(
          edge,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [ground.withValues(alpha: 0), ground, ground],
              stops: const [0, 0.7, 1],
            ).createShader(edge),
        );
      },
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      position.dy <= _down && child!.hitTest(result, position: position);
}
