// The scroll-edge fade (components.css "---- Scroll-edge fade ----", ui.js
// `initScrollFade`): the cue that a scrolling box holds more than it shows,
// worn by the log view, the modal body and the table wrap. Internal.
import 'dart:math' as math;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Fades [child]'s two edges on [axis], each over --space-6 from transparent
/// at the edge, while the scroller inside has more content past that edge.
/// Off at rest: both windows stay closed until that scroller's own metrics
/// open one. The scroller is the nearest one below on [axis]; one nested
/// inside it drives nothing.
class CloudyScrollFade extends StatefulWidget {
  /// Constructs a [CloudyScrollFade].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyScrollFade({required this.axis, required this.child, super.key});

  /// The axis the scroller inside scrolls on.
  final Axis axis;

  /// The masked box, holding the scroller.
  final Widget child;

  @override
  State<CloudyScrollFade> createState() => _CloudyScrollFadeState();
}

class _CloudyScrollFadeState extends State<CloudyScrollFade> {
  bool _moreStart = false;
  bool _moreEnd = false;

  // ui.js `initScrollFade`'s sync: more above or left past 1px of scroll,
  // more below or right while over 1px is still hidden.
  bool _sync(int depth, ScrollMetrics m) {
    if (depth != 0 || m.axis != widget.axis) return false;
    final start = m.pixels > 1;
    final end = m.extentAfter > 1;
    if (start != _moreStart || end != _moreEnd) {
      setState(() {
        _moreStart = start;
        _moreEnd = end;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    // A closed window is a zero-length ramp: the web's `--fade-start: 0px`.
    final start = _moreStart ? CloudySpace.s6 : 0.0;
    final end = _moreEnd ? CloudySpace.s6 : 0.0;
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
          shaderCallback: (bounds) {
            final length = vertical ? bounds.height : bounds.width;
            // A box shorter than both windows holds the web's stop order: a
            // later stop never sits before an earlier one.
            double share(double px) =>
                length > 0 ? math.min(px / length, 1) : 0;
            final opened = share(start);
            return LinearGradient(
              begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
              end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
              // The two ends of the mask's alpha ramp, not a colour choice.
              colors: const [
                Color(0x00000000),
                Color(0xFF000000),
                Color(0xFF000000),
                Color(0x00000000),
              ],
              stops: [0, opened, math.max(opened, 1 - share(end)), 1],
            ).createShader(bounds);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
