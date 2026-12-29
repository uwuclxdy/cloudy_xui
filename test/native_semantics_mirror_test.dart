// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the iOS 26+ native controls' own Flutter nodes read: a slider reads
// the string it draws and steps a tenth of its range, on the slider's step
// grid; a progress bar reads
// the percent UIKit's hidden element reads on the iOS 27.0 simulator (lldb
// on standalone controls), scaled in float32 and rounded half to even; the
// segments' button trait with the picked one selected. The bar is no live
// region: neither the drawn bar nor Apple's announces itself.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'slider': {'width': null, 'height': 34.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 300, child: child)),
  ),
);

GlassNative _native(WidgetTester tester) => GlassNative(tester)
  ..support = Map.of(_measured)
  ..install();

SemanticsNode _slider() =>
    find.semantics.byFlag(SemanticsFlag.isSlider).evaluate().single;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  // The readout the slider draws: the value, and the value after
  // accessibilityIncrement and accessibilityDecrement.
  for (final (value, min, max, reads, up, down) in [
    (12.5, 0.0, 100.0, '12.5', 22.5, 2.5),
    (13.5, 0.0, 100.0, '13.5', 23.5, 3.5),
    (29.5, 0.0, 100.0, '29.5', 39.5, 19.5),
    (57.5, 0.0, 100.0, '57.5', 67.5, 47.5),
    (3.0, 0.0, 5.0, '3.0', 3.5, 2.5),
    (0.0, -10.0, 10.0, '0.0', 2.0, -2.0),
    (99.5, 0.0, 100.0, '99.5', 100.0, 89.5),
  ]) {
    testWidgets(
      "Apple's slider at $value of $min..$max reads $reads and steps to $up "
      'and $down',
      (tester) async {
        final semantics = tester.ensureSemantics();
        _native(tester);
        final heard = <double>[];
        await tester.pumpWidget(
          _app(
            CloudySlider(
              value: value,
              min: min,
              max: max,
              step: 0.5,
              onChanged: heard.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_slider().value, reads);
        tester.semantics
          ..increase(find.semantics.byFlag(SemanticsFlag.isSlider))
          ..decrease(find.semantics.byFlag(SemanticsFlag.isSlider));
        expect(heard, [up, down]);
        semantics.dispose();
      },
      variant: _iOS,
    );
  }

  testWidgets(
    "Apple's slider at its top bound offers no step past it, its value and "
    'its action a pair',
    (tester) async {
      final semantics = tester.ensureSemantics();
      _native(tester);
      await tester.pumpWidget(
        _app(CloudySlider(value: 100, onChanged: (_) {})),
      );
      await tester.pumpAndSettle();
      expect(
        _slider(),
        isSemantics(
          value: '100',
          decreasedValue: '90',
          hasIncreaseAction: false,
          hasDecreaseAction: true,
        ),
      );
      expect(_slider().increasedValue, isEmpty);
      semantics.dispose();
    },
    variant: _iOS,
  );

  for (final (value, reads) in [
    (0.125, '12%'),
    (0.135, '14%'),
    (0.015, '2%'),
    (0.005, '0%'),
    (0.995, '100%'),
    (0.295, '29%'),
    (0.565, '56%'),
  ]) {
    testWidgets(
      "Apple's bar at $value reads $reads, as UIKit's, and is no live region",
      (tester) async {
        final semantics = tester.ensureSemantics();
        _native(tester);
        await tester.pumpWidget(
          _app(CloudyProgress(value: value, semanticLabel: 'Uploading')),
        );
        await tester.pumpAndSettle();
        expect(
          find.semantics.byLabel('Uploading').evaluate().single,
          isSemantics(value: reads, isLiveRegion: false),
        );
        semantics.dispose();
      },
      variant: _iOS,
    );
  }

  testWidgets(
    "each native segment reads as an enabled button, as UIKit's segments do, "
    'the picked one selected',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          CloudySegmented(
            segments: const ['Day', 'Week'],
            selectedIndex: 1,
            onSelected: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel('Day').evaluate().single,
        isSemantics(
          isButton: true,
          isSelected: false,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      expect(
        find.semantics.byLabel('Week').evaluate().single,
        isSemantics(
          isButton: true,
          isSelected: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a disabled native select's node reads not enabled and takes no tap",
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          const CloudySelect<String>(
            value: 'a',
            options: [
              CloudySelectOption(value: 'a', label: 'Alpha'),
              CloudySelectOption(value: 'b', label: 'Beta'),
            ],
            semanticLabel: 'Letter',
            onChanged: null,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel('Letter').evaluate().single,
        isSemantics(
          isButton: true,
          value: 'Alpha',
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );
      semantics.dispose();
    },
    variant: _iOS,
  );
}
