// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The capsule content riding Apple's interactive press swell. On iOS 26+
// an interactive glass pane takes the touch natively and its glass swells; the
// host re-injects the touch into Flutter under [cloudyGlassPointerDevice], and
// while one is down the pane's Flutter tint and content scale with the glass.
// Internal: every interactive `CloudyGlassPane` wraps its tint and content in
// it.
//
// The model, measured on the iOS 27.0 simulator (dark, over white): a held
// press grows a capsule by about the same length whatever its size. The 44pt
// back capsule's rim spans 133px at rest and 181px held (+16pt, a 60 fps
// recordVideo), the 244pt tab capsule 244pt and 258.7pt wide, 57.7pt and
// 61pt tall (+14.7pt, one mid-press frame), both scaling uniformly. Off the
// video, the rise overshoots and settles in about 0.25 s, the release
// undershoots and settles in about 0.54 s.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// How much longer a held press makes a capsule's long side.
const double cloudyGlassSwellGrowth = 15;

/// The swell's rise, overshooting as Apple's does.
const Duration _rise = Duration(milliseconds: 250);

/// The swell's settle on release, undershooting as Apple's does.
const Duration _settle = Duration(milliseconds: 540);

/// Scales [child] with the glass under it while a touch the native glass owns
/// is down: by (long + [cloudyGlassSwellGrowth]) / long, its own long side.
/// Off when not [enabled], off iOS, and under reduced motion.
class CloudyGlassSwell extends StatefulWidget {
  /// Constructs a [CloudyGlassSwell].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassSwell({
    required this.enabled,
    required this.child,
    super.key,
  });

  /// Whether the pane under it is interactive glass.
  final bool enabled;

  /// The pane's content.
  final Widget child;

  @override
  State<CloudyGlassSwell> createState() => _CloudyGlassSwellState();
}

class _CloudyGlassSwellState extends State<CloudyGlassSwell> {
  final Set<int> _down = {};
  double _scale = 1;

  bool get _live =>
      widget.enabled && defaultTargetPlatform == TargetPlatform.iOS;

  void _onDown(PointerDownEvent event) {
    if (!_live || event.device != cloudyGlassPointerDevice) return;
    final long = (context.size ?? Size.zero).longestSide;
    setState(() {
      _down.add(event.pointer);
      if (long > 0) _scale = (long + cloudyGlassSwellGrowth) / long;
    });
  }

  // A held pointer's hit path keeps this Listener after the pane leaves the
  // tree, so its up or cancel can land on a disposed state.
  void _onEnd(PointerEvent event) {
    if (_down.remove(event.pointer) && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _live && _down.isNotEmpty;
    final reduce = cloudyReduceMotion(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onDown,
      onPointerUp: _onEnd,
      onPointerCancel: _onEnd,
      child: TweenAnimationBuilderPreserved<double>(
        tween: Tween(end: pressed && !reduce ? _scale : 1),
        duration: pressed ? _rise : _settle,
        curve: pressed ? Curves.easeOutBack : cloudyPressCurve,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: widget.child,
      ),
    );
  }
}
