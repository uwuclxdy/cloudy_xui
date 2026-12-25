// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The corners the content families draw: 12 for the small shapes, 20 for what
// holds others. Every expected number is written by hand, never read back
// from the package's own steps.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/cut_side.dart' show CloudyCutGround;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const ValueKey<String> _boundary = ValueKey('corners-boundary');

/// Every corner radius below [root], and [root]'s own, that a box, a clip
/// or the select's outline draws: zero corners and pills left out.
Set<double> _corners(WidgetTester tester, Finder root) {
  final found = <double>{};
  void add(BorderRadiusGeometry? radius) {
    if (radius == null) return;
    final r = radius.resolve(TextDirection.ltr);
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      if (c.x > 0 && c.x < 100) found.add(c.x);
    }
  }

  void decoration(Decoration? d) {
    if (d is BoxDecoration) add(d.borderRadius);
    if (d is ShapeDecoration && d.shape is RoundedRectangleBorder) {
      add((d.shape as RoundedRectangleBorder).borderRadius);
    }
  }

  final all = find.descendant(
    of: root,
    matching: find.byWidgetPredicate((_) => true),
  );
  for (final e in [...root.evaluate(), ...all.evaluate()]) {
    final w = e.widget;
    if (w is Container) {
      decoration(w.decoration);
      decoration(w.foregroundDecoration);
    } else if (w is DecoratedBox) {
      decoration(w.decoration);
    } else if (w is ClipRRect) {
      add(w.borderRadius);
    } else if (w is CloudyCutGround) {
      add(w.corners);
    }
  }
  return found;
}

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => RepaintBoundary(key: _boundary, child: child),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: Padding(padding: const EdgeInsets.all(40), child: child),
    ),
  ),
);

/// The families that draw their corners as a decoration, and which ones.
final List<(String, Widget, Set<double>)> _families = [
  ('image placeholder', const CloudyImagePlaceholder(label: 'Hero'), {20, 14}),
  // Three tenths of its side.
  ('brand mark', const CloudySona(), {9.6}),
  ('swatch', const CloudySwatch(color: Color(0xFF68BBEF)), {14}),
  ('log view', const CloudyLogView(text: 'line'), {20}),
  ('code head', const CloudyCodeHead(fileName: 'a.dart'), {20}),
];

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('every family draws the new ladder', () {
    for (final (name, widget, expected) in _families) {
      testWidgets(
        name,
        (tester) async {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
          await tester.pumpWidget(
            _app(KeyedSubtree(key: const ValueKey('family'), child: widget)),
          );
          await tester.pumpAndSettle();
          expect(
            _corners(tester, find.byKey(const ValueKey('family'))),
            expected,
          );
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }),
      );
    }
  });
}
