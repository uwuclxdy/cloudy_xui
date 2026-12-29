// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable's cell nodes sit on their cells: each header and body
// cell's semantics node covers the cell it reads, in a selectable table too,
// where the 40px select column comes first, so a reader's highlight and touch
// land where the cell is drawn.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

Widget _app({required bool selectable}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 600,
      child: CloudyDataTable(
        columns: const [
          CloudyTableColumn(label: 'Service'),
          CloudyTableColumn(label: 'Region'),
        ],
        rows: const [
          CloudyTableRow(key: 'a', cells: [Text('alpha'), Text('us')]),
        ],
        onSelectionChanged: selectable ? (_) {} : null,
      ),
    ),
  ),
);

/// The node whose label (merged as a platform reads it) is [label].
SemanticsNode _nodeLabelled(WidgetTester tester, String label) {
  var root = tester.getSemantics(find.byType(CloudyDataTable));
  while (root.parent != null) {
    root = root.parent!;
  }
  SemanticsNode? hit;
  void walk(SemanticsNode n) {
    if (n.getSemanticsData().label == label) hit ??= n;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(root);
  return hit!;
}

void main() {
  for (final selectable in [false, true]) {
    testWidgets('each cell node covers its text, selectable $selectable', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(selectable: selectable));
      Finder head(int c) => find.descendant(
        of: find.byKey(ValueKey(('cloudyTableHead', c))),
        matching: find.byType(Text),
      );
      final drawnBy = {
        'Service': head(0),
        'Region': head(1),
        'alpha': find.text('alpha'),
        'us': find.text('us'),
      };
      for (final MapEntry(key: text, value: finder) in drawnBy.entries) {
        final node = semanticsRectInView(tester, _nodeLabelled(tester, text));
        final drawn = tester.getRect(finder);
        expect(
          node.contains(drawn.center),
          isTrue,
          reason: '$text: node $node, drawn $drawn',
        );
      }
      handle.dispose();
    });
  }
}
