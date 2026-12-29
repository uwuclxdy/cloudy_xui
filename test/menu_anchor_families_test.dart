// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A menu goes round one control: the open state follows a control that is
// swapped for another, and a second one beside it is refused.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart' show tabItems;
import 'helpers/glass_native.dart';
import 'helpers/menu_anchor.dart';

const _both = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Widget _bar() =>
    CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {});

Widget _go() => CloudyButton(label: 'Go', onPressed: () {});

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 480, child: child)),
  ),
);

/// Installs the native fake and renders the bar's glyphs, which the iOS 26+ bar
/// waits for before it goes to native.
Future<GlassNative> _ready(WidgetTester tester) async {
  final native = GlassNative(tester)..install();
  await tester.runAsync(
    () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
  );
  return native;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "Apple's button swapped for a drawn checkbox: the open state on the merged "
    'node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(_app(menuAround(_go())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        _app(menuAround(Checkbox(value: false, onChanged: (_) {}))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSemantics(find.byType(Checkbox)),
        isSemantics(hasExpandedState: true, hasTapAction: true),
      );
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('a bar beside a button is refused each time it comes back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _ready(tester);
    Widget column({required bool bar}) => _app(
      menuAround(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [if (bar) _bar(), _go()],
        ),
      ),
    );
    for (final bar in [true, false, true]) {
      await tester.pumpWidget(column(bar: bar));
      await tester.pumpAndSettle();
      expect(tester.takeException(), bar ? refusesAnchor : isNull);
    }
    semantics.dispose();
  }, variant: _both);
}
