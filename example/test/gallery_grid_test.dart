// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's grids stretch each tile to its row's height, as the web's
// grid does: the data page's stat cards in one row share one height whatever
// the text scale wraps or a sparkline adds.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a tile building a LayoutBuilder lays out, its row still one '
      'height', (tester) async {
    tester.view.physicalSize = const Size(600, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const short = ValueKey('short');
    const progress = ValueKey('progress');
    const tall = ValueKey('tall');
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: GalleryGrid(
                minWidth: 150,
                children: [
                  LayoutBuilder(
                    key: short,
                    builder: (context, constraints) =>
                        const SizedBox(height: 40),
                  ),
                  const CloudyProgress(key: progress, value: 0.5),
                  const SizedBox(key: tall, height: 90),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(short)).height, 90);
    expect(tester.getSize(find.byKey(progress)).height, 90);
    expect(tester.getSize(find.byKey(tall)).height, 90);
    expect(
      tester.getTopLeft(find.byKey(tall)).dy,
      tester.getTopLeft(find.byKey(short)).dy,
      reason: 'the three tiles share one row at 600 wide',
    );
  });

  testWidgets('a tile that grows later grows its whole row', (tester) async {
    tester.view.physicalSize = const Size(600, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final height = ValueNotifier<double>(40);
    addTearDown(height.dispose);
    const other = ValueKey('other');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: GalleryGrid(
            minWidth: 150,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: height,
                builder: (context, value, _) => SizedBox(height: value),
              ),
              const SizedBox(key: other, height: 60),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(other)).height, 60);
    height.value = 120;
    await tester.pump();
    expect(tester.getSize(find.byKey(other)).height, 120);
  });

  for (final window in [const Size(390, 844), const Size(1280, 900)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('at ${window.width.toInt()} wide and ${scale}x text the stat '
          'cards in a row share one height', (tester) async {
        tester.view.physicalSize = window;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(const GalleryApp());
        await _settle(tester);
        final entry = find.byKey(const ValueKey(('galleryEntry', 'data')));
        await tester.scrollUntilVisible(entry, 200);
        await tester.tap(entry);
        await _settle(tester);

        final cards = find.byType(CloudyStatCard, skipOffstage: false);
        expect(cards, findsNWidgets(4));
        final rows = <double, List<double>>{};
        for (final card in cards.evaluate()) {
          final rect = tester.getRect(find.byWidget(card.widget));
          rows.putIfAbsent(rect.top.roundToDouble(), () => []).add(rect.height);
        }
        expect(
          rows.values.any((heights) => heights.length > 1),
          isTrue,
          reason: 'some row holds two cards: $rows',
        );
        for (final heights in rows.values) {
          expect(
            heights.every((h) => (h - heights.first).abs() < 0.01),
            isTrue,
            reason: 'one row, unequal heights: $rows',
          );
        }
      });
    }
  }
}
