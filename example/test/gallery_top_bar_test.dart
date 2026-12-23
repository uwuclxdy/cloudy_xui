// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's family pages on a phone at large text: 320 and 360 dp wide,
// text at 2.0, every page's top bar (title, subtitle, the theme action, the
// CTA, the drawer's menu) gives way instead of overflowing. Only what the top
// bar's own file reports counts here; another family's report at this size
// is that family's.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _rigs = [
  'phone',
  'check',
  'bars',
  'overlays',
  'panels',
  'controls',
  'alert',
];

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

List<String> _entries(WidgetTester tester) => tester
    .widgetList(
      find.byWidgetPredicate((w) {
        final key = w.key;
        return key is ValueKey<(String, String)> &&
            key.value.$1 == 'galleryEntry';
      }, skipOffstage: false),
    )
    .map((w) => (w.key! as ValueKey<(String, String)>).value.$2)
    .toList();

/// A fixed settle window: a page may hold a running spinner.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  for (final width in [320.0, 360.0]) {
    testWidgets('$width dp at 2.0x: no page reports an overflow from the top '
        'bar', (tester) async {
      tester.view
        ..physicalSize = Size(width, 780)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final reports = <String>[];
      final pages = <String>[];
      final saved = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.toString();
        if (text.contains('lib/src/top_bar.dart')) {
          final page = pages.lastOrNull ?? 'home';
          reports.add('$page: ${details.exceptionAsString()}');
        }
      };
      try {
        await tester.pumpWidget(const GalleryApp());
        await _settle(tester);
        final ids = _entries(tester).where((id) => !_rigs.contains(id));
        for (final id in ids) {
          pages.add(id);
          await tester.scrollUntilVisible(_entry(id), 200);
          await tester.tap(_entry(id));
          await _settle(tester);
          expect(find.byType(CloudyTopBar), findsOneWidget, reason: id);
          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          navigator.pop();
          await _settle(tester);
          if (_entry(id).evaluate().isEmpty) {
            // an open popover claimed the pop: the next back pops the page
            navigator.pop();
            await _settle(tester);
          }
        }
      } finally {
        FlutterError.onError = saved;
      }
      expect(pages, [
        'data',
        'forms',
        'navigation',
        'content',
        'surfaces',
        'foundations',
      ]);
      expect(reports, isEmpty);
    });
  }
}
