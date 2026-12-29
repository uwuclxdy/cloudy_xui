// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How a page lands in the row it grew out of: as high as the row once it stands
// there, and nothing of the page is left by the time the row can be read.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Color _rowInk = Color(0xFF0000FF);
const Color _pageInk = Color(0xFFFF0000);

final GlobalKey _screen = GlobalKey();

void main() {
  testWidgets('a page that shuts is as high as its row where that stands, and '
      'shows none of its own once the row shows', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: MaterialApp(
          theme: buildCloudyTheme(),
          home: Builder(
            builder: (context) => ListView(
              children: [
                const SizedBox(height: 340),
                CloudyBlockRow.pressable(
                  id: 'row',
                  semanticLabel: 'Row',
                  onPressed: () => Navigator.push(
                    context,
                    CloudyPageRoute<void>(
                      from: 'row',
                      builder: (_) => CloudyScreen(
                        body: (_, _) => const ColoredBox(
                          color: _pageInk,
                          child: SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                  child: const ColoredBox(
                    color: _rowInk,
                    child: SizedBox(width: 300, height: 40),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(CloudyBlockRow));
    await tester.tapAt(row.center);
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();

    var landed = false;
    var crossed = false;
    for (var i = 1; ; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final cards = tester.layers.whereType<ClipRRectLayer>().toList();
      if (cards.isEmpty) break;
      final card = cards.last.clipRRect!.outerRect;
      if ((card.bottom - row.bottom).abs() < 1) {
        landed = true;
        expect(card.height, closeTo(row.height, 2), reason: 'picture $i');
      }
      late final ByteData bytes;
      await tester.runAsync(() async {
        final screen =
            _screen.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await screen.toImage();
        bytes = (await image.toByteData())!;
        image.dispose();
      });
      var (red, blue) = (0, 0);
      for (var y = card.top.ceil(); y < card.bottom.floor(); y++) {
        final at = (y.clamp(0, 799) * 400 + 200) * 4;
        final (r, b) = (bytes.getUint8(at), bytes.getUint8(at + 2));
        // The dark grounds are 20 to 30 bluer than red by themselves.
        if (r - b + 20 > red) red = r - b + 20;
        if (b - r - 30 > blue) blue = b - r - 30;
      }
      if (blue > 8) crossed = true;
      expect(red > 8 && blue > 8, isFalse, reason: '$i: both, $red $blue');
    }
    expect(landed && crossed, isTrue);
  });
}
