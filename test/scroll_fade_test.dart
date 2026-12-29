// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The scroll-edge fade: the modal body fades its block edges, each only on the
// edge with more behind it, off at rest, read off painted pixels. An app's own
// strip is read off the mask's own alpha ramp, which no content's colour can
// hide. A table fades nowhere: a side of it with more behind it ends square.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/scroll_fade.dart' show cloudyScrollFadeLength;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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

/// Scrolls the first scroller at or under [box] to its end, or back to its
/// start.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder box, {
  required bool end,
}) async {
  final position = tester
      .state<ScrollableState>(
        find.descendant(of: box, matching: find.byType(Scrollable)).first,
      )
      .position;
  position.jumpTo(end ? position.maxScrollExtent : position.minScrollExtent);
  await tester.pump();
}

/// The scroll-edge mask's alpha over [box] at each of [at], in logical px
/// along [axis] from the box's start (a negative value counts back from its
/// end), read across the box's middle: 255 shows the content, 0 fades it out.
/// The mask is the nearest `ShaderMask` above [box] and covers it exactly,
/// as the web's sits on the scroller's own border box.
Future<List<int>> _maskAlpha(
  WidgetTester tester,
  Finder box,
  Axis axis,
  List<double> at,
) async {
  final mask = find.ancestor(of: box, matching: find.byType(CloudyScrollFade));
  expect(mask, findsWidgets, reason: 'a scroll-edge mask sits above the box');
  expect(
    tester.getRect(mask.first),
    tester.getRect(box),
    reason: 'the mask covers the box and nothing else',
  );
  final render = tester.renderObject<RenderShaderMask>(mask.first);
  final size = render.size;
  final w = size.width.ceil();
  final h = size.height.ceil();
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & size,
      Paint()..shader = render.shaderCallback(Offset.zero & size),
    );
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final length = axis == Axis.vertical ? h : w;
  return [
    for (final a in at)
      bytes!.getUint8(
        (axis == Axis.vertical
                    ? (a < 0 ? length + a : a).floor() * w + w ~/ 2
                    : (h ~/ 2) * w + (a < 0 ? length + a : a).floor()) *
                4 +
            3,
      ),
  ];
}

/// The samples across each edge for a [fade]-px window: the edge pixel, a
/// quarter way in, the last pixels inside the window, one pixel past it, and
/// the same four mirrored at the end edge.
List<double> _edgeSamples(double fade) {
  final ks = [0, (fade / 4).round(), fade.round() - 4, fade.round() + 2];
  return [
    for (final k in ks) k.toDouble(),
    for (final k in ks) -(k + 1).toDouble(),
  ];
}

/// [alpha] read at [_edgeSamples] for a [fade]-px window: [start] and [end]
/// say which painted edges have their window open; a closed edge stays solid
/// across all four readings.
void _expectWindows(
  List<int> alpha, {
  required double fade,
  required bool start,
  required bool end,
  required String when,
}) {
  final ks = [0, (fade / 4).round(), fade.round() - 4, fade.round() + 2];
  void edge(int offset, {required bool open, required String side}) {
    for (var i = 0; i < ks.length; i++) {
      final k = ks[i];
      final reading = alpha[offset + i];
      if (open && i < ks.length - 1) {
        final expected = (255 * ((k + 0.5) / fade)).clamp(0, 255).round();
        expect(
          reading,
          closeTo(expected, 5),
          reason:
              '$when: the $side edge, $k px in, of a ${fade.round()}px ramp',
        );
      } else {
        expect(
          reading,
          greaterThanOrEqualTo(250),
          reason:
              '$when: the $side edge is '
              '${open ? 'solid past the fade' : 'solid'} at $k px',
        );
      }
    }
  }

  edge(0, open: start, side: 'start');
  edge(4, open: end, side: 'end');
}

void main() {
  group('modal body', () {
    final body = find.byKey(const ValueKey('cloudyModalBody'));

    Future<void> openModal(
      WidgetTester tester,
      Widget content, {
      TargetPlatform platform = TargetPlatform.android,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: platform),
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
    Future<void> openTall(
      WidgetTester tester, {
      TargetPlatform platform = TargetPlatform.android,
    }) => openModal(
      tester,
      const SizedBox(height: 2000, child: ColoredBox(color: _red)),
      platform: platform,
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

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      const fade = cloudyScrollFadeLength;
      testWidgets(
        '${platform.name}: more below fades the bottom edge and not the top; '
        'at the end, the top and not the bottom',
        (tester) async {
          await openTall(tester, platform: platform);
          var rect = tester.getRect(body);
          var (px, w) = await _pixels(tester);
          // The body's 20px padding scrolls with it and shows the panel's own
          // surface; a fade over it changes nothing, so it is the reference.
          final surface = _at(px, w, Offset(rect.left + 5, rect.center.dy));
          final far = _distance(_red, surface);
          final x = rect.center.dx;

          _expectWindows(
            await _maskAlpha(tester, body, Axis.vertical, _edgeSamples(fade)),
            fade: fade,
            start: false,
            end: true,
            when: 'rest',
          );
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
            _distance(_at(px, w, Offset(x, rect.bottom - fade - 3)), _red),
            lessThanOrEqualTo(2),
            reason: 'rest: past the window, the content is whole',
          );

          await tester.drag(body, const Offset(0, -5000));
          await tester.pumpAndSettle();
          rect = tester.getRect(body);
          (px, w) = await _pixels(tester);
          _expectWindows(
            await _maskAlpha(tester, body, Axis.vertical, _edgeSamples(fade)),
            fade: fade,
            start: true,
            end: false,
            when: 'end',
          );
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
            _distance(_at(px, w, Offset(x, rect.top + fade + 3)), _red),
            lessThanOrEqualTo(2),
            reason: 'end: past the window, the content is whole',
          );
        },
      );
    }
  });

  group('table wrap', () {
    final wrap = find.byKey(const ValueKey('cloudyTableWrap'));
    final cell = find.byKey(
      const ValueKey<(String, Object, int)>(('cloudyTableCell', 'b', 0)),
    );

    Widget table(double width, {required TextDirection direction}) {
      final box = SizedBox(
        width: width,
        child: const CloudyDataTable(
          columns: [
            CloudyTableColumn(label: 'Service'),
            CloudyTableColumn(label: 'Region'),
            CloudyTableColumn(label: 'Owner'),
            CloudyTableColumn(label: 'P50', numeric: true),
          ],
          rows: [
            CloudyTableRow(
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
                Text('billing-sync'),
                Text('eu-central-1'),
                Text('payments team'),
                Text('44ms'),
              ],
            ),
            CloudyTableRow(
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
      );
      return MaterialApp(
        theme: buildCloudyTheme(),
        home: Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: _boundary,
              child: ColoredBox(
                color: _red,
                child: Padding(padding: const EdgeInsets.all(40), child: box),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('a side with more behind it ends square, and nothing fades '
        'over its words; one that ends is round', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          KeyedSubtree(
            key: ValueKey(direction),
            child: table(200, direction: direction),
          ),
        );
        await tester.pump();
        final rect = tester.getRect(wrap);
        final ltr = direction == TextDirection.ltr;
        final far = ltr ? rect.right - 2 : rect.left + 1;
        final near = ltr ? rect.left + 1 : rect.right - 2;
        Future<({bool far, bool near})> round() async {
          final (px, w) = await _pixels(tester);
          bool page(double x, double y) =>
              _distance(_at(px, w, Offset(x, y)), _red) < 2;
          // Over the words of the row.
          final row = tester.getRect(cell).top + 4;
          expect(
            _distance(_at(px, w, Offset(far, row)), cloudyMocha.surface1),
            lessThanOrEqualTo(2),
            reason: '$direction: the ground reaches the edge whole',
          );
          return (far: page(far, rect.top + 1), near: page(near, rect.top + 1));
        }

        expect(await round(), (far: false, near: true), reason: '$direction');
        await _scrollTo(tester, wrap, end: true);
        // The first column takes more than half here and goes too.
        expect(await round(), (far: true, near: false), reason: '$direction');
      }
    });
  });

  // Each below: a drawn platform, so the pagination strip is ours.
  Widget page(
    Widget child, {
    TargetPlatform platform = TargetPlatform.android,
    TextDirection direction = TextDirection.ltr,
  }) => MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Directionality(
      textDirection: direction,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );

  // A horizontal scroller reads from its start edge, the right one under
  // RTL: there, the content hidden at rest sits past the left edge.
  const directions = [TextDirection.ltr, TextDirection.rtl];
  String side(TextDirection d, {required bool more}) =>
      (d == TextDirection.ltr) == more ? 'right' : 'left';

  group("an app's own strip", () {
    final strip = find.descendant(
      of: find.byType(CloudyScrollFade),
      matching: find.byType(SingleChildScrollView),
    );

    Widget holding(
      double length,
      double width, {
      TextDirection? direction,
      TargetPlatform platform = TargetPlatform.android,
    }) => page(
      platform: platform,
      direction: direction ?? TextDirection.ltr,
      SizedBox(
        width: width,
        child: CloudyScrollFade(
          axis: Axis.horizontal,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: length, height: 48),
          ),
        ),
      ),
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      const fade = cloudyScrollFadeLength;
      for (final d in directions) {
        final rtl = d == TextDirection.rtl;
        testWidgets('${platform.name} ${d.name}: a strip wider than its slot '
            'fades its ${side(d, more: true)} edge and not its '
            '${side(d, more: false)}; at the end, the other way round', (
          tester,
        ) async {
          await tester.pumpWidget(
            holding(900, 360, direction: d, platform: platform),
          );
          await tester.pump();
          _expectWindows(
            await _maskAlpha(
              tester,
              strip,
              Axis.horizontal,
              _edgeSamples(fade),
            ),
            fade: fade,
            start: rtl,
            end: !rtl,
            when: 'rest',
          );
          await _scrollTo(tester, strip, end: true);
          _expectWindows(
            await _maskAlpha(
              tester,
              strip,
              Axis.horizontal,
              _edgeSamples(fade),
            ),
            fade: fade,
            start: !rtl,
            end: rtl,
            when: 'end',
          );
        });
      }
    }

    testWidgets('a strip that fits fades neither edge', (tester) async {
      await tester.pumpWidget(holding(300, 760));
      await tester.pump();
      expect(_outerMax(tester, strip), 0);
      const fade = cloudyScrollFadeLength;
      _expectWindows(
        await _maskAlpha(tester, strip, Axis.horizontal, _edgeSamples(fade)),
        fade: fade,
        start: false,
        end: false,
        when: 'fits',
      );
    });
  });
}
