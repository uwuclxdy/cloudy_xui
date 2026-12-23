// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySky: the one light above the page (tokens.css `body::after`, the block
// opening "The sky:"; stacking slot -2). A radial ground 780px tall: a 62% x
// 100% ellipse hung from the top centre, skyPeak at 0%, skyMid at 42%, bg at
// its own edge, so the box draws no seam where it ends. It drifts up at a
// quarter of the scroll speed (`translateY(-780px)` over
// `animation-range: 0 3120px`) and is gone once the page has scrolled 3120px.
// The web runs that drift only under `prefers-reduced-motion: no-preference`;
// otherwise the sky stays `position: absolute` and scrolls with the page.
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The page's ground light, painted behind the page's scrollable.
///
/// ```dart
/// Scaffold(
///   body: CloudySky(
///     controller: scroll,
///     child: ListView(controller: scroll, children: page),
///   ),
/// )
/// ```
///
/// [controller] is the page scrollable's own controller: the sky's offset is a
/// function of that scrollable's offset alone, read when the sky paints, so it
/// moves only when the page scrolls. The page's own content paints over it; a
/// page keeps its ground transparent where the sky should show.
///
/// The sky reports one [FlutterError] the first time its [controller] has
/// more than one scrollable attached, again each time it is handed another
/// controller, and
/// follows the first scrollable attached.
class CloudySky extends StatefulWidget {
  /// Constructs a [CloudySky].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySky({required this.controller, required this.child, super.key});

  /// The controller of the vertical scrollable [child] holds, attached to that
  /// one scrollable.
  final ScrollController controller;

  /// The page, painted over the sky.
  final Widget child;

  @override
  State<CloudySky> createState() => _CloudySkyState();
}

class _CloudySkyState extends State<CloudySky> {
  bool _reported = false;

  @override
  void didUpdateWidget(covariant CloudySky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _reported = false;
  }

  void _reportShared(int positions) {
    if (_reported) return;
    _reported = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'CloudySky controller attached to $positions scrollables.\n'
          "The sky's offset follows one scrollable: give the page's "
          'scrollable its own ScrollController and pass that one to '
          'CloudySky. Until then the sky follows the first scrollable '
          'attached.',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while painting a CloudySky'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SkyPainter(
          controller: widget.controller,
          peak: p.skyPeak,
          mid: p.skyMid,
          ground: p.bg,
          drift: !cloudyReduceMotion(context),
          onShared: _reportShared,
        ),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  /// Constructs the painter; it repaints whenever [controller] notifies.
  // ignore: unnecessary_type_name_in_constructor
  _SkyPainter({
    required this.controller,
    required this.peak,
    required this.mid,
    required this.ground,
    required this.drift,
    required this.onShared,
  }) : super(repaint: controller);

  /// The `body::after` box height.
  static const double _height = 780;

  /// The drift speed against the scroll.
  static const double _speed = 0.25;

  /// The `animation-range` end: the scroll at which the sky has left.
  static const double _range = _height / _speed;

  /// The ellipse's horizontal radius, as a share of the box width.
  static const double _widthShare = 0.62;

  final ScrollController controller;
  final Color peak;
  final Color mid;
  final Color ground;

  /// Whether the sky drifts at [_speed]; off, it scrolls with the page.
  final bool drift;

  /// Told how many scrollables share [controller] when more than one does.
  final ValueChanged<int> onShared;

  double get _offset {
    final positions = controller.positions;
    if (positions.isEmpty) return 0;
    // `controller.position` throws while two scrollables share it.
    if (positions.length > 1) onShared(positions.length);
    final position = positions.first;
    return position.hasPixels ? position.pixels : 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final offset = _offset;
    final top = drift ? -_speed * offset.clamp(0, _range) : -offset;
    if (top <= -_height || size.width <= 0) return;
    final centre = Offset(size.width / 2, top);
    // A circle of the vertical radius, stretched across to the horizontal one
    // about the centre: the CSS `ellipse 62% 100%`.
    final stretch = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(_widthShare * size.width / _height, 1, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
    // The drifted part leaves through the box's own top edge, as the web's
    // leaves through the viewport's.
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, _height).intersect(Offset.zero & size),
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          _height,
          [peak, mid, ground],
          const [0, 0.42, 1],
          TileMode.clamp,
          stretch.storage,
        ),
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.controller != controller ||
      old.peak != peak ||
      old.mid != mid ||
      old.ground != ground ||
      old.drift != drift;
}
