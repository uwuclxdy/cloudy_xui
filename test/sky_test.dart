// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySky: where its light stands follows the page's own scroll alone, it
// covers nothing beside the page, and a controller two scrollables share is
// reported once for each controller it is handed.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const double _w = 200;
const double _h = 1000;

/// How far down the light reaches.
const double _light = 220;

Widget _app(ScrollController controller, {Widget? child, bool still = false}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: _w,
              height: _h,
              child: CloudySky(
                controller: controller,
                child: child ?? _list(controller),
              ),
            ),
          ),
        ),
      ),
    );

Widget _list(ScrollController controller) => ListView(
  controller: controller,
  physics: const BouncingScrollPhysics(),
  children: const [SizedBox(height: 6000)],
);

Widget _two(ScrollController controller) => Column(
  children: [for (var i = 0; i < 2; i++) Expanded(child: _list(controller))],
);

ScrollController _controller({double at = 0}) {
  final controller = ScrollController(initialScrollOffset: at);
  addTearDown(controller.dispose);
  return controller;
}

/// Pumps [app] in a window that holds it whole.
Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(400, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
}

/// That the light is drawn in the page's first [height] px, and in nothing
/// above or beside the page.
PaintPattern _shines(double height) =>
    paints..rect(rect: Rect.fromLTWH(0, 0, _w, height));

RenderBox _sky(WidgetTester tester) =>
    tester.renderObject<RenderBox>(find.byType(CloudySky));

void main() {
  testWidgets('the light goes up at a quarter of the speed of the page, stands '
      'while the page is pulled past its top, and is gone in the end', (
    tester,
  ) async {
    final controller = _controller(at: 400);
    await _pump(tester, _app(controller));
    expect(_sky(tester), _shines(_light - 100));
    for (final (at, shown) in [
      (0.0, _light),
      (-100.0, _light),
      (600.0, _light - 150),
    ]) {
      controller.position.jumpTo(at);
      await tester.pump();
      expect(controller.position.pixels, at);
      expect(_sky(tester), _shines(shown), reason: 'at $at');
    }
    controller.jumpTo(880);
    await tester.pump();
    expect(_sky(tester), isNot(paints..rect()));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('under reduced motion it goes with the page', (tester) async {
    final controller = _controller(at: 200);
    await _pump(tester, _app(controller, still: true));
    expect(_sky(tester), _shines(_light - 200));
  });

  testWidgets('a controller two scrollables share is reported once, and once '
      'more for the next one; the light follows the first', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    final (first, second) = (_controller(), _controller());
    await _pump(tester, _app(first, child: _two(first)));
    for (final at in [800.0, 400.0]) {
      first.positions.first.jumpTo(at);
      first.positions.last.jumpTo(1000);
      await tester.pump();
    }
    // Three frames painted, one report.
    final once = errors.length;
    final shines = _sky(tester);
    expect(shines, _shines(_light - 100));
    await tester.pumpWidget(_app(second, child: _two(second)));
    await tester.pump();
    FlutterError.onError = previous;
    expect(once, 1);
    expect(errors, hasLength(2));
    for (final error in errors) {
      expect(error.library, 'cloudy_xui');
      expect(error.context.toString(), 'while painting a CloudySky');
      expect(
        error.exception.toString(),
        'CloudySky controller attached to 2 scrollables.\n'
        "The sky's offset follows one scrollable: give the page's scrollable "
        'its own ScrollController and pass that one to CloudySky. Until then '
        'the sky follows the first scrollable attached.',
      );
    }
  });
}
