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
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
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

CloudyTabs _tabRow({int selected = 0}) => CloudyTabs(
  tabs: [for (final t in _tabs) CloudyTab(t)],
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

  testWidgets('the tabs ink sits under the first tab, at the right edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _rtl(
        CloudyTabs(
          tabs: const [CloudyTab('Overview'), CloudyTab('Activity')],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
      ),
    );
    final ink = tester.getRect(find.byKey(const ValueKey('cloudyTabsInk')));
    final body = tester.getRect(find.byKey(const ValueKey('cloudyTabBody0')));
    expect(ink.left, moreOrLessEquals(body.left));
    expect(ink.right, moreOrLessEquals(body.right));
    expect(body.right, moreOrLessEquals(800));
  });

  testWidgets('the segmented pill sits under the first segment, at the '
      "track's right", (tester) async {
    await tester.pumpWidget(
      _rtl(
        CloudySegmented(
          segments: _segments,
          selectedIndex: 0,
          onSelected: (_) {},
        ),
      ),
    );
    final track = tester.getRect(
      find.byKey(const ValueKey('cloudySegmentedTrack')),
    );
    final pill = tester.getRect(
      find.byKey(const ValueKey('cloudySegmentedInk')),
    );
    // `.tabs-boxed-wrap { padding: 3px }`.
    expect(pill.right, moreOrLessEquals(track.right - 3));
    expect(
      pill.center.dx,
      moreOrLessEquals(tester.getCenter(find.text('Day')).dx),
    );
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

  testWidgets('a sortable numeric header keeps the button at the right, its '
      'glyph on the edge', (tester) async {
    await tester.pumpWidget(
      _rtl(
        SizedBox(
          width: 600,
          child: CloudyDataTable(
            columns: const [
              CloudyTableColumn(label: 'Service'),
              CloudyTableColumn(label: 'P50', numeric: true, sortKey: 'p50'),
            ],
            rows: const [
              CloudyTableRow(
                key: 'a',
                cells: [Text('api-gateway'), Text('12ms')],
              ),
            ],
            onSortChanged: (_) {},
          ),
        ),
      ),
    );
    final head = tester.getRect(
      find.byKey(const ValueKey(('cloudyTableHead', 1))),
    );
    final glyph = tester.getRect(
      find.byKey(const ValueKey(('cloudyTableSortIcon', 1))),
    );
    final label = tester.getRect(find.text('P50'));
    // `.table-wrap thead th { padding: 10px 16px }`, the 6px `.th-sort` gap.
    expect(head.right - glyph.right, moreOrLessEquals(16));
    expect(glyph.left - label.right, moreOrLessEquals(6));
  });

  // A one-letter label leaves the coarse 44px button wider than its content:
  // `.th-sort` has no width floor, so Chrome keeps the content on the cell's
  // right edge in both directions.
  for (final direction in TextDirection.values) {
    testWidgets('a short sortable numeric header on a touch platform packs '
        'to the right under ${direction.name}', (tester) async {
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
      final glyph = tester.getRect(
        find.byKey(const ValueKey(('cloudyTableSortIcon', 1))),
      );
      final label = tester.getRect(find.text('N'));
      if (direction == TextDirection.rtl) {
        expect(head.right - glyph.right, moreOrLessEquals(16));
        expect(glyph.left - label.right, moreOrLessEquals(6));
      } else {
        expect(head.right - label.right, moreOrLessEquals(16));
        expect(label.left - glyph.right, moreOrLessEquals(6));
      }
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
      await tester.pumpWidget(app(_tabRow(), platform: TargetPlatform.macOS));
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
  testWidgets('a direction flip mid-slide lands the segmented pill at once', (
    tester,
  ) async {
    Widget at(int selected, TextDirection direction) =>
        _rtl(_segmented(selected: selected), direction: direction);
    await tester.pumpWidget(at(0, TextDirection.ltr));
    await tester.pumpWidget(at(2, TextDirection.ltr));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpWidget(at(2, TextDirection.rtl));
    final pill = find.byKey(const ValueKey('cloudySegmentedInk'));
    final flipped = tester.getRect(pill);
    await tester.pumpAndSettle();
    expect(flipped, rectMoreOrLessEquals(tester.getRect(pill)));
  });

  testWidgets('a direction flip mid-slide lands the tabs ink at once', (
    tester,
  ) async {
    Widget at(int selected, TextDirection direction) =>
        _rtl(_tabRow(selected: selected), direction: direction);
    await tester.pumpWidget(at(0, TextDirection.ltr));
    await tester.pumpWidget(at(2, TextDirection.ltr));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpWidget(at(2, TextDirection.rtl));
    final ink = find.byKey(const ValueKey('cloudyTabsInk'));
    final flipped = tester.getRect(ink);
    await tester.pumpAndSettle();
    expect(flipped, rectMoreOrLessEquals(tester.getRect(ink)));
  });
}
