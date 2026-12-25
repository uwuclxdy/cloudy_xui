// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The scroll-edge fade: the cue that a scrolling box holds more than it shows,
// worn by the modal body and a long menu. Code, a log and a table show it by
// their outline instead (cut_side.dart), so that nothing lies over their words.
// Public, so an app's own scroller wears it too.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How far the fade reaches in from an edge: 32px.
const double cloudyScrollFadeLength = CloudySpace.s8;

/// Fades [child]'s two edges on [axis], from transparent at the edge, while the
/// scroller inside has more content past that edge: over as many px as it
/// hides there, [cloudyScrollFadeLength] at most, so the fade comes and goes
/// with the scroll. A touch screen draws no scrollbar, so there the fade is
/// the only cue that content continues past an edge. Off at rest: both
/// windows stay closed until that scroller's own metrics open one. The
/// scroller is the nearest one below on [axis]; one nested inside it drives
/// nothing.
///
/// It is the web's `initScrollFade` for a box that scrolls: a modal body, a
/// menu too long for the screen, and an app's own list or log in the same kind
/// of box. Code, a log and a table say by themselves that there is more, and a
/// `CloudyInput` of several lines fades by itself; wrap a scroller of your own:
///
/// ```dart
/// SizedBox(
///   height: 240,
///   child: CloudyScrollFade(
///     axis: Axis.vertical,
///     child: ListView(children: [for (final line in log) Text(line)]),
///   ),
/// )
/// ```
class CloudyScrollFade extends StatefulWidget {
  /// Constructs a [CloudyScrollFade].
  const CloudyScrollFade({
    required this.axis,
    required this.child,
    super.key,
    this.borderRadius,
  });

  /// The axis the scroller inside scrolls on.
  final Axis axis;

  /// The masked box, holding the scroller.
  final Widget child;

  /// The box's corners, for a box that casts its outline outside itself: the
  /// fade then reaches only what lies inside them, so the outline's arcs,
  /// which lie inside the box's rect, keep their full strength as its
  /// straight edges do. Null fades the whole rect.
  final BorderRadius? borderRadius;

  @override
  State<CloudyScrollFade> createState() => _CloudyScrollFadeState();
}

class _CloudyScrollFadeState extends State<CloudyScrollFade> {
  final _Windows _windows = _Windows();

  @override
  void dispose() {
    _windows.dispose();
    super.dispose();
  }

  // ui.js `initScrollFade`'s sync: more behind the scroller's own start edge
  // past 1px of scroll, more behind its end edge while over 1px is still
  // hidden. A reversed scroller (an RTL row, `reverse: true`) starts at the
  // bottom or right edge, so its two reads swap painted edges, departing from
  // ui.js on purpose: the web fades the right edge under RTL whatever the
  // scroll.
  bool _sync(int depth, ScrollMetrics m) {
    if (depth != 0 || m.axis != widget.axis) return false;
    // Less than a pixel hides nothing.
    double hidden(double px) =>
        px > 1 ? math.min(px, cloudyScrollFadeLength) : 0;
    final behindStart = hidden(m.extentBefore);
    final behindEnd = hidden(m.extentAfter);
    final reversed = axisDirectionIsReversed(m.axisDirection);
    _windows.open(
      reversed ? behindEnd : behindStart,
      reversed ? behindStart : behindEnd,
    );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    final radius = widget.borderRadius;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _sync(n.depth, n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _sync(n.depth, n.metrics),
        // A mask, not a painted ramp: it carries no colour, so it is right on
        // the page, a card, a panel and glass alike. It stays in the tree at
        // rest, fully opaque, so opening a window never rebuilds the scroller
        // under it. Its blend reaches only its own rect, so a shadow the box
        // casts outside itself keeps its full strength. A platform view inside
        // it is not masked: the engine has no mask mutator for embedded views.
        child: _Mask(
          windows: _windows,
          shader: (bounds) => radius == null
              ? _ramp(bounds, _windows, vertical: vertical)
              // The layer only holds the box apart from what lies under it,
              // so the cut below takes alpha from the box alone.
              : const LinearGradient(
                  colors: [Color(0xFF000000), Color(0xFF000000)],
                ).createShader(bounds),
          child: radius == null
              ? widget.child
              : CustomPaint(
                  foregroundPainter: _RoundedCut(
                    windows: _windows,
                    borderRadius: radius,
                    vertical: vertical,
                  ),
                  child: widget.child,
                ),
        ),
      ),
    );
  }
}

/// How many px of content lie behind each painted edge, as far as the fade
/// reaches. What wears the fade repaints on a change and builds nothing.
class _Windows extends ChangeNotifier {
  /// Behind the top or left one, and behind the bottom or right one.
  double topLeft = 0;
  double bottomRight = 0;

  void open(double topLeft, double bottomRight) {
    if (topLeft == this.topLeft && bottomRight == this.bottomRight) return;
    this.topLeft = topLeft;
    this.bottomRight = bottomRight;
    notifyListeners();
  }
}

class _Mask extends SingleChildRenderObjectWidget {
  const _Mask({
    required this.windows,
    required this.shader,
    required super.child,
  });

  final _Windows windows;
  final ShaderCallback shader;

  @override
  _RenderMask createRenderObject(BuildContext context) =>
      _RenderMask(windows, shader);

  @override
  void updateRenderObject(BuildContext context, _RenderMask renderObject) =>
      renderObject.shaderCallback = shader;
}

class _RenderMask extends RenderShaderMask {
  _RenderMask(this._windows, ShaderCallback shader)
    : super(shaderCallback: shader, blendMode: BlendMode.dstIn);

  final _Windows _windows;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _windows.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _windows.removeListener(markNeedsPaint);
    super.detach();
  }
}

/// The alpha the fade keeps across [bounds]: transparent at an edge whose
/// window is open, opaque as many px in as the window is long. With [cut], its
/// complement: the alpha the fade takes away, none at all past a closed
/// window's edge, where the gradient clamps to its end colour (a pixel
/// straddling a fractional edge samples past it).
Shader _ramp(
  Rect bounds,
  _Windows windows, {
  required bool vertical,
  bool cut = false,
}) {
  final length = vertical ? bounds.height : bounds.width;
  // A box shorter than both windows open keeps a full-strength band at its
  // centre: each window gives up what would cross into the two centre pixels.
  var start = windows.topLeft;
  var end = windows.bottomRight;
  if (start > 0 && end > 0 && start + end > length) {
    final cap = math.max<double>(0, (length - 2) / 2);
    start = math.min(start, cap);
    end = math.min(end, cap);
  }
  double share(double px) => length > 0 ? math.min(px / length, 1) : 0;
  final opened = share(start);
  // The two ends of the alpha ramp, not a colour choice.
  const clear = Color(0x00000000);
  const solid = Color(0xFF000000);
  return LinearGradient(
    begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
    end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
    colors: cut
        ? [
            if (start > 0) solid else clear,
            clear,
            clear,
            if (end > 0) solid else clear,
          ]
        : const [clear, solid, solid, clear],
    stops: [0, opened, math.max(opened, 1 - share(end)), 1],
  ).createShader(bounds);
}

/// The fade shaped to a rounded box: over the box it paints, the rounded
/// rect takes away the alpha the fade does not keep (`dstOut` with the
/// ramp's complement), each corner's coverage weighing it, so a pixel
/// outside the corners keeps all of its alpha and one inside fades as the
/// straight ramp fades it. Closed windows take away nothing.
class _RoundedCut extends CustomPainter {
  /// Constructs the cut.
  _RoundedCut({
    required this.windows,
    required this.borderRadius,
    required this.vertical,
  }) : super(repaint: windows);

  final _Windows windows;
  final BorderRadius borderRadius;
  final bool vertical;

  // The ramp built for what was painted last: a repaint at the same size and
  // the same windows (a scrolling frame) reuses it.
  (Size, double, double)? _shaderOf;
  Shader? _shader;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final now = (size, windows.topLeft, windows.bottomRight);
    if (_shaderOf != now) {
      _shaderOf = now;
      _shader = _ramp(box, windows, vertical: vertical, cut: true);
    }
    canvas.drawRRect(
      borderRadius.toRRect(box),
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = _shader,
    );
  }

  @override
  bool shouldRepaint(_RoundedCut oldDelegate) =>
      borderRadius != oldDelegate.borderRadius ||
      vertical != oldDelegate.vertical;
}
