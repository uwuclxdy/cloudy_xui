// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySky: light that falls on a page from over its head. It is wider than
// any phone and goes out so slowly that it has no edge, neither at its sides
// nor under it: a page is brighter where it begins, and nobody sees a shape. It
// goes up at a quarter of the speed the page is scrolled at; under reduced
// motion it goes with the page.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The light on a page's ground, painted behind the page's scrollable:
/// brightest behind its head, gone before the first rows are over.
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
          light: cloudySkyLight(p),
          drift: !cloudyReduceMotion(context),
          onShared: _reportShared,
        ),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// The light where it is strongest, in the middle of the page's upper edge:
/// words still read on it. Internal.
Color cloudySkyLight(CloudyPalette p) =>
    CloudyMix.tint(CloudyMix.tint(p.accent, 0.14, p.skyPeak, p), 0.8, p.bg, p);

class _SkyPainter extends CustomPainter {
  /// Constructs the painter; it repaints whenever [controller] notifies.
  // ignore: unnecessary_type_name_in_constructor
  _SkyPainter({
    required this.controller,
    required this.light,
    required this.drift,
    required this.onShared,
  }) : super(repaint: controller);

  /// How far down the light reaches. A block further down has the page's own
  /// ground round it.
  static const double _height = 220;

  /// How fast it goes, beside the page.
  static const double _speed = 0.25;

  /// How far it reaches to each side, as a share of the page's width: at the
  /// page's own edges there is some of it left.
  static const double _wide = 1.4;

  /// How much of the light is left on its way out: less and less is taken off,
  /// so there is no place where it ends.
  static final List<double> _stops = [for (var i = 0; i <= 12; i++) i / 12];

  final ScrollController controller;
  final Color light;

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
    // A page pulled down past its top takes no light with it.
    final top = drift ? -_speed * math.max(0, offset) : -offset;
    if (top <= -_height || size.width <= 0) return;
    final centre = Offset(size.width / 2, top);
    // A circle as wide as the light is high, stretched across the page.
    final stretch = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(_wide * size.width / _height, 1, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
    // What is gone over the upper edge leaves the page there, and is not
    // drawn over what stands above it.
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, _height).intersect(Offset.zero & size),
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          _height,
          [
            for (final out in _stops)
              light.withValues(alpha: light.a * (1 - out) * (1 - out)),
          ],
          _stops,
          TileMode.clamp,
          stretch.storage,
        ),
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.controller != controller || old.light != light || old.drift != drift;
}
