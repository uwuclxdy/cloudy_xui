// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyZoomImage: the image zoom (components.css
// "---- Image zoom on hover ----"). A clipped box whose image leans in 2
// percent on a fine pointer's hover over --dur-far (on Android on the
// default spring), the clip holding the overflow.
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the image zoom. Wrap the image; a fine pointer's hover leans
/// it in 2 percent.
class CloudyZoomImage extends StatefulWidget {
  /// Constructs a [CloudyZoomImage].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyZoomImage({required this.child, super.key});

  /// The image (or any box) that leans in on hover.
  final Widget child;

  @override
  State<CloudyZoomImage> createState() => _CloudyZoomImageState();
}

class _CloudyZoomImageState extends State<CloudyZoomImage> {
  bool _hovered = false;

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = cloudyReduceMotion(context);
    final lean = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.far,
      CloudyMotion.standard,
    );
    return ClipRect(
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: TweenAnimationBuilderPreserved<double>(
          tween: Tween<double>(end: _hovered ? 1.02 : 1.0),
          duration: reduce ? Duration.zero : lean.duration,
          curve: reduce ? Curves.linear : lean.move,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}
