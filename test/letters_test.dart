// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The letters in a pill, a pick and a button stand half way between its edges,
// as they are drawn: the line they are set in has more room under them than
// over them, and a pill shows it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const double _ratio = 8;

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('capitals stand in the middle of what holds them at $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = _ratio;
      addTearDown(tester.view.reset);
      final holders = <String, Widget>{
        'a pill': const CloudyTag('HH'),
        'a pill to press': CloudyTag('HH', onTap: () {}),
        'a small button': CloudyButton(
          label: 'HH',
          size: CloudyButtonSize.sm,
          onPressed: () {},
        ),
        'a button': CloudyButton(label: 'HH', onPressed: () {}),
        'a pick': CloudySegmented(
          segments: const ['HH'],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: child!,
          ),
          home: Scaffold(
            body: Row(
              children: [
                for (final MapEntry(:key, :value) in holders.entries)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: KeyedSubtree(key: ValueKey(key), child: value),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final name in holders.keys) {
        final holder = find.byKey(ValueKey(name));
        final text = tester.getRect(
          find.descendant(of: holder, matching: find.text('HH')),
        );
        expect(
          await _middle(tester, text) - tester.getRect(holder).center.dy,
          inInclusiveRange(-0.35, 0.35),
          reason: name,
        );
      }
    });
  }
}

/// Half way down the letters drawn in [area].
Future<double> _middle(WidgetTester tester, Rect area) async {
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  final rows = <int>[];
  await tester.runAsync(() async {
    final image = await layer.toImage(
      Rect.fromLTRB(
        area.left * _ratio,
        area.top * _ratio,
        area.right * _ratio,
        area.bottom * _ratio,
      ),
    );
    final bytes = (await image.toByteData())!;
    int at(int x, int y) => bytes.getUint8((y * image.width + x) * 4);
    final ground = at(0, 0);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if ((at(x, y) - ground).abs() < 60) continue;
        rows.add(y);
        break;
      }
    }
    image.dispose();
  });
  return area.top + (rows.first + rows.last + 1) / 2 / _ratio;
}
