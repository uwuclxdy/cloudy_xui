// CloudyBarItem: one item of the top bar (cloudy's ruling, docs/decisions.md
// 2026-10-11, "Data items"): the bars take data, not widgets, so iOS 26+ can
// hand them to Apple's own UIKit bars and every other platform builds the
// package's controls from the same data. Also the glyph images the native
// bars take: each sprite glyph rendered once to a template PNG.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/icon.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One item of a `CloudyTopBar`: an action or the CTA.
@immutable
class CloudyBarItem {
  /// Constructs a [CloudyBarItem].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarItem({required this.label, this.icon, this.onPressed});

  /// The item's name: shown when the item has no [icon], its accessible name
  /// when it has one.
  final String label;

  /// The glyph the item shows in place of its [label].
  final CloudyIcons? icon;

  /// Invoked on a tap, Enter, or Space. Null disables the item.
  final VoidCallback? onPressed;
}

/// The glyph box the native bars draw: `.icon-lg`, the ladder's 20px rung.
const double _glyphPoints = 20;

/// The scale the glyph images carry (UIKit reads them at 3x).
const double _glyphScale = 3;

final Map<CloudyIcons, Uint8List> _glyphs = {};
final Map<CloudyIcons, Future<Uint8List>> _pending = {};

/// [icon]'s template image, once [cloudyBarGlyphs] has rendered it.
Uint8List? cloudyBarGlyph(CloudyIcons icon) => _glyphs[icon];

/// Renders every glyph of [icons] not rendered yet: a black stroke on clear,
/// 20pt at 3x, the sprite's own stroke scaled to the box.
Future<void> cloudyBarGlyphs(Iterable<CloudyIcons> icons) =>
    Future.wait([for (final icon in icons) _render(icon)]);

Future<Uint8List> _render(CloudyIcons icon) {
  final done = _glyphs[icon];
  if (done != null) return SynchronousFuture(done);
  return _pending[icon] ??= () async {
    const px = _glyphPoints * _glyphScale;
    final recorder = ui.PictureRecorder();
    const scale = px / 16;
    final canvas = Canvas(recorder)..scale(scale, scale);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyIconStrokeWidth(px) / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF000000);
    for (final path in cloudyIconPaths(icon)) {
      canvas.drawPath(path, paint);
    }
    final image = await recorder.endRecording().toImage(px.toInt(), px.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final png = bytes!.buffer.asUint8List();
    _glyphs[icon] = png;
    unawaited(_pending.remove(icon));
    return png;
  }();
}
