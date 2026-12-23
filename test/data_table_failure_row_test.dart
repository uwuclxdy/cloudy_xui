// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A failed CloudyDataTable reads as one card: the failure seats as a body row
// under the header, the way the web's `tr.table-empty td` (padding 0) hosts a
// `.callout-danger`, inside the wrap's one rounded outline. A callout seated
// there wears no outline and no corner of its own: the wrap already wears the
// line, and the row runs edge to edge. The empty slot is the same cell. The
// row look is set on the failure's arrival frame and holds, so the swap stays
// the one cut it was.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

// The page behind the table: no surface or text tier comes near it.
const Color _red = Color(0xFFFF0000);

const List<CloudyTableColumn> _columns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Region'),
];

const List<CloudyTableRow> _rows = [
  CloudyTableRow(key: 'a', cells: [Text('api-gateway'), Text('us-east-1')]),
];

const CloudyCallout _danger = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  title: "Couldn't load services",
  body: 'The metrics API timed out after 30 seconds.',
);

final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));
final Finder _seat = find.byKey(const ValueKey('cloudyTableFailure'));
final Finder _emptySlot = find.byKey(const ValueKey('cloudyTableEmpty'));
final Finder _head = find.byKey(const ValueKey(('cloudyTableHead', 0)));
final Finder _calloutBody = find.byKey(const ValueKey('cloudyCalloutBody'));

Widget _app(Widget table, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness)
          .copyWith(platform: TargetPlatform.macOS),
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: _boundary,
          child: ColoredBox(
            color: _red,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(width: 400, child: table),
            ),
          ),
        ),
      ),
    );

/// The painted RGBA of the boundary, which sits at the view's origin.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, Offset at) {
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The sRGB channel distance between two colours, 0..255.
int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce((m, v) => v > m ? v : m);
}

BoxDecoration _decoration(WidgetTester tester, Finder callout) =>
    tester
            .widget<Container>(
              find.descendant(of: callout, matching: _calloutBody).first,
            )
            .decoration!
        as BoxDecoration;

/// The callout under [slot] fills its row: no line, no corner, and its ground
/// painted into each top corner of the row, where a rounded callout leaves
/// the wrap's surface showing.
Future<void> _expectFillsRow(
  WidgetTester tester,
  Finder slot,
  CloudyPalette p, {
  required Color ground,
}) async {
  final deco = _decoration(tester, slot);
  expect(deco.boxShadow, isNull, reason: 'the wrap wears the one line');
  expect(
    deco.borderRadius ?? BorderRadius.zero,
    BorderRadius.zero,
    reason: 'the row runs edge to edge',
  );
  expect(deco.color, ground);
  final row = tester.getRect(slot);
  final (px, w) = await _pixels(tester);
  expect(
    _distance(ground, p.surface1),
    greaterThan(2),
    reason: "the row's ground reads apart from the wrap's surface",
  );
  for (final corner in [
    Offset(row.left + 1, row.top + 1),
    Offset(row.right - 2, row.top + 1),
  ]) {
    expect(
      _distance(_at(px, w, corner), ground),
      lessThanOrEqualTo(1),
      reason: "the row's ground at $corner",
    );
  }
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets('a failed table seats a danger callout as one borderless '
        'row under the header, inside the wrap, ${brightness.name}', (
      tester,
    ) async {
      final shadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(
          _app(
            const CloudyDataTable(
              columns: _columns,
              rows: _rows,
              failure: _danger,
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final wrap = tester.getRect(_wrap);
        final head = tester.getRect(_head);
        final seat = tester.getRect(_seat);
        expect(seat.top, closeTo(head.bottom, 0.01), reason: 'under the head');
        expect(seat.left, closeTo(wrap.left, 0.01), reason: 'full width');
        expect(seat.right, closeTo(wrap.right, 0.01), reason: 'full width');
        expect(
          wrap.height,
          closeTo(head.height + seat.height, 0.01),
          reason: "the table's height includes the row",
        );
        // The danger ground: 6 percent of danger in surface1, as the callout
        // paints it outside a table.
        final tint = CloudyMix.tint(p.danger, 0.06, p.surface1, p);
        expect(_distance(tint, p.surface1), greaterThan(2));
        expect(_distance(tint, p.danger), greaterThan(100));
        await _expectFillsRow(tester, _seat, p, ground: tint);
        // The wrap's one line runs round the row: under its middle, and on
        // the bottom corners' arcs, which clip the row.
        final (px, w) = await _pixels(tester);
        expect(
          _distance(
            _at(px, w, Offset(seat.center.dx, wrap.bottom + 0.4)),
            p.cardLine.color,
          ),
          lessThanOrEqualTo(1),
          reason: 'the card line under the row',
        );
        expect(
          _distance(_at(px, w, Offset(wrap.left, wrap.bottom - 1)), tint),
          greaterThan(2),
          reason: "the wrap's corner clips the row's bottom-left",
        );
      } finally {
        debugDisableShadows = shadows;
      }
    });
  }

  testWidgets('a bare callout as the failure sinks to well and fills the row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyDataTable(
          columns: _columns,
          rows: _rows,
          failure: CloudyCallout(body: "Couldn't load services"),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _expectFillsRow(tester, _seat, cloudyMocha, ground: cloudyMocha.well);
  });

  testWidgets("a callout in the empty slot fills the table's row too", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyDataTable(
          columns: _columns,
          rows: [],
          empty: CloudyCallout(
            variant: CloudyCalloutVariant.warning,
            body: 'No service matches that name.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final head = tester.getRect(_head);
    final slot = tester.getRect(_emptySlot);
    expect(slot.top, closeTo(head.bottom, 0.01));
    await _expectFillsRow(
      tester,
      _emptySlot,
      cloudyMocha,
      ground: CloudyMix.tint(
        cloudyMocha.warning,
        0.06,
        cloudyMocha.surface1,
        cloudyMocha,
      ),
    );
  });

  testWidgets("a callout inside the failure callout's actions keeps its own "
      'corner', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyDataTable(
          columns: _columns,
          rows: _rows,
          failure: CloudyCallout(
            variant: CloudyCalloutVariant.danger,
            body: "Couldn't load services",
            actions: [
              CloudyCallout(key: ValueKey('inner'), body: 'Retrying soon.'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inner = _decoration(tester, find.byKey(const ValueKey('inner')));
    expect(inner.borderRadius, CloudyRadii.allR2);
    // Still inside the wrap's line: the in-card look.
    expect(inner.boxShadow, isNull);
    expect(inner.color, cloudyMocha.well);
  });

  for (final (name, table, slot) in [
    (
      'failure',
      const CloudyDataTable(
        columns: _columns,
        rows: _rows,
        failure: Padding(
          key: ValueKey('padded'),
          padding: EdgeInsets.all(8),
          child: CloudyCallout(body: "Couldn't load services"),
        ),
        failureLabel: "Couldn't load services",
      ),
      _seat,
    ),
    (
      'empty slot',
      const CloudyDataTable(
        columns: _columns,
        rows: [],
        empty: Padding(
          key: ValueKey('padded'),
          padding: EdgeInsets.all(8),
          child: CloudyCallout(body: 'No service matches that name.'),
        ),
      ),
      _emptySlot,
    ),
  ]) {
    testWidgets('a callout a wrapper holds as the $name keeps its own corner', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table));
      await tester.pumpAndSettle();
      final seat = tester.getRect(slot);
      final callout = find.descendant(
        of: find.byKey(const ValueKey('padded')),
        matching: find.byType(CloudyCallout),
      );
      final deco = _decoration(tester, callout);
      // Inset inside the wrap's own card line: the callout keeps its
      // corner, and the row's cell does not take its surface.
      expect(deco.borderRadius, CloudyRadii.allR2);
      expect(deco.boxShadow, isNull);
      final body = tester.getRect(
        find.descendant(of: callout, matching: _calloutBody),
      );
      expect(body.left, closeTo(seat.left + 8, 0.01));
      expect(body.right, closeTo(seat.right - 8, 0.01));
    });
  }

  testWidgets("the failure's arrival frame already holds the row's look", (
    tester,
  ) async {
    Widget table({required bool failed}) => _app(
      CloudyDataTable(
        columns: _columns,
        rows: _rows,
        failure: failed ? _danger : null,
      ),
    );
    await tester.pumpWidget(table(failed: false));
    await tester.pumpAndSettle();
    final before = tester.getRect(_wrap);
    await tester.pumpWidget(table(failed: true));
    final arrival = (
      wrap: tester.getRect(_wrap),
      seat: tester.getRect(_seat),
      deco: _decoration(tester, _seat),
    );
    expect(arrival.wrap.height, greaterThan(before.height));
    expect(arrival.deco.boxShadow, isNull);
    expect(arrival.deco.borderRadius ?? BorderRadius.zero, BorderRadius.zero);
    for (var ms = 0; ms < 600; ms += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getRect(_wrap), arrival.wrap, reason: '$ms ms on');
      expect(tester.getRect(_seat), arrival.seat, reason: '$ms ms on');
      expect(_decoration(tester, _seat), arrival.deco, reason: '$ms ms on');
    }
  });
}
