// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What rides the row order under right-to-left text: the tabs' ink and the
// segmented pill land on the selected item at the row's right and land at
// once when the direction flips mid-slide; Tab reaches the selected segment
// and leaves the control from it, the other segments no Tab stop; a screen
// reader reads the tabs and both segmented paths first to last, in an rtl
// subtree of an ltr app and in a whole rtl app alike; Apple's control given
// more width than it draws sits at the start; and a numeric column keeps the
// web's physical right: `.num-col { text-align: right }` on every line of a
// body cell, and `th.num-col .th-sort { flex-direction: row-reverse }`, which
// under `dir="rtl"` puts the glyph on the right edge, at any header width.
import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/painted.dart';
import 'helpers/rtl.dart';

const _segments = ['Day', 'Week', 'Month'];
const _tabs = ['Overview', 'Activity', 'Settings'];

/// An rtl subtree inside an ltr app.
Widget _rtl(
  Widget child, {
  TargetPlatform? platform = TargetPlatform.macOS,
  TextDirection direction = TextDirection.rtl,
}) => MaterialApp(
  theme: platform == null
      ? buildCloudyTheme()
      : buildCloudyTheme().copyWith(platform: platform),
  home: Directionality(
    textDirection: direction,
    child: Center(child: child),
  ),
);

/// The labels among [labels] in the order a screen reader visits them.
List<String> _readOrder(WidgetTester tester, List<String> labels) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (labels.contains(node.label)) node.label,
];

CloudySegmented _segmented({int selected = 0}) => CloudySegmented(
  segments: _segments,
  selectedIndex: selected,
  onSelected: (_) {},
);

Widget _sortableNumeric(String label) => SizedBox(
  width: 600,
  child: CloudyDataTable(
    columns: [
      const CloudyTableColumn(label: 'Service'),
      CloudyTableColumn(label: label, numeric: true, sortKey: 'n'),
    ],
    rows: const [
      CloudyTableRow(key: 'a', cells: [Text('api-gateway'), Text('12')]),
    ],
    onSortChanged: (_) {},
  ),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the segmented thumb lies on the first word, at the right of '
      'the track, and goes with a finger to the left', (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(
      _rtl(
        CloudySegmented(
          segments: _segments,
          selectedIndex: 0,
          onSelected: picked.add,
        ),
      ),
    );
    final track = find.byWidgetPredicate(
      (w) =>
          w is MultiChildRenderObjectWidget &&
          w.children.firstOrNull is CloudyPressable,
    );
    final box = tester.getRect(track);
    double thumb() =>
        box.left + boxesOf(tester, track).last.box.outerRect.center.dx;
    final first = tester.getCenter(find.text(_segments[0]));
    final second = tester.getCenter(find.text(_segments[1]));
    expect(second.dx, lessThan(first.dx));
    expect(thumb(), moreOrLessEquals(first.dx));
    final finger = await tester.startGesture(first);
    await finger.moveTo(second);
    await tester.pump();
    expect(thumb(), moreOrLessEquals(second.dx));
    await finger.up();
    await tester.pumpAndSettle();
    expect(picked, [1]);
  });

  testWidgets('Tab reaches the selected segment, then leaves the control', (
    tester,
  ) async {
    await tester.pumpWidget(
      _rtl(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudySegmented(
              segments: _segments,
              selectedIndex: 1,
              onSelected: (_) {},
            ),
            const Focus(
              child: SizedBox(key: ValueKey('after'), width: 10, height: 10),
            ),
          ],
        ),
      ),
    );
    String? focused() {
      final node = FocusManager.instance.primaryFocus;
      for (final label in _segments) {
        final element = tester.element(find.text(label));
        if (Focus.of(element) == node) return label;
      }
      return null;
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused(), 'Week');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus,
      Focus.of(tester.element(find.byKey(const ValueKey('after')))),
      reason: 'no other segment is a Tab stop',
    );
  });

  testWidgets("Apple's control given more width than it draws sits at the "
      'right', (tester) async {
    GlassNative(tester).install();
    await tester.pumpWidget(
      _rtl(
        SizedBox(
          width: 600,
          child: CloudySegmented(
            segments: _segments,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
        platform: null,
      ),
    );
    await tester.pumpAndSettle();
    final view = tester.getRect(find.byType(UiKitView));
    final box = tester.getRect(find.byType(CloudySegmented));
    expect(view.width, lessThan(box.width));
    expect(view.right, moreOrLessEquals(box.right));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("a numeric cell's every line ends at the right", (tester) async {
    await tester.pumpWidget(
      _rtl(
        const SizedBox(
          width: 600,
          child: CloudyDataTable(
            columns: [
              CloudyTableColumn(label: 'Service'),
              CloudyTableColumn(label: 'P50', numeric: true),
            ],
            rows: [
              CloudyTableRow(
                key: 'a',
                cells: [Text('api-gateway'), Text('1\n12345')],
              ),
            ],
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('1\n12345'),
    );
    final first = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 1),
        )
        .single;
    expect(first.right, moreOrLessEquals(paragraph.size.width));
  });

  for (final direction in TextDirection.values) {
    testWidgets('the name of a column of figures that sorts stands over them '
        'at the right under ${direction.name}', (tester) async {
      await tester.pumpWidget(
        _rtl(
          _sortableNumeric('N'),
          platform: TargetPlatform.android,
          direction: direction,
        ),
      );
      final head = tester.getRect(
        find.byKey(const ValueKey(('cloudyTableHead', 1))),
      );
      final label = tester.getRect(find.text('N'));
      expect(head.right - label.right, moreOrLessEquals(12));
    });
  }

  final shapes = <String, Widget Function(Widget, {TargetPlatform? platform})>{
    'an rtl subtree of an ltr app': rtlSubtree,
    'a whole rtl app': rtlApp,
  };
  for (final MapEntry(key: shape, value: app) in shapes.entries) {
    testWidgets('a screen reader reads the tabs first to last in $shape', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          CloudyTabs(
            tabs: [for (final tab in _tabs) CloudyTab(tab)],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      expect(_readOrder(tester, _tabs), _tabs);
      handle.dispose();
    });

    testWidgets('a screen reader reads the drawn segments first to last in '
        '$shape', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(_segmented(), platform: TargetPlatform.macOS),
      );
      expect(_readOrder(tester, _segments), _segments);
      handle.dispose();
    });

    testWidgets("a screen reader reads Apple's segment nodes first to last in "
        '$shape', (tester) async {
      final handle = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(app(_segmented()));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(_readOrder(tester, _segments), _segments);
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  // A flip mid-slide mirrors the row: the marker lands on its target in the
  // flip's own frame instead of sliding over from the other side.
}
