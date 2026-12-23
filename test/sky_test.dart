// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySky pins, from the web's `body::after` (tokens.css, the block opening
// "The sky:"): a radial ground 780px tall, a 62% x 100% ellipse hung from the
// top centre, skyPeak at 0%, skyMid at 42%, bg at 100%; it drifts up at a
// quarter of the scroll speed (`translateY(-780px)` over
// `animation-range: 0 3120px`), so its offset is a pure function of the page
// scrollable's own offset; under reduced motion the web's gate leaves it
// `position: absolute`, scrolling with the page at 1x. It paints behind the
// page, and nothing moves it while nothing scrolls. A controller shared by two
// scrollables reports one FlutterError per controller the sky is handed, and
// the sky follows the first scrollable attached.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

const double _w = 200;
const double _h = 1000;

Widget _app(
  ScrollController controller, {
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
  ScrollPhysics? physics,
  Widget? content,
}) {
  final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _boundary,
            child: ColoredBox(
              color: p.bg,
              child: SizedBox(
                width: _w,
                height: _h,
                child: CloudySky(
                  controller: controller,
                  child: ListView(
                    controller: controller,
                    physics: physics,
                    children: [content ?? const SizedBox(height: 6000)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pumps [app] in a window tall enough to hold the whole 780px sky.
Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(400, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
}

/// The boundary's pixels, one RGBA row per entry.
Future<List<Uint8List>> _rows(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final all = bytes!.buffer.asUint8List();
  const stride = _w * 4;
  return [
    for (var y = 0; y < _h; y++)
      Uint8List.sublistView(
        all,
        (y * stride).toInt(),
        ((y + 1) * stride).toInt(),
      ),
  ];
}

Color _px(List<Uint8List> rows, int x, int y) => Color.fromARGB(
  rows[y][x * 4 + 3],
  rows[y][x * 4],
  rows[y][x * 4 + 1],
  rows[y][x * 4 + 2],
);

/// The widest per-channel gap between two colours, in 8-bit levels.
int _gap(Color a, Color b) {
  int c(double v) => (v * 255).round();
  return [
    (c(a.r) - c(b.r)).abs(),
    (c(a.g) - c(b.g)).abs(),
    (c(a.b) - c(b.b)).abs(),
  ].reduce((x, y) => x > y ? x : y);
}

/// Whether two rows paint the same colours, within [tolerance] levels.
bool _sameRow(Uint8List a, Uint8List b, {int tolerance = 0}) {
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > tolerance) return false;
  }
  return true;
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    final name = brightness.name;

    testWidgets('$name: the stops sit on the 62% x 100% ellipse', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _pump(tester, _app(controller, brightness: brightness));
      final rows = await _rows(tester);
      // Top centre: the peak.
      expect(_gap(_px(rows, 100, 0), p.skyPeak), lessThanOrEqualTo(1));
      // 42% of the 780px vertical radius down the centre: the mid.
      expect(_gap(_px(rows, 100, 327), p.skyMid), lessThanOrEqualTo(1));
      // 42% of the 124px horizontal radius (62% of 200) along the top: the
      // mid, so the ellipse is 62% wide, not a circle.
      expect(_gap(_px(rows, 152, 0), p.skyMid), lessThanOrEqualTo(1));
      // The ellipse edge reaches bg at the box's own bottom: no seam.
      expect(_gap(_px(rows, 100, 779), p.bg), lessThanOrEqualTo(1));
      for (var y = 780; y < _h; y++) {
        expect(_px(rows, 100, y), p.bg, reason: 'row $y under the sky');
      }
    });
  }

  testWidgets('a 400px scroll moves the sky exactly 100px', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller));
    final rest = await _rows(tester);
    final sky = tester.renderObject<RenderBox>(find.byType(CloudySky));
    expect(sky, paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 780)));
    controller.jumpTo(400);
    await tester.pump();
    expect(sky, paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 680)));
    final moved = await _rows(tester);
    // The engine dithers gradients on a pattern tied to the device row, so a
    // 100-row shift lands a level off in places (a 400-row one lands exact,
    // below); the paint call above pins the 100px itself.
    for (var y = 0; y < 680; y++) {
      expect(
        _sameRow(moved[y], rest[y + 100], tolerance: 1),
        isTrue,
        reason: 'row $y of the scrolled frame is row ${y + 100} at rest',
      );
    }
    for (var y = 680; y < _h; y++) {
      expect(_px(moved, 100, y), cloudyMocha.bg, reason: 'row $y');
    }
  });

  testWidgets('a controller two scrollables share reports one FlutterError '
      'and the sky follows the first', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    ListView list() => ListView(
      controller: controller,
      children: const [SizedBox(height: 6000)],
    );
    await _pump(
      tester,
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: _w,
            height: _h,
            child: CloudySky(
              controller: controller,
              child: Column(
                children: [
                  Expanded(child: list()),
                  Expanded(child: list()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final positions = controller.positions.toList();
    positions.first.jumpTo(800);
    positions.last.jumpTo(1200);
    await tester.pump();
    positions.first.jumpTo(400);
    await tester.pump();
    FlutterError.onError = previous;
    expect(positions, hasLength(2));
    // Three frames painted, one report.
    expect(errors, hasLength(1));
    final error = errors.single;
    expect(error.library, 'cloudy_xui');
    expect(error.context.toString(), 'while painting a CloudySky');
    expect(
      error.exception.toString(),
      'CloudySky controller attached to 2 scrollables.\n'
      "The sky's offset follows one scrollable: give the page's scrollable "
      'its own ScrollController and pass that one to CloudySky. Until then '
      'the sky follows the first scrollable attached.',
    );
    // 400px of the first scrollable: the sky drifts 100px, as with one.
    expect(
      tester.renderObject<RenderBox>(find.byType(CloudySky)),
      paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 680)),
    );
  });

  testWidgets('a second shared controller handed to the same sky reports too', (
    tester,
  ) async {
    final a = ScrollController();
    final b = ScrollController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    Widget shared(ScrollController controller) => MaterialApp(
      theme: buildCloudyTheme(),
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: _w,
          height: _h,
          child: CloudySky(
            controller: controller,
            child: Column(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: ListView(
                      controller: controller,
                      children: const [SizedBox(height: 6000)],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await _pump(tester, shared(a));
    await tester.pump();
    final first = errors.length;
    await tester.pumpWidget(shared(b));
    await tester.pump();
    FlutterError.onError = previous;
    expect(first, 1);
    expect(b.positions, hasLength(2));
    expect(errors, hasLength(2));
    expect(
      errors.last.exception.toString(),
      startsWith('CloudySky controller attached to 2 scrollables.'),
    );
  });

  testWidgets('the sky is gone once the page has scrolled 3120px', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller));
    controller.jumpTo(3000);
    await tester.pump();
    final sky = tester.renderObject<RenderBox>(find.byType(CloudySky));
    expect(sky, paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 30)));
    controller.jumpTo(3120);
    await tester.pump();
    final rows = await _rows(tester);
    expect({for (var y = 0; y < _h; y++) _px(rows, 100, y)}, {cloudyMocha.bg});
  });

  testWidgets('an overscroll past the top holds the sky at rest', (
    tester,
  ) async {
    // `animation-range` starts at 0: a bounce above the top never pulls the
    // sky down.
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      _app(controller, physics: const BouncingScrollPhysics()),
    );
    final rest = await _rows(tester);
    controller.position.jumpTo(-100);
    await tester.pump();
    expect(controller.position.pixels, -100);
    expect(
      tester.renderObject<RenderBox>(find.byType(CloudySky)),
      paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 780)),
    );
    final bounced = await _rows(tester);
    for (var y = 0; y < _h; y++) {
      expect(_sameRow(bounced[y], rest[y]), isTrue, reason: 'row $y');
    }
  });

  testWidgets('an initial offset lands on the first frame', (tester) async {
    final controller = ScrollController(initialScrollOffset: 400);
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller));
    expect(
      tester.renderObject<RenderBox>(find.byType(CloudySky)),
      paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 680)),
    );
  });

  testWidgets('reduced motion scrolls the sky with the page at 1x', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller, reduceMotion: true));
    final rest = await _rows(tester);
    controller.jumpTo(400);
    await tester.pump();
    expect(
      tester.renderObject<RenderBox>(find.byType(CloudySky)),
      paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 380)),
    );
    final moved = await _rows(tester);
    for (var y = 0; y < 380; y++) {
      expect(_sameRow(moved[y], rest[y + 400]), isTrue, reason: 'row $y');
    }
    for (var y = 380; y < _h; y++) {
      expect(_px(moved, 100, y), cloudyMocha.bg, reason: 'row $y');
    }
  });

  testWidgets('nothing moves the sky while nothing scrolls', (tester) async {
    final controller = ScrollController(initialScrollOffset: 400);
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller));
    final before = await _rows(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      tester.renderObject<RenderBox>(find.byType(CloudySky)),
      paints..rect(rect: const Rect.fromLTWH(0, 0, _w, 680)),
    );
    final after = await _rows(tester);
    for (var y = 0; y < _h; y++) {
      expect(_sameRow(after[y], before[y]), isTrue, reason: 'row $y');
    }
  });

  testWidgets('a drifted sky paints nothing outside its own box', (
    tester,
  ) async {
    // The web's sky leaves through the viewport's top edge; a sky under a
    // header leaves through its own top, never over the header.
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _boundary,
            child: SizedBox(
              width: _w,
              height: _h,
              child: Column(
                children: [
                  Container(height: 120, color: cloudyMocha.surface2),
                  Expanded(
                    child: CloudySky(
                      controller: controller,
                      child: ListView(
                        controller: controller,
                        children: const [SizedBox(height: 6000)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    controller.jumpTo(400);
    await tester.pump();
    final rows = await _rows(tester);
    for (var y = 0; y < 120; y++) {
      expect(
        {for (var x = 0; x < _w; x++) _px(rows, x, y)},
        {cloudyMocha.surface2},
        reason: 'header row $y',
      );
    }
  });

  testWidgets('the page paints over the sky', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _app(controller));
    final bare = await _rows(tester);
    final covered = ScrollController();
    addTearDown(covered.dispose);
    await _pump(
      tester,
      _app(
        covered,
        content: Column(
          children: [
            Container(height: 100, color: cloudyMocha.surface1),
            const SizedBox(height: 6000),
          ],
        ),
      ),
    );
    final rows = await _rows(tester);
    expect(
      {for (var y = 0; y < 100; y++) _px(rows, 100, y)},
      {cloudyMocha.surface1},
    );
    // Under the content's edge the sky carries on, row for row.
    expect(_px(bare, 100, 100), isNot(cloudyMocha.bg));
    for (var y = 100; y < 780; y++) {
      expect(_sameRow(rows[y], bare[y]), isTrue, reason: 'row $y');
    }
  });
}
