// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls page's settings card at 393: "Row environment" wraps its
// select in the app's own widget, and the row still pairs with its text at
// 56, the select at the row's end, as the bare select row under it does.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the row environment row at 393 is 56 with its select at the '
      'end', (tester) async {
    tester.view
      ..physicalSize = const Size(393 * 3, 852 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ControlsApp(selectsFirst: true));
    await tester.pump(const Duration(seconds: 1));
    final label = find.text('Row environment');
    await tester.ensureVisible(label);
    await tester.pump(const Duration(seconds: 1));
    final row = find.ancestor(
      of: label,
      matching: find.byType(CloudySettingRow),
    );
    final surface = find.ancestor(
      of: label,
      matching: find.byKey(const ValueKey('cloudySettingSurface')),
    );
    final trigger = find.descendant(
      of: row,
      matching: find.byKey(const ValueKey('cloudySelectTriggerBox')),
    );
    final box = tester.getRect(surface);
    expect(box.height, 56);
    final triggerBox = tester.getRect(trigger);
    expect(box.right - triggerBox.right, closeTo(20, 0.01));
    expect(triggerBox.center.dy, closeTo(box.center.dy, 0.5));
  });
}
