// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The scroll-edge fade (components.css "---- Scroll-edge fade ----", ui.js
// `initScrollFade`): the cue that a scrolling box holds more than it shows,
// worn by the modal body, the pagination strip and the nav rail's list as
// ui.js wears it, and past its selector by the log view, the code block's pre
// and the table wrap, which ui.js leaves to its drawn scrollbar: that bar
// shows only on a scroll or a pointer's move, so on a touch screen at rest
// the fade is the only cue. Public, so an app's own scroller wears it too.
import 'dart:math' as math;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The scroll-edge fade's length on [platform]: 32 on a phone (Android and
/// iOS), 24 on every other platform. A web build takes its browser's platform.
double cloudyScrollFadeLength(TargetPlatform platform) =>
    platform == TargetPlatform.android || platform == TargetPlatform.iOS
    ? CloudySpace.s8
    : CloudySpace.s6;

/// Fades [child]'s two edges on [axis], each over 32 px on Android and iOS
/// and 24 px on every other platform, from transparent at the edge, while
/// the scroller inside has more content past that edge. Phones draw no
/// scrollbar, so on a phone the fade is the only cue that content continues
/// past an edge and gets the longer window. A web build takes its browser's
/// platform: 32 in a phone's browser, 24 in a desktop's. Off at rest: both
/// windows stay closed until that scroller's own metrics open one. The
/// scroller is the nearest one below on [axis]; one nested inside it drives
/// nothing.
///
/// It is the web's `initScrollFade` for a box that scrolls: a modal body, a
/// table wrap, a code block's lines, a pagination strip, a nav list, and an
/// app's own list or log in the same kind of bounded box. The package's
/// families wear it already, the multiline `CloudyInput` composer included;
/// wrap a scroller of your own:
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
  // ignore: unnecessary_type_name_in_constructor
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
  // Which painted edge has more behind it: the top or left one, and the
  // bottom or right one.
  bool _moreTopLeft = false;
  bool _moreBottomRight = false;

  // ui.js `initScrollFade`'s sync: more behind the scroller's own start edge
  // past 1px of scroll, more behind its end edge while over 1px is still
  // hidden. A reversed scroller (an RTL row, `reverse: true`) starts at the
  // bottom or right edge, so its two reads swap painted edges, departing from
  // ui.js on purpose: the web fades the right edge under RTL whatever the
  // scroll.
  bool _sync(int depth, ScrollMetrics m) {
    if (depth != 0 || m.axis != widget.axis) return false;
    final behindStart = m.pixels > 1;
    final behindEnd = m.extentAfter > 1;
    final reversed = axisDirectionIsReversed(m.axisDirection);
    final topLeft = reversed ? behindEnd : behindStart;
    final bottomRight = reversed ? behindStart : behindEnd;
    if (topLeft != _moreTopLeft || bottomRight != _moreBottomRight) {
      setState(() {
        _moreTopLeft = topLeft;
        _moreBottomRight = bottomRight;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    final fade = cloudyScrollFadeLength(Theme.of(context).platform);
    // A closed window is a zero-length ramp: the web's `--fade-start: 0px`.
    final topLeft = _moreTopLeft ? fade : 0.0;
    final bottomRight = _moreBottomRight ? fade : 0.0;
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
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => radius == null
              ? _ramp(bounds, topLeft, bottomRight, vertical: vertical)
              // The layer only holds the box apart from what lies under it,
              // so the cut below takes alpha from the box alone.
              : const LinearGradient(
                  colors: [Color(0xFF000000), Color(0xFF000000)],
                ).createShader(bounds),
          child: radius == null
              ? widget.child
              : CustomPaint(
                  foregroundPainter: _RoundedCut(
                    borderRadius: radius,
                    topLeft: topLeft,
                    bottomRight: bottomRight,
                    vertical: vertical,
                  ),
                  child: widget.child,
                ),
        ),
      ),
    );
  }
}

/// The alpha the fade keeps across [bounds]: transparent at an edge whose
/// window is open, opaque [topLeft] or [bottomRight] px in. With [cut], its
/// complement: the alpha the fade takes away, none at all past a closed
/// window's edge, where the gradient clamps to its end colour (a pixel
/// straddling a fractional edge samples past it).
Shader _ramp(
  Rect bounds,
  double topLeft,
  double bottomRight, {
  required bool vertical,
  bool cut = false,
}) {
  final length = vertical ? bounds.height : bounds.width;
  // A box shorter than both windows open keeps a full-strength band at its
  // centre: each window gives up what would cross into the two centre pixels.
  var start = topLeft;
  var end = bottomRight;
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
  // ignore: unnecessary_type_name_in_constructor
  _RoundedCut({
    required this.borderRadius,
    required this.topLeft,
    required this.bottomRight,
    required this.vertical,
  });

  final BorderRadius borderRadius;
  final double topLeft;
  final double bottomRight;
  final bool vertical;

  // The ramp built for the size painted last: a repaint at the same size
  // (a scrolling frame) reuses it.
  Size? _shaderSize;
  Shader? _shader;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    if (_shaderSize != size) {
      _shaderSize = size;
      _shader = _ramp(box, topLeft, bottomRight, vertical: vertical, cut: true);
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
      topLeft != oldDelegate.topLeft ||
      bottomRight != oldDelegate.bottomRight ||
      vertical != oldDelegate.vertical;
}
