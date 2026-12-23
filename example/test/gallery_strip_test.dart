// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The content page's notice strips: the strip a switch row drives sits under
// a settings card's row, and flipping the row folds the strip away and
// brings it back.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps 50ms frames over [window], past every clock but a spinner's.
Future<void> _settle(
  WidgetTester tester, [
  Duration window = const Duration(seconds: 1),
]) async {
  for (
    var t = Duration.zero;
    t < window;
    t += const Duration(milliseconds: 50)
  ) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final Finder _strip = find.byWidgetPredicate(
  (w) => w is CloudyCallout && w.body == 'The canary stopped answering',
);

void main() {
  testWidgets('#26 a switch row in a settings card shows and folds the '
      'strip', (tester) async {
    await tester.pumpWidget(const GalleryApp());
    await _settle(tester);
    final entry = find.byKey(const ValueKey(('galleryEntry', 'content')));
    await tester.scrollUntilVisible(entry, 200);
    await tester.tap(entry);
    await _settle(tester);
    final row = find.widgetWithText(CloudySettingRow, 'Canary reachable');
    await tester.ensureVisible(row);
    await _settle(tester);
    expect(
      find.ancestor(of: row, matching: find.byType(CloudySettingsCard)),
      findsOneWidget,
    );
    expect(tester.widget<CloudyCallout>(_strip).strip, isTrue);
    expect(tester.widget<CloudyCallout>(_strip).shown, isTrue);
    expect(tester.getSize(_strip).height, greaterThan(0));
    await tester.tap(row);
    await _settle(tester);
    expect(tester.widget<CloudyCallout>(_strip).shown, isFalse);
    expect(tester.getSize(_strip).height, 0);
    await tester.tap(row);
    await _settle(tester);
    expect(tester.widget<CloudyCallout>(_strip).shown, isTrue);
    expect(tester.getSize(_strip).height, greaterThan(0));
  });
}
