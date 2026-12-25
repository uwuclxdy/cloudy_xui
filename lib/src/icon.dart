// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyIcon: the icon family (components.css "---- Icons ----",
// references/icons.md). One widget draws any glyph of the set, which
// tool/generate_icons.dart ports into icons.dart from the web icons.svg and,
// for what the web lacks, the package's own tool/own_icons.svg, on the web's
// size ladder. The colour is the ambient IconTheme's, the Flutter
// form of the web's `currentColor`: every holder in this package (the button,
// the input, the callout) already states its glyph colour and box
// through an IconTheme, the way the web holder sets `color`, and Material's
// own holders do the same. The stroke scales with the box, as the web's does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The glyph data's small const classes take plain positional constructors.
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';

part 'icons.dart';

/// The web's icon size ladder (`.icon` and its three rungs). A holder that
/// sizes its glyph box (a button label, a tile) keeps its own size, the way
/// the web's descendant rules outrank the rung.
enum CloudyIconSize {
  /// `.icon-sm`, 14px: beside 14px text, in a button label.
  sm(14),

  /// `.icon-ctl`, 15px: the glyph that is the control.
  ctl(15),

  /// `.icon`, 16px: standalone, and the tile glyph.
  base(16),

  /// `.icon-lg`, 20px: a feature mark, standing alone.
  lg(20);

  CloudyIconSize(this.px);

  /// The box edge in logical pixels.
  final double px;
}

/// One widget for the icon family: a sprite glyph in a square box.
///
/// ```dart
/// CloudyIcon(CloudyIcons.plus, size: CloudyIconSize.lg)
/// ```
///
/// The glyph paints in the ambient [IconTheme] colour (its opacity applied),
/// never a colour of its own. Its box is [size], else the ambient
/// [IconTheme] size. It is decorative and adds no semantics node: an icon
/// beside a label says nothing twice, and an icon that is a control's only
/// content takes its name from the control (`CloudyButton.semanticLabel`).
class CloudyIcon extends StatelessWidget {
  /// Constructs a [CloudyIcon].
  const CloudyIcon(this.icon, {super.key, this.size});

  /// Which sprite glyph this draws.
  final CloudyIcons icon;

  /// The ladder rung. Null takes the ambient [IconTheme] size.
  final CloudyIconSize? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final px = size?.px ?? theme.size ?? CloudyIconSize.base.px;
    var color = theme.color!;
    final opacity = theme.opacity ?? 1;
    if (opacity != 1) color = color.withValues(alpha: color.a * opacity);
    // The glyph box answers a real baseline: an ancestor's proxy (an Opacity,
    // a Semantics) asserts when its child answers none, as a baseline row and a
    // dry pass ask.
    return SizedBox.square(
      dimension: px,
      child: _IconBaseline(
        child: CustomPaint(painter: _IconPainter(icon, color)),
      ),
    );
  }
}

/// Answers the glyph box's bottom edge as the icon's baseline. A square glyph
/// box is its own em box, and the icon font's em is all ascent (measured
/// 2026-11-23: MaterialIcons ascent 512 of 512, descent 0), so its bottom edge
/// is where the SDK `Icon` puts its glyph on the baseline.
class _IconBaseline extends SingleChildRenderObjectWidget {
  const _IconBaseline({required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderIconBaseline();
}

class _RenderIconBaseline extends RenderProxyBox {
  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) => size.height;

  @override
  double computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => getDryLayout(constraints).height;
}

/// The glyph's elements as paths in viewBox units, in sprite order. Each is
/// stroked on its own, as the browser strokes each element.
List<Path> cloudyIconPaths(CloudyIcons glyph) => _paths.putIfAbsent(
  glyph,
  () => [for (final e in glyph._elements) e._trace()],
);

final _paths = <CloudyIcons, List<Path>>{};

/// The sprite's stroke width scaled into a [px] box: 1.5 of a 16 viewBox.
double cloudyIconStrokeWidth(double px) => _strokeWidth * px / _viewBox;

class _IconPainter extends CustomPainter {
  const _IconPainter(this.glyph, this.color);

  final CloudyIcons glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final scale = side / _viewBox;
    final matrix = Matrix4.identity()
      ..translateByDouble(
        (size.width - side) / 2,
        (size.height - side) / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyIconStrokeWidth(side)
      ..strokeCap = _strokeCap
      ..strokeJoin = _strokeJoin
      ..color = color;
    for (final path in cloudyIconPaths(glyph)) {
      canvas.drawPath(path.transform(matrix.storage), stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _IconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

sealed class _Element {
  const _Element();

  Path _trace();
}

/// A `<circle>`.
class _Circle extends _Element {
  const _Circle(this.cx, this.cy, this.r);

  final double cx;
  final double cy;
  final double r;

  @override
  Path _trace() =>
      Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
}

/// A `<path>`: its commands as the sprite spells them.
class _Path extends _Element {
  const _Path(this.commands);

  final List<_Cmd> commands;

  // SVG 1.1 path semantics: a lower-case command is relative to the current
  // point, H and V keep the other axis, and a closepath returns the current
  // point to the subpath's start. The arc is Skia's own SVG arc.
  @override
  Path _trace() {
    final path = Path();
    var x = 0.0;
    var y = 0.0;
    var startX = 0.0;
    var startY = 0.0;
    for (final c in commands) {
      final a = c.args;
      final relative = c.letter.toLowerCase() == c.letter;
      final ox = relative ? x : 0.0;
      final oy = relative ? y : 0.0;
      switch (c.letter.toUpperCase()) {
        case 'M':
          x = ox + a[0];
          y = oy + a[1];
          startX = x;
          startY = y;
          path.moveTo(x, y);
        case 'L':
          x = ox + a[0];
          y = oy + a[1];
          path.lineTo(x, y);
        case 'H':
          x = ox + a[0];
          path.lineTo(x, y);
        case 'V':
          y = oy + a[0];
          path.lineTo(x, y);
        case 'A':
          x = ox + a[5];
          y = oy + a[6];
          path.arcToPoint(
            Offset(x, y),
            radius: Radius.elliptical(a[0], a[1]),
            rotation: a[2],
            largeArc: a[3] != 0,
            clockwise: a[4] != 0,
          );
        case 'Z':
          path.close();
          x = startX;
          y = startY;
        default:
          throw StateError('icons.dart: unknown path command ${c.letter}');
      }
    }
    return path;
  }
}

/// One path command and its arguments.
class _Cmd {
  const _Cmd(this.letter, this.args);

  final String letter;
  final List<double> args;
}
