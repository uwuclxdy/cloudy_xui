// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On iOS 26+ a switch setting row is Apple's switch beside the package's
// text, and on a phone's width a long label wraps beside it: the switch
// keeps its size at the row's trailing end, centred on the wrapped lines.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// The probe's reply on an iOS that measured the switch at launch.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

// Three lines at 390 wide, so the wrapped block reads apart from one line.
const _long =
    'Deploy every merged branch to the staging cluster before production, '
    'then to every canary region in turn, waiting for each one to report '
    'healthy';

final Finder _switch = find.byType(UiKitView);
final Finder _row = find.byType(CloudySettingRow);

void _noop(bool value) {}

/// The number of lines [text] lays out on: the distinct tops of its
/// selection boxes.
int _lines(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(find.text(text))
    .getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )
    .map((box) => box.top)
    .toSet()
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "Apple's switch: a long label wraps in a 390px window, the switch at the "
    'row end, centred on the lines',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);
      GlassNative(tester)
        ..support = _measured
        ..install();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: const Align(
            alignment: Alignment.topCenter,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(label: _long, value: true, onChanged: _noop),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_switch, findsOneWidget);
      final row = tester.getRect(_row);
      final text = tester.getRect(find.text(_long));
      final control = tester.getRect(_switch);
      expect(control.size, const Size(63, 28));
      expect(control.right, row.right - 20);
      expect(text.left, row.left + 20);
      // The web's touch grid: 12 between the text and the control.
      expect(text.right, lessThanOrEqualTo(control.left - 12));
      expect(_lines(tester, _long), greaterThanOrEqualTo(3));
      expect(control.center.dy, closeTo(text.center.dy, 0.5));
    },
    variant: _iOS,
  );
}
