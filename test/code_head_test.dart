// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The strip over code: whatever room it gets, the file's own name is the last
// thing to go, nothing overflows, and a screen reader hears all of it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_head.dart' show RenderCloudyHeadWords;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _path = '/srv/mira/shop/lib/settings/settings_page.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required double width,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildCloudyTheme(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: direction,
        child: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  ),
);

String _drawn(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderCloudyHeadWords>().single.drawn;

void main() {
  testWidgets('a path is cut from its front, folder by folder, then the name '
      'from its own front', (tester) async {
    for (final (width, drawn) in [
      (400.0, _path),
      (268.0, '…/shop/lib/settings/settings_page.dart'),
      (218.0, '…/settings/settings_page.dart'),
      (168.0, '…/settings_page.dart'),
      (98.0, '…page.dart'),
    ]) {
      await _pump(tester, const CloudyCodeHead(fileName: _path), width: width);
      expect(_drawn(tester), drawn, reason: '$width wide');
    }
  });

  testWidgets('in any room both parts are heard whole and nothing overflows', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final width in [60.0, 90.0, 140.0, 200.0, 360.0]) {
          final reason = '$width at $scale, ${direction.name}';
          await _pump(
            tester,
            const CloudyCodeHead(fileName: _path, language: 'Lines 12 to 40'),
            width: width,
            scale: scale,
            direction: direction,
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(
            [
              for (final node
                  in tester.semantics.simulatedAccessibilityTraversal())
                node.label,
            ],
            ['$_path\nLines 12 to 40'],
            reason: reason,
          );
        }
      }
    }
    handle.dispose();
  });

  testWidgets('it sizes by intrinsics and dry layout as it lays out', (
    tester,
  ) async {
    for (final head in const [
      CloudyCodeHead(fileName: _path, language: 'dart'),
      CloudyCodeHead(fileName: _path),
      CloudyCodeHead(language: 'dart'),
    ]) {
      // Past the strip's least height, which would hide a wrong one.
      await _pump(tester, head, width: 260, scale: 3);
      final free = tester.getSize(find.byWidget(head));
      await _pump(tester, IntrinsicHeight(child: head), width: 260, scale: 3);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byWidget(head)), free);
    }
  });
}
