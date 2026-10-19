// The scroll-edge fade beyond the log view (components.css "---- Scroll-edge
// fade ----", ui.js `initScrollFade`, whose selector names `.modal-body` and
// `.table-wrap`): the modal body fades its block edges, the table wrap its
// inline edges, each only on the edge with more behind it, off at rest, and
// the table's own shadow kept. Read off painted pixels, as the log view's
// pins are.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

// A content colour no surface or text tier comes near, so a faded edge reads
// plainly against what is behind it.
const Color _red = Color(0xFFFF0000);

/// The painted RGBA of the boundary, read once per call.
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
  final x = at.dx.round();
  final y = at.dy.round();
  final i = (y * width + x) * 4;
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

/// The scroll extent of the first scroller at or under [box]: its own,
/// ahead of any nested one in tree order.
double _outerMax(WidgetTester tester, Finder box) => tester
    .state<ScrollableState>(
      find.descendant(of: box, matching: find.byType(Scrollable)).first,
    )
    .position
    .maxScrollExtent;

void main() {
  group('modal body', () {
    final body = find.byKey(const ValueKey('cloudyModalBody'));

    Future<void> openModal(WidgetTester tester, Widget content) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          builder: (context, child) =>
              RepaintBoundary(key: _boundary, child: child),
          home: Builder(
            builder: (context) => Align(
              alignment: Alignment.topLeft,
              child: CloudyButton(
                label: 'Open',
                onPressed: () => showCloudyModal<void>(
                  context: context,
                  builder: (context) => CloudyModal(
                    head: const Text('Release notes'),
                    body: content,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    // Far taller than the 92% cap (552px here).
    Future<void> openTall(WidgetTester tester) => openModal(
      tester,
      const SizedBox(height: 2000, child: ColoredBox(color: _red)),
    );

    /// The panel's own surface beside the body: the body's 20px padding
    /// scrolls with it, and a fade over it changes nothing.
    Color surfaceOf(ByteData px, int w, Rect rect) =>
        _at(px, w, Offset(rect.left + 5, rect.center.dy));

    testWidgets('a body that grows past the cap with no scroll fades its '
        'bottom; shrunk back, the window closes', (tester) async {
      final height = ValueNotifier<double>(100);
      addTearDown(height.dispose);
      await openModal(
        tester,
        ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (context, h, _) => SizedBox(
            height: h,
            child: const ColoredBox(color: _red),
          ),
        ),
      );
      var rect = tester.getRect(body);
      var (px, w) = await _pixels(tester);
      final surface = surfaceOf(px, w, rect);
      final far = _distance(_red, surface);
      final x = rect.center.dx;
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 22)), _red),
        lessThanOrEqualTo(2),
        reason: 'fits: the last content row is not faded',
      );

      // The web resyncs on its ResizeObserver; nothing scrolls here.
      height.value = 2000;
      await tester.pumpAndSettle();
      rect = tester.getRect(body);
      (px, w) = await _pixels(tester);
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 3)), surface),
        lessThan(far ~/ 4),
        reason: 'grown: the bottom edge fades',
      );

      height.value = 100;
      await tester.pumpAndSettle();
      rect = tester.getRect(body);
      (px, w) = await _pixels(tester);
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 22)), _red),
        lessThanOrEqualTo(2),
        reason: 'shrunk: the window closed again',
      );
    });

    testWidgets('a scroller nested in the body drives no fade', (tester) async {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      await openModal(
        tester,
        SizedBox(
          height: 100,
          child: ListView(
            controller: inner,
            children: [
              for (var i = 0; i < 30; i++)
                const SizedBox(height: 20, child: ColoredBox(color: _red)),
            ],
          ),
        ),
      );
      inner.jumpTo(50);
      await tester.pumpAndSettle();
      // The guard's preconditions: the list moved, the body has no scroll.
      expect(inner.offset, 50);
      expect(_outerMax(tester, body), 0);
      final rect = tester.getRect(body);
      final (px, w) = await _pixels(tester);
      final x = rect.center.dx;
      // The body fits, so its own windows stay shut whatever the list does:
      // 2px inside the content's top and bottom both read the list, whole.
      for (final y in [rect.top + 22, rect.bottom - 22]) {
        expect(
          _distance(_at(px, w, Offset(x, y)), _red),
          lessThanOrEqualTo(2),
          reason: 'y $y',
        );
      }
    });

    testWidgets('more below fades the bottom edge and not the top; at the '
        'end, the top and not the bottom', (tester) async {
      await openTall(tester);
      var rect = tester.getRect(body);
      var (px, w) = await _pixels(tester);
      // The body's 20px padding scrolls with it and shows the panel's own
      // surface; a fade over it changes nothing, so it is the reference.
      final surface = _at(px, w, Offset(rect.left + 5, rect.center.dy));
      final far = _distance(_red, surface);
      final x = rect.center.dx;

      expect(
        _distance(_at(px, w, Offset(x, rect.top + 22)), _red),
        lessThanOrEqualTo(2),
        reason: 'rest: the top, at its first content row, is not faded',
      );
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 3)), surface),
        lessThan(far ~/ 4),
        reason: 'rest: the bottom edge fades to the panel behind it',
      );
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 27)), _red),
        lessThanOrEqualTo(2),
        reason: 'rest: 24px up, the window is closed',
      );

      await tester.drag(body, const Offset(0, -5000));
      await tester.pumpAndSettle();
      rect = tester.getRect(body);
      (px, w) = await _pixels(tester);
      expect(
        _distance(_at(px, w, Offset(x, rect.bottom - 22)), _red),
        lessThanOrEqualTo(2),
        reason: 'end: the bottom, at its last content row, is not faded',
      );
      expect(
        _distance(_at(px, w, Offset(x, rect.top + 3)), surface),
        lessThan(far ~/ 4),
        reason: 'end: the top edge fades',
      );
      expect(
        _distance(_at(px, w, Offset(x, rect.top + 27)), _red),
        lessThanOrEqualTo(2),
        reason: 'end: 24px down, the window is closed',
      );
    });
  });

  group('table wrap', () {
    final wrap = find.byKey(const ValueKey('cloudyTableWrap'));
    final cell = find.byKey(
      const ValueKey<(String, Object, int)>(('cloudyTableCell', 'b', 0)),
    );

    Widget table(double width, {Widget nameB = const Text('billing-sync')}) =>
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: _boundary,
              // The page behind the wrap, with room under it for the shadow.
              child: ColoredBox(
                color: _red,
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: SizedBox(
                    width: width,
                    child: CloudyDataTable(
                      columns: const [
                        CloudyTableColumn(label: 'Service'),
                        CloudyTableColumn(label: 'Region'),
                        CloudyTableColumn(label: 'Owner'),
                        CloudyTableColumn(label: 'P50', numeric: true),
                      ],
                      rows: [
                        const CloudyTableRow(
                          key: 'a',
                          cells: [
                            Text('api-gateway'),
                            Text('us-east-1'),
                            Text('platform team'),
                            Text('12ms'),
                          ],
                        ),
                        CloudyTableRow(
                          key: 'b',
                          cells: [
                            nameB,
                            const Text('eu-central-1'),
                            const Text('payments team'),
                            const Text('44ms'),
                          ],
                        ),
                        const CloudyTableRow(
                          key: 'c',
                          cells: [
                            Text('indexer'),
                            Text('us-west-1'),
                            Text('search team'),
                            Text('301ms'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    testWidgets('a wrap that scrolls fades its right edge and not its left; '
        'at the end, the left and not the right', (tester) async {
      final shadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(table(200));
        await tester.pump();
        var (px, w) = await _pixels(tester);
        var rect = tester.getRect(wrap);
        // Row b's middle: its cell padding at the wrap's edges, the page red
        // behind.
        final y = tester.getCenter(cell).dy;
        final surface = cloudyMocha.surface1;
        final far = _distance(_red, surface);

        expect(
          _distance(_at(px, w, Offset(rect.left + 2, y)), surface),
          lessThanOrEqualTo(2),
          reason: 'rest: the left edge is not faded',
        );
        expect(
          _distance(_at(px, w, Offset(rect.right - 2, y)), _red),
          lessThan(far ~/ 4),
          reason: 'rest: the right edge fades to the page behind',
        );
        // flutter_test paints BoxShadow without its blur; the shadow under the
        // wrap is read with the blur on.
        final restUnder = _at(px, w, Offset(rect.right - 12, rect.bottom + 3));
        expect(_distance(restUnder, _red), greaterThan(0), reason: 'a shadow');

        await tester.drag(wrap, const Offset(-5000, 0));
        await tester.pumpAndSettle();
        (px, w) = await _pixels(tester);
        rect = tester.getRect(wrap);
        expect(
          _distance(_at(px, w, Offset(rect.right - 2, y)), surface),
          lessThanOrEqualTo(2),
          reason: 'end: the right edge is not faded',
        );
        expect(
          _distance(_at(px, w, Offset(rect.left + 2, y)), _red),
          lessThan(far ~/ 4),
          reason: 'end: the left edge fades',
        );
        // The same pixel under the now-unfaded right end: only the fade moved.
        expect(
          _distance(
            _at(px, w, Offset(rect.right - 12, rect.bottom + 3)),
            restUnder,
          ),
          lessThanOrEqualTo(1),
          reason: 'the shadow survives under the fade',
        );
      } finally {
        debugDisableShadows = shadows;
      }
    });

    testWidgets('a wrap with nothing to scroll paints no fade', (tester) async {
      await tester.pumpWidget(table(760));
      await tester.pump();
      final (px, w) = await _pixels(tester);
      final rect = tester.getRect(wrap);
      final y = tester.getCenter(cell).dy;
      for (final x in [rect.left + 2, rect.right - 2]) {
        expect(
          _distance(_at(px, w, Offset(x, y)), cloudyMocha.surface1),
          lessThanOrEqualTo(2),
          reason: 'x $x',
        );
      }
    });
    testWidgets('a scroller nested in a cell drives no fade', (tester) async {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      await tester.pumpWidget(
        table(
          760,
          nameB: SizedBox(
            width: 60,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: inner,
              child: const Text('billing-sync-with-a-long-name'),
            ),
          ),
        ),
      );
      inner.jumpTo(20);
      await tester.pumpAndSettle();
      // The guard's preconditions: the cell moved, the wrap has no scroll.
      expect(inner.offset, 20);
      expect(_outerMax(tester, wrap), 0);
      final (px, w) = await _pixels(tester);
      final rect = tester.getRect(wrap);
      final y = tester.getCenter(cell).dy;
      // The wrap fits, so its windows stay shut whatever the cell does.
      for (final x in [rect.left + 2, rect.right - 2]) {
        expect(
          _distance(_at(px, w, Offset(x, y)), cloudyMocha.surface1),
          lessThanOrEqualTo(2),
          reason: 'x $x',
        );
      }
    });
  });
}
