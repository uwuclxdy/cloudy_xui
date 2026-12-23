// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// WCAG 2.x contrast, stated from the spec (sRGB linearisation, relative
// luminance, (L1 + 0.05) / (L2 + 0.05)), never through Color.computeLuminance,
// and every text the panel paints read off its painted ground: the fills
// between the text and the panel composited outermost first onto [ground].
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _channel(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

/// The WCAG contrast ratio of two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// One text the panel paints: its words, its colour and the ratio against
/// the ground it sits on.
typedef PaintedText = ({String text, Color color, Color ground, double ratio});

/// Every text under [root], each against [ground] with the fills of its own
/// ancestors up to [root] laid on it (an ancestor [Opacity] scales the
/// text's own alpha). [skip] drops a fill colour (the glass tint, already in
/// [ground]).
List<PaintedText> paintedTexts(
  WidgetTester tester,
  Finder root,
  Color ground, {
  Set<Color> skip = const {},
}) {
  final rootElement = tester.element(root);
  final out = <PaintedText>[];
  for (final element
      in find
          .descendant(
            of: root,
            matching: find.byWidgetPredicate((widget) => widget is RichText),
          )
          .evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final span = paragraph.text;
    final words = span.toPlainText();
    final colour = span.style?.color;
    if (colour == null || words.trim().isEmpty) continue;
    final fills = <Color>[];
    var alpha = 1.0;
    element.visitAncestorElements((ancestor) {
      if (ancestor == rootElement) return false;
      final widget = ancestor.widget;
      Color? fill;
      if (widget is ColoredBox) fill = widget.color;
      if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
        fill = (widget.decoration as BoxDecoration).color;
      }
      if (widget is Opacity) alpha *= widget.opacity;
      if (fill != null && fill.a > 0 && !skip.contains(fill)) fills.add(fill);
      return true;
    });
    var under = ground;
    for (final fill in fills.reversed) {
      under = Color.alphaBlend(fill, under);
    }
    final painted = Color.alphaBlend(
      colour.withValues(alpha: colour.a * alpha),
      under,
    );
    out.add((
      text: words,
      color: painted,
      ground: under,
      ratio: contrastRatio(painted, under),
    ));
  }
  return out;
}
