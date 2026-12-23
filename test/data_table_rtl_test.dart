// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable edges under a too-wide wrap: a sortable header holding a
// space at a phone width (the web's `@media (max-width: 720px)` wraps the
// header, so the label wraps inside `.th-sort`), keyboard reach and the scroll
// origin under RTL (Chrome scrolls a focused element into view and starts a
// `dir="rtl"` `.table-wrap` at its right edge, resetting it when the
// direction flips), the failure band kept whole under the scroll-edge fade,
// and the RTL wrap fading its far (left) edge at rest.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _cols = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Status'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
];

const _rows = [
  CloudyTableRow(
    key: 'api-gateway',
    cells: [
      Text('api-gateway'),
      Text('live'),
      Text('us-east-1'),
      Text('12ms'),
      Text('84ms'),
    ],
  ),
];

final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));
Finder _head(int c) => find.byKey(ValueKey(('cloudyTableHead', c)));
Finder _sortIcon(int c) => find.byKey(ValueKey(('cloudyTableSortIcon', c)));
final Finder _scrollable = find.descendant(
  of: _wrap,
  matching: find.byType(Scrollable),
);

Widget _table(
  TextDirection dir, {
  List<CloudyTableColumn> columns = _cols,
  List<CloudyTableRow> rows = _rows,
  Widget? failure,
  double width = 300,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: ColoredBox(
    color: const Color(0xFFFF0000),
    child: Center(
      child: RepaintBoundary(
        key: const ValueKey('boundary'),
        child: SizedBox(
          width: width,
          child: Directionality(
            textDirection: dir,
            child: CloudyDataTable(
              columns: columns,
              rows: rows,
              failure: failure,
              onSortChanged: (_) {},
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The colour the `boundary` repaint boundary paints at a global point.
Future<Color> _pixel(WidgetTester t, Offset global) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('boundary')),
  );
  final origin = boundary.localToGlobal(Offset.zero);
  final w = boundary.size.width.round();
  final bytes = await t.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final x = (global.dx - origin.dx).round();
  final y = (global.dy - origin.dy).round();
  final i = (y * w + x) * 4;
  return Color.fromARGB(
    bytes!.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The fade mask's alpha across the wrap's middle row, at each x (a negative
/// x counts from the right edge): an opaque box under the mask's shader and
/// the cut a rounded fade paints over the box.
Future<List<int>> _maskAlpha(WidgetTester t, List<double> at) async {
  final mask = find.ancestor(of: _wrap, matching: find.byType(ShaderMask));
  final render = t.renderObject<RenderShaderMask>(mask.first);
  final size = render.size;
  final w = size.width.ceil();
  final h = size.height.ceil();
  final cut = switch (render.child) {
    final RenderCustomPaint box => box.foregroundPainter,
    _ => null,
  };
  final bytes = await t.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..saveLayer(Offset.zero & size, Paint())
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF000000));
    cut?.paint(canvas, size);
    canvas
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = render.shaderCallback(Offset.zero & size)
          ..blendMode = render.blendMode,
      )
      ..restore();
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return [
    for (final a in at)
      bytes!.getUint8(((h ~/ 2) * w + (a < 0 ? w + a : a).floor()) * 4 + 3),
  ];
}

void main() {
  for (final window in [720.0, 400.0]) {
    testWidgets('a sortable two-word label in a wrapping header (window '
        '$window) fits its header', (t) async {
      t.view.physicalSize = Size(window, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const columns = [
        CloudyTableColumn(label: 'Service'),
        CloudyTableColumn(label: 'Last deploy', sortKey: 'deploy'),
        CloudyTableColumn(label: 'Region'),
        CloudyTableColumn(label: 'Owner team'),
        CloudyTableColumn(label: 'P99', numeric: true),
      ];
      const rows = [
        CloudyTableRow(
          key: 'api-gateway',
          cells: [
            Text('api-gateway'),
            Text('2026-11-08 21:50'),
            Text('us-east-1'),
            Text('platform'),
            Text('84ms'),
          ],
        ),
      ];
      await t.pumpWidget(
        _table(TextDirection.ltr, columns: columns, rows: rows, width: 360),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final head = t.getRect(_head(1));
      final icon = t.getRect(_sortIcon(1));
      expect(icon.right, lessThanOrEqualTo(head.right));
    });
  }

  testWidgets('Tab to an off-view sort button under RTL scrolls it into view', (
    t,
  ) async {
    await t.pumpWidget(_table(TextDirection.rtl));
    await t.pump();
    bool onLast() {
      final focus = FocusManager.instance.primaryFocus?.context;
      return focus != null &&
          find
              .descendant(of: _head(4), matching: find.byWidget(focus.widget))
              .evaluate()
              .isNotEmpty;
    }

    for (var i = 0; i < 6 && !onLast(); i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
    }
    expect(onLast(), isTrue, reason: 'Tab reaches column 5');
    final focus = FocusManager.instance.primaryFocus!;
    final wrap = t.getRect(_wrap);
    expect(focus.rect.left, greaterThanOrEqualTo(wrap.left));
    expect(focus.rect.right, lessThanOrEqualTo(wrap.right));
  });

  testWidgets('a scrolled LTR table flipped to RTL opens on column 1', (
    t,
  ) async {
    await t.pumpWidget(_table(TextDirection.ltr));
    await t.pump();
    t.state<ScrollableState>(_scrollable).position.jumpTo(100);
    await t.pump();
    await t.pumpWidget(_table(TextDirection.rtl));
    await t.pump();
    final wrap = t.getRect(_wrap);
    final first = t.getRect(_head(0));
    expect(first.right, lessThanOrEqualTo(wrap.right + 0.01));
    expect(first.left, greaterThanOrEqualTo(wrap.left));
  });

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    testWidgets('the failure band keeps its far edge under the fade '
        '(${dir.name})', (t) async {
      final shadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await t.pumpWidget(
          _table(
            dir,
            failure: const CloudyCallout(
              variant: CloudyCalloutVariant.danger,
              body: 'Could not load services.',
            ),
          ),
        );
        await t.pump();
        final seat = t.getRect(
          find.byKey(const ValueKey('cloudyTableFailure')),
        );
        final pos = t.state<ScrollableState>(_scrollable).position;
        // The far edge (left under RTL, right under LTR) has its fade window
        // open at rest and shut at the other end of the scroll; the band
        // reads the same in both.
        final x = dir == TextDirection.rtl ? seat.left + 2 : seat.right - 3;
        final at = Offset(x, seat.center.dy);
        final open = await _pixel(t, at);
        pos.jumpTo(pos.maxScrollExtent);
        await t.pump();
        final shut = await _pixel(t, at);
        expect(open, shut, reason: 'the band pixel at the far edge');
      } finally {
        debugDisableShadows = shadows;
      }
    });
  }

  testWidgets('an RTL wrap at rest fades its far (left) edge, not its start '
      '(right) one', (t) async {
    await t.pumpWidget(_table(TextDirection.rtl));
    await t.pump();
    final a = await _maskAlpha(t, [0, 30, -31, -1]);
    expect(a[0], lessThan(40), reason: 'the far (left) edge fades');
    expect(a[1], greaterThanOrEqualTo(250));
    expect(a[2], greaterThanOrEqualTo(250));
    expect(a[3], greaterThanOrEqualTo(250), reason: 'the start edge does not');
  });
}
