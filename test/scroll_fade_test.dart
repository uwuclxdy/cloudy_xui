// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The scroll-edge fade beyond the log view (components.css "---- Scroll-edge
// fade ----", ui.js `initScrollFade`, whose selector names `.modal-body`,
// `.table-wrap`, `pre`, `.pagination-pages` and `.sidebar-nav`): the modal
// body fades its block edges, the table wrap its inline edges, each only on
// the edge with more behind it, off at rest, and the table's own shadow kept,
// read off painted pixels as the log view's pins are. The code block, the
// pagination strip and the nav rail's list are read off the mask's own alpha
// ramp, which no button or row colour can hide.
import 'dart:typed_data';
import 'dart:ui' as ui;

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
  final mask = find.ancestor(of: box, matching: find.byType(ShaderMask));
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
      final fade = platform == TargetPlatform.android
          ? CloudySpace.s8
          : CloudySpace.s6;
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

    Widget table(
      double width, {
      Widget nameB = const Text('billing-sync'),
      Brightness brightness = Brightness.dark,
      TextDirection direction = TextDirection.ltr,
      bool onCard = false,
      TargetPlatform platform = TargetPlatform.macOS,
    }) {
      final box = SizedBox(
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
      );
      return MaterialApp(
        theme: buildCloudyTheme(brightness: brightness)
            .copyWith(platform: platform),
        home: Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: _boundary,
              // The page behind the wrap, with room under it for the card line.
              child: ColoredBox(
                color: _red,
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: onCard ? CloudyCard(child: box) : box,
                ),
              ),
            ),
          ),
        ),
      );
    }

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
        // The wrap's drawn card line (`box-shadow: 0 0 0 1px --card-line`)
        // paints the pixel row just under the box, outside the fade.
        final restUnder = _at(
          px,
          w,
          Offset(rect.right - 16, rect.bottom + 0.4),
        );
        expect(
          _distance(restUnder, _red),
          greaterThan(0),
          reason: 'the card line',
        );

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
            _at(px, w, Offset(rect.right - 16, rect.bottom + 0.4)),
            restUnder,
          ),
          lessThanOrEqualTo(1),
          reason: 'the card line survives under the fade',
        );
      } finally {
        debugDisableShadows = shadows;
      }
    });

    for (final (brightness, _) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      for (final direction in TextDirection.values) {
        for (final onCard in [false, true]) {
          final ground = onCard ? 'a card' : 'the page';
          testWidgets(
            'a wrap scrolled to its start, middle or end fades inside its '
            'rounded corners and keeps its card line whole on all four, '
            '${brightness.name} ${direction.name} on $ground',
            (tester) async {
              final shadows = debugDisableShadows;
              debugDisableShadows = false;
              try {
                await tester.pumpWidget(
                  table(
                    200,
                    brightness: brightness,
                    direction: direction,
                    onCard: onCard,
                  ),
                );
                await tester.pump();
                final rect = tester.getRect(wrap);
                const r = CloudyRadii.r2;
                // Each corner: its arc's centre, and which way the corner
                // lies from it.
                final corners = {
                  'top-left': (Offset(rect.left + r, rect.top + r), -1.0, -1.0),
                  'top-right': (
                    Offset(rect.right - r, rect.top + r),
                    1.0,
                    -1.0,
                  ),
                  'bottom-left': (
                    Offset(rect.left + r, rect.bottom - r),
                    -1.0,
                    1.0,
                  ),
                  'bottom-right': (
                    Offset(rect.right - r, rect.bottom - r),
                    1.0,
                    1.0,
                  ),
                };
                // Pixel centres in each corner's square, 2px past the box:
                // outside the radius (the card line's arc and the ground past
                // it), and inside it on the rows' grounds, the band above or
                // below any cell text.
                final outside = <String, List<Offset>>{};
                final inside = <String, List<Offset>>{};
                for (final MapEntry(key: name, value: (c, sx, sy))
                    in corners.entries) {
                  outside[name] = [];
                  inside[name] = [];
                  for (var i = 0; i < r + 2; i++) {
                    for (var j = 0; j < r + 2; j++) {
                      // A pixel by its index, measured at its centre.
                      final p = Offset(
                        (sx < 0 ? c.dx - i : c.dx + i).floorToDouble(),
                        (sy < 0 ? c.dy - j : c.dy + j).floorToDouble(),
                      );
                      final centre = p + const Offset(0.5, 0.5);
                      final d = (centre - c).distance;
                      final fromEdge = sy < 0
                          ? centre.dy - rect.top
                          : rect.bottom - centre.dy;
                      // Half a pixel's diagonal past the radius: no part of
                      // it is in the box.
                      if (d >= r + 0.71) {
                        outside[name]!.add(p);
                      } else if (d <= r - 1.5 &&
                          fromEdge >= 3 &&
                          fromEdge <= 9) {
                        inside[name]!.add(p);
                      }
                    }
                  }
                  expect(inside[name], isNotEmpty, reason: name);
                }

                // The state that closes each side: LTR starts with the left
                // edge closed and ends with the right one; RTL starts at the
                // right, so the two swap.
                final leftClosedAtStart = direction == TextDirection.ltr;
                final (startBytes, startWidth) = await _pixels(tester);
                await _scrollTo(tester, wrap, end: true);
                final (endBytes, endWidth) = await _pixels(tester);
                final reference = <Offset, Color>{};
                for (final name in corners.keys) {
                  final left = name.endsWith('left');
                  final closedAtStart = left == leftClosedAtStart;
                  final (bytes, width) = closedAtStart
                      ? (startBytes, startWidth)
                      : (endBytes, endWidth);
                  for (final p in [...outside[name]!, ...inside[name]!]) {
                    reference[p] = _at(bytes, width, p);
                  }
                }
                // The card line's arc is in each reference: over the page, or
                // over the card's own surface.
                final backdrop = onCard
                    ? _at(
                        startBytes,
                        startWidth,
                        Offset(rect.left - 10, rect.center.dy),
                      )
                    : _red;
                for (final name in corners.keys) {
                  expect(
                    outside[name]!.any(
                      (p) => _distance(reference[p]!, backdrop) >= 40,
                    ),
                    isTrue,
                    reason: '$name: the card line arc',
                  );
                }

                void expectOpen(
                  String state,
                  ByteData bytes,
                  int width, {
                  required bool leftOpen,
                  required bool rightOpen,
                }) {
                  for (final name in corners.keys) {
                    final open = name.endsWith('left') ? leftOpen : rightOpen;
                    if (!open) continue;
                    for (final p in outside[name]!) {
                      expect(
                        _distance(_at(bytes, width, p), reference[p]!),
                        lessThanOrEqualTo(2),
                        reason:
                            '$name: $p, outside the radius, is not faded '
                            '($state)',
                      );
                    }
                    // The fade is invisible over a card's own surface, so the
                    // open side's inside is pinned where the page shows
                    // through.
                    if (onCard) continue;
                    for (final p in inside[name]!) {
                      expect(
                        _distance(_at(bytes, width, p), _red),
                        lessThan(_distance(reference[p]!, _red) - 10),
                        reason:
                            '$name: $p, inside the radius, fades to the '
                            'page ($state)',
                      );
                    }
                  }
                }

                expectOpen(
                  'start',
                  startBytes,
                  startWidth,
                  leftOpen: !leftClosedAtStart,
                  rightOpen: leftClosedAtStart,
                );
                expectOpen(
                  'end',
                  endBytes,
                  endWidth,
                  leftOpen: leftClosedAtStart,
                  rightOpen: !leftClosedAtStart,
                );
                final position = tester
                    .state<ScrollableState>(
                      find.descendant(
                        of: wrap,
                        matching: find.byType(Scrollable),
                      ),
                    )
                    .position;
                position.jumpTo(position.maxScrollExtent / 2);
                await tester.pump();
                final (midBytes, midWidth) = await _pixels(tester);
                expectOpen(
                  'middle',
                  midBytes,
                  midWidth,
                  leftOpen: true,
                  rightOpen: true,
                );
              } finally {
                debugDisableShadows = shadows;
              }
            },
          );
        }
      }
    }

    testWidgets('a wrap on a phone fades over 32 from the open edge', (
      tester,
    ) async {
      final shadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(table(200, platform: TargetPlatform.android));
        await tester.pump();
        final (px, w) = await _pixels(tester);
        final rect = tester.getRect(wrap);
        final cellRect = tester.getRect(cell);
        final y = (cellRect.top + 3).floor();
        final surface = cloudyMocha.surface1;
        final far = _distance(_red, surface);
        // 27.5px in: inside the 32px window and past a 24px one.
        final xIn = rect.right.floor() - 28;
        expect(
          _distance(_at(px, w, Offset(xIn.toDouble(), y.toDouble())), surface),
          greaterThan(far ~/ 8),
          reason: 'inside the 32px window',
        );
        // 34.5px in: past the window, the surface is whole.
        final xOut = rect.right.floor() - 35;
        expect(
          _distance(_at(px, w, Offset(xOut.toDouble(), y.toDouble())), surface),
          lessThanOrEqualTo(2),
          reason: 'past the 32px window',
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

  group('code block', () {
    // `pre` is the scroller and its own box: the mask takes its border and
    // well, never the head above it or the copy button over it.
    final pre = find.byKey(const ValueKey('cloudyCodePre'));

    Widget block(
      String code, {
      TextDirection? direction,
      TargetPlatform platform = TargetPlatform.android,
    }) => page(
      platform: platform,
      direction: direction ?? TextDirection.ltr,
      SizedBox(
        width: 300,
        child: CloudyCodeBlock(
          code: code,
          fileName: 'deploy.sh',
          onCopy: () {},
        ),
      ),
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      final fade = platform == TargetPlatform.android
          ? CloudySpace.s8
          : CloudySpace.s6;
      for (final d in directions) {
        final rtl = d == TextDirection.rtl;
        testWidgets('${platform.name} ${d.name}: a line wider than the box '
            'fades its ${side(d, more: true)} edge and not its '
            '${side(d, more: false)}; at the end, the other way round', (
          tester,
        ) async {
          await tester.pumpWidget(
            block(
              'kubectl rollout restart ${'x' * 200}',
              direction: d,
              platform: platform,
            ),
          );
          await tester.pump();
          _expectWindows(
            await _maskAlpha(tester, pre, Axis.horizontal, _edgeSamples(fade)),
            fade: fade,
            start: rtl,
            end: !rtl,
            when: 'rest',
          );
          await _scrollTo(tester, pre, end: true);
          _expectWindows(
            await _maskAlpha(tester, pre, Axis.horizontal, _edgeSamples(fade)),
            fade: fade,
            start: !rtl,
            end: rtl,
            when: 'end',
          );
        });
      }
    }

    testWidgets('the code scrolls through the padding to the border, so the '
        'text itself fades; the copy button stays unmasked', (tester) async {
      await tester.pumpWidget(block('kubectl rollout restart ${'x' * 200}'));
      await tester.pump();
      // `pre` is its own scroller: its padding scrolls with the text, and
      // only the 1px border sits outside the scrolling area.
      final scroller = find
          .descendant(of: pre, matching: find.byType(Scrollable))
          .first;
      expect(tester.getRect(scroller), tester.getRect(pre).deflate(1));
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('cloudyCodeCopy')),
          matching: find.byType(ShaderMask),
        ),
        findsNothing,
      );
    });

    testWidgets('code that fits fades neither edge', (tester) async {
      await tester.pumpWidget(block('ls'));
      await tester.pump();
      expect(_outerMax(tester, pre), 0);
      const fade = CloudySpace.s8;
      _expectWindows(
        await _maskAlpha(tester, pre, Axis.horizontal, _edgeSamples(fade)),
        fade: fade,
        start: false,
        end: false,
        when: 'fits',
      );
    });
  });

  group('pagination strip', () {
    // `.pagination-pages` is the strip alone: prev, the pages, next; the
    // count beside it stays out of the mask.
    final strip = find.byKey(const ValueKey('cloudyPaginationStrip'));

    Widget pager(
      int total,
      double width, {
      TextDirection? direction,
      TargetPlatform platform = TargetPlatform.android,
    }) => page(
      platform: platform,
      direction: direction ?? TextDirection.ltr,
      SizedBox(
        width: width,
        child: CloudyPagination(
          page: 1,
          pageSize: 10,
          total: total,
          noun: 'services',
          onPageChanged: (_) {},
        ),
      ),
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      final fade = platform == TargetPlatform.android
          ? CloudySpace.s8
          : CloudySpace.s6;
      for (final d in directions) {
        final rtl = d == TextDirection.rtl;
        testWidgets('${platform.name} ${d.name}: a strip wider than its slot '
            'fades its ${side(d, more: true)} edge and not its '
            '${side(d, more: false)}; at the end, the other way round', (
          tester,
        ) async {
          await tester.pumpWidget(
            pager(400, 360, direction: d, platform: platform),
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
      await tester.pumpWidget(pager(30, 760));
      await tester.pump();
      expect(_outerMax(tester, strip), 0);
      const fade = CloudySpace.s8;
      _expectWindows(
        await _maskAlpha(tester, strip, Axis.horizontal, _edgeSamples(fade)),
        fade: fade,
        start: false,
        end: false,
        when: 'fits',
      );
    });
  });

  group('nav rail', () {
    // `.sidebar-nav` is the scrolling list inside the rail's own padding: the
    // rail's surface and border stay out of the mask.
    final nav = find.descendant(
      of: find.byKey(const ValueKey('cloudyNavRail')),
      matching: find.byType(SingleChildScrollView),
    );

    Widget rail(int rows, {TargetPlatform platform = TargetPlatform.android}) =>
        page(
          platform: platform,
          SizedBox(
            height: 320,
            child: CloudyNavRail(
              groups: [
                CloudyNavGroup(
                  label: 'platform',
                  items: [
                    for (var i = 0; i < rows; i++) CloudyNavItem('Row $i'),
                  ],
                ),
              ],
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
        );

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      final fade = platform == TargetPlatform.android
          ? CloudySpace.s8
          : CloudySpace.s6;
      testWidgets('${platform.name}: a list taller than the rail fades its '
          'bottom edge and not its top; at the end, the top and not the '
          'bottom', (tester) async {
        await tester.pumpWidget(rail(40, platform: platform));
        await tester.pump();
        _expectWindows(
          await _maskAlpha(tester, nav, Axis.vertical, _edgeSamples(fade)),
          fade: fade,
          start: false,
          end: true,
          when: 'rest',
        );
        await _scrollTo(tester, nav, end: true);
        _expectWindows(
          await _maskAlpha(tester, nav, Axis.vertical, _edgeSamples(fade)),
          fade: fade,
          start: true,
          end: false,
          when: 'end',
        );
      });
    }

    testWidgets('a list that fits fades neither edge', (tester) async {
      await tester.pumpWidget(rail(3));
      await tester.pump();
      expect(_outerMax(tester, nav), 0);
      const fade = CloudySpace.s8;
      _expectWindows(
        await _maskAlpha(tester, nav, Axis.vertical, _edgeSamples(fade)),
        fade: fade,
        start: false,
        end: false,
        when: 'fits',
      );
    });
  });
}
