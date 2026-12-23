// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A table's dead select-all reads dead: over a failed or loading table it
// paints its unchecked live box at half opacity over the header's ground,
// both brightnesses, while a live row's box stays fully painted and a row
// whose select is unavailable dims the same way. The disabled box is read
// against the same table's live box in the same cell, composited at half over
// the ground it sits on, so the pixels are compared wherever the cell lays
// them.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

// The page behind the table: no surface or text tier comes near it.
const Color _red = Color(0xFFFF0000);

const List<CloudyTableColumn> _columns = [CloudyTableColumn(label: 'Service')];

final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));
final Finder _head = find.byKey(const ValueKey(('cloudyTableHead', -1)));
final Finder _box = find.byKey(const ValueKey('cloudyCheckboxBox'));

Finder _rowBox(Object key) => find.descendant(
  of: find.byKey(ValueKey(('cloudyTableCell', key, -1))),
  matching: _box,
);

Widget _app(Widget table, Brightness brightness) => MaterialApp(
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
          child: SizedBox(width: 600, child: table),
        ),
      ),
    ),
  ),
);

Widget _table({
  required String key,
  Widget? failure,
  bool loading = false,
  bool selectable = true,
}) => CloudyDataTable(
  key: ValueKey(key),
  columns: _columns,
  rows: const [
    CloudyTableRow(
      key: 'live',
      selectLabel: 'Select live',
      cells: [Text('api-gateway')],
    ),
    CloudyTableRow(
      key: 'dead',
      selectLabel: 'Select dead',
      selectable: false,
      cells: [Text('indexer')],
    ),
  ],
  failure: failure,
  loading: loading,
  loadingRows: loading ? 2 : 3,
  onSelectionChanged: selectable ? (_) {} : null,
);

/// The painted RGBA of the scene, which sits at the view's origin.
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

/// Every pixel of the box at [dead] in [bytes] painted from the box at
/// [live] in [liveBytes] composited at half over [ground].
List<String> _halfOfLive(
  ByteData liveBytes,
  int liveWidth,
  Rect live,
  ByteData bytes,
  int width,
  Rect dead,
  Color ground,
) {
  final mismatches = <String>[];
  for (var x = 0; x < live.width.ceil(); x++) {
    for (var y = 0; y < live.height.ceil(); y++) {
      final from = Offset(live.left + x, live.top + y);
      final to = Offset(dead.left + x, dead.top + y);
      final want = Color.alphaBlend(
        _at(liveBytes, liveWidth, from).withValues(alpha: 0.5),
        ground,
      );
      final got = _at(bytes, width, to);
      if (_distance(got, want) > 1) {
        mismatches.add('($x, $y): $got, want $want');
      }
    }
  }
  return mismatches;
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    // Dark paints the header row on `well`, light on `surface2`.
    final header = brightness == Brightness.dark ? p.well : p.surface2;
    for (final (name, dead) in [
      (
        'a failed',
        _table(
          key: 'dead',
          failure: const CloudyCallout(body: "Couldn't load services"),
        ),
      ),
      ('a loading', _table(key: 'dead', loading: true)),
    ]) {
      testWidgets('the select-all over $name table dims its box on the header, '
          '${brightness.name}', (tester) async {
        await tester.pumpWidget(_app(_table(key: 'live'), brightness));
        await tester.pumpAndSettle();
        final live = tester.getRect(find.descendant(of: _head, matching: _box));
        final (liveBytes, liveWidth) = await _pixels(tester);
        expect(
          _distance(_at(liveBytes, liveWidth, live.center), p.well),
          lessThanOrEqualTo(1),
          reason: 'the live fill',
        );
        // The header's own ground, read left of the box's cell padding.
        expect(
          _distance(
            _at(
              liveBytes,
              liveWidth,
              Offset(tester.getRect(_wrap).left + 4, live.center.dy),
            ),
            header,
          ),
          lessThanOrEqualTo(1),
          reason: "the header's ground",
        );

        await tester.pumpWidget(_app(dead, brightness));
        await tester.pumpAndSettle();
        final box = tester.getRect(find.descendant(of: _head, matching: _box));
        expect(box.size, live.size, reason: 'the same cell');
        final (bytes, width) = await _pixels(tester);
        expect(
          _halfOfLive(liveBytes, liveWidth, live, bytes, width, box, header),
          isEmpty,
          reason: 'the dead box is the live one at 50% over the header',
        );
      });
    }

    testWidgets('only the row whose select is unavailable dims its box, '
        '${brightness.name}', (tester) async {
      await tester.pumpWidget(_app(_table(key: 'rows'), brightness));
      await tester.pumpAndSettle();
      final (bytes, width) = await _pixels(tester);
      final live = tester.getRect(_rowBox('live'));
      final dead = tester.getRect(_rowBox('dead'));
      expect(dead.size, live.size, reason: 'the same cell width');
      // The body row's rest ground is the wrap's surface.
      expect(
        _distance(
          _at(
            bytes,
            width,
            Offset(tester.getRect(_wrap).left + 4, live.center.dy),
          ),
          p.surface1,
        ),
        lessThanOrEqualTo(1),
        reason: "the row's ground",
      );
      expect(
        _distance(_at(bytes, width, live.center), p.well),
        lessThanOrEqualTo(1),
        reason: 'the live fill, whole',
      );
      expect(
        _halfOfLive(bytes, width, live, bytes, width, dead, p.surface1),
        isEmpty,
        reason: 'the dead box is the live one at 50% over the row',
      );
    });
  }
}
