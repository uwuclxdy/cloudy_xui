// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Reads text back the way it is drawn: every grapheme cluster each paragraph
// under a widget paints, where it lands on screen, and the visual lines those
// clusters form. A line break is read off the laid-out paragraphs, never off
// the source string.
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One drawn grapheme cluster: its text and its box in view coordinates.
typedef DrawnCluster = ({String text, Rect rect});

/// Every grapheme cluster the paragraphs at or under [of] draw, in view
/// coordinates. Fails when a cluster draws nothing or its boxes sit on two
/// lines (a cluster split by a line break).
List<DrawnCluster> drawnClusters(WidgetTester tester, Finder of) {
  final out = <DrawnCluster>[];
  // A paragraph widget may be a `RichText` subclass seating its own
  // `RenderParagraph` (a code word's).
  final paragraphs = find.descendant(
    of: of,
    matching: find.byWidgetPredicate((widget) => widget is RichText),
    matchRoot: true,
  );
  for (final element in paragraphs.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
    var start = 0;
    for (final cluster in text.characters) {
      final end = start + cluster.length;
      // What only steers the line breaks of an address draws nothing.
      if (cluster == '\u{FEFF}' || cluster == '\u{2009}') {
        start = end;
        continue;
      }
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      expect(boxes, isNotEmpty, reason: 'cluster $cluster at $start draws');
      expect(
        {for (final box in boxes) box.top},
        hasLength(1),
        reason: 'cluster $cluster at $start sits on one line',
      );
      final local = boxes
          .map((box) => box.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      out.add((
        text: cluster,
        rect: Rect.fromPoints(
          paragraph.localToGlobal(local.topLeft),
          paragraph.localToGlobal(local.bottomRight),
        ),
      ));
      start = end;
    }
  }
  return out;
}

/// The clusters under [of] as drawn lines, top to bottom, each read left to
/// right as the eye reads it, whatever order the source string holds them.
List<String> drawnLines(WidgetTester tester, Finder of) {
  final clusters = drawnClusters(tester, of)
    ..sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
  final lines = <List<DrawnCluster>>[];
  for (final cluster in clusters) {
    final last = lines.isEmpty ? null : lines.last.first;
    if (last != null &&
        (last.rect.center.dy - cluster.rect.center.dy).abs() <
            cluster.rect.height / 2) {
      lines.last.add(cluster);
    } else {
      lines.add([cluster]);
    }
  }
  return [
    for (final line in lines)
      (line..sort((a, b) => a.rect.left.compareTo(b.rect.left)))
          .map((c) => c.text)
          .join(),
  ];
}
