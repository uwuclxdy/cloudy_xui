// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How far under one another the parts of a page stand, by what they are.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'drawn_things.dart';

/// Counts the distances between each part an app places and the next one under
/// it.
class Neighbours {
  /// Tells the package's parts by [makers].
  Neighbours(this.makers);

  /// Tells whose a widget is.
  final Makers makers;

  // By the two kinds, the distance and the page.
  final Map<(String, String), Map<double, Map<String, int>>> _all = {};
  final Expando<bool> _placed = Expando();
  final Set<(String, Object, Object, double)> _counted = {};

  bool _isPlaced(Element at) =>
      _placed[at] ??= makers.of(at) == Maker.package && makers.writtenInApp(at);

  /// Reads the page [name] as it stands now.
  void read(WidgetTester tester, String name) {
    final screen =
        Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    List<(String, String, Rect)> under(Element parent) {
      final parts = <(String, String, Rect)>[];
      void look(Element at) {
        final words = at.widget is RichText && makers.writtenInApp(at);
        final text = switch (at.widget) {
          Text() => makers.writtenInApp(at),
          _ => words,
        };
        if (text || _isPlaced(at)) {
          final box = at.findRenderObject();
          if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
          final rect = Drawn.placeOf(box);
          if (!screen.overlaps(rect)) return;
          final kind = text ? 'text of the app' : Makers.nameOf(at.widget);
          parts.add((kind, '${at.widget.key ?? identityHashCode(at)}', rect));
          if (!text) _count(name, under(at), screen);
          return;
        }
        at.debugVisitOnstageChildren(look);
      }

      parent.debugVisitOnstageChildren(look);
      return parts;
    }

    _count(name, under(tester.binding.rootElement!), screen);
  }

  void _count(String page, List<(String, String, Rect)> parts, Rect screen) {
    for (final (kind, key, rect) in parts) {
      // The first one under it, with nothing between them.
      (String, String, Rect)? next;
      for (final other in parts) {
        if (other.$3.top < rect.bottom - 0.5 || other.$3 == rect) continue;
        if (other.$3.right <= rect.left || other.$3.left >= rect.right) {
          continue;
        }
        if (next == null || other.$3.top < next.$3.top) next = other;
      }
      if (next == null || rect.bottom < 0 || next.$3.top > screen.bottom) {
        continue;
      }
      final far = ((next.$3.top - rect.bottom) * 10).round() / 10;
      // Room that is left over, or that a list has scrolled into, is no
      // distance between the two.
      if (far > 64) continue;
      if (!_counted.add((page, key, next.$2, far))) continue;
      final pages = (_all[(kind, next.$1)] ??= {})[far] ??= {};
      pages[page] = (pages[page] ?? 0) + 1;
    }
  }

  /// The table: a line for each two kinds and distance.
  String table() {
    final lines = [
      '| over | under | px | times | pages |',
      '|---|---|---|---|---|',
    ];
    final pairs = _all.keys.toList()..sort((a, b) => '$a'.compareTo('$b'));
    for (final pair in pairs) {
      final distances = _all[pair]!;
      for (final far in distances.keys.toList()..sort()) {
        final pages = distances[far]!;
        final times = pages.values.fold(0, (all, n) => all + n);
        lines.add(
          '| ${pair.$1} | ${pair.$2} | $far | $times | '
          '${pages.keys.join(', ')} |',
        );
      }
    }
    return lines.join('\n');
  }
}
