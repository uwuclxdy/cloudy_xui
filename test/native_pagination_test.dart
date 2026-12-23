// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ pager: prev, next and every page are Apple's buttons; prev and
// next at Apple's medium size, the current page the fill tier and selected for
// VoiceOver, the rest primary. Everywhere else the pager stays the package's
// own.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 600, child: child)),
);

Widget _pager({int page = 2, ValueChanged<int>? onPageChanged}) =>
    CloudyPagination(
      page: page,
      pageSize: 5,
      total: 12,
      noun: 'services',
      onPageChanged: onPageChanged ?? (_) {},
    );

/// Every page button's latest description, keyed by its title: its creation
/// params overlaid by every update it sent.
Map<Object?, Map<Object?, Object?>> _pages(GlassNative native) {
  final byTitle = <Object?, Map<Object?, Object?>>{};
  for (final p in [
    ...?native.barCreated[_control],
    ...?native.barUpdates[_control],
  ]) {
    if (p['title'] == null) continue;
    byTitle[p['title']] = {...?byTitle[p['title']], ...p};
  }
  return byTitle;
}

/// Whether each node, by its label, reads selected.
Map<String, bool> _selected(List<String> labels) => {
  for (final label in labels)
    label:
        find.semantics
            .byLabel(label)
            .evaluate()
            .single
            .getSemanticsData()
            .flagsCollection
            .isSelected ==
        Tristate.isTrue,
};

const List<String> _strip = [
  'Previous page',
  'Page 1',
  'Page 2',
  'Page 3',
  'Next page',
];

/// Renders the arrows' glyphs, which a native glyph button waits on before
/// its view is created, on the real clock.
Future<void> _glyphs(WidgetTester tester) => tester.runAsync(
  () => cloudyBarGlyphs([CloudyIcons.chevronLeft, CloudyIcons.chevronRight]),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "iOS with Liquid Glass: prev, next and every page are Apple's buttons",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(_app(_pager()));
      await tester.pumpAndSettle();
      final created = native.barCreated[_control]!;
      expect(created.map((p) => p['kind']).toSet(), {'button'});
      expect(created.map((p) => p['title']), [null, '1', '2', '3', null]);
      expect(created.first, containsPair('size', 'medium'));
      expect(created.last, containsPair('size', 'medium'));
      final pages = _pages(native);
      expect(
        {
          for (final n in [1, 2, 3]) n: pages['$n']!['style'],
        },
        {1: 'primary', 2: 'fill', 3: 'primary'},
      );
      expect(find.byType(UiKitView), findsNWidgets(5));
      final order = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((n) => n.label)
          .where(_strip.contains)
          .toList();
      expect(order, _strip);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "only the current page's node reads selected, and a page change moves "
    'it',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      var page = 2;
      late StateSetter setPage;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              setPage = setState;
              return _pager(page: page);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_selected(_strip), {
        'Previous page': false,
        'Page 1': false,
        'Page 2': true,
        'Page 3': false,
        'Next page': false,
      });
      setPage(() => page = 3);
      await tester.pumpAndSettle();
      expect(_selected(_strip), {
        'Previous page': false,
        'Page 1': false,
        'Page 2': false,
        'Page 3': true,
        'Next page': false,
      });
      expect(_pages(native)['3'], containsPair('style', 'fill'));
      expect(_pages(native)['2'], containsPair('style', 'primary'));
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets("a plain button's node never reads selected", (tester) async {
    final semantics = tester.ensureSemantics();
    GlassNative(tester).install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    expect(
      find.semantics.byLabel('Save').evaluate().single,
      isSemantics(hasSelectedState: false, isSelected: false),
    );
    semantics.dispose();
  }, variant: _iOS);

  testWidgets('every other platform keeps the drawn pager', (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(_app(_pager()));
    await tester.pumpAndSettle();
    expect(native.barCreated[_control], isNull);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.text('2'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
