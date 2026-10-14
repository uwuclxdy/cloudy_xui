// The iOS 26+ pager (cloudy's pick 2026-10-14, "all native"): prev, next and
// every page are Apple's buttons; prev and next at Apple's medium size, the
// current page the fill tier and selected for VoiceOver, the rest primary.
// Everywhere else the pager stays the package's own.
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

/// Every native control's latest description, in creation order, keyed by
/// its accessibility label: its creation params overlaid by every update it
/// sent.
Map<Object?, Map<Object?, Object?>> _controls(GlassNative native) {
  final byLabel = <Object?, Map<Object?, Object?>>{};
  for (final p in [
    ...?native.barCreated[_control],
    ...?native.barUpdates[_control],
  ]) {
    byLabel[p['label']] = {...?byLabel[p['label']], ...p};
  }
  return byLabel;
}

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
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(_app(_pager()));
      await tester.pumpAndSettle();
      final controls = _controls(native);
      expect(controls.keys, [
        'Previous page',
        'Page 1',
        'Page 2',
        'Page 3',
        'Next page',
      ]);
      expect(controls.values.map((p) => p['kind']).toSet(), {'button'});
      expect(controls['Previous page'], containsPair('size', 'medium'));
      expect(controls['Next page'], containsPair('size', 'medium'));
      expect(
        {
          for (final n in [1, 2, 3]) n: controls['Page $n']!['title'],
        },
        {1: '1', 2: '2', 3: '3'},
      );
      expect(
        {
          for (final n in [1, 2, 3]) n: controls['Page $n']!['style'],
        },
        {1: 'primary', 2: 'fill', 3: 'primary'},
      );
      expect(find.byType(UiKitView), findsNWidgets(5));
    },
    variant: _iOS,
  );

  testWidgets(
    'only the current page reaches native as selected, and a page change '
    'moves it',
    (tester) async {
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
      Map<Object?, Object?> selected() => {
        for (final MapEntry(:key, :value) in _controls(native).entries)
          key: value['selected'],
      };
      expect(selected(), {
        'Previous page': false,
        'Page 1': false,
        'Page 2': true,
        'Page 3': false,
        'Next page': false,
      });
      setPage(() => page = 3);
      await tester.pumpAndSettle();
      expect(selected(), {
        'Previous page': false,
        'Page 1': false,
        'Page 2': false,
        'Page 3': true,
        'Next page': false,
      });
      expect(_controls(native)['Page 3'], containsPair('style', 'fill'));
      expect(_controls(native)['Page 2'], containsPair('style', 'primary'));
    },
    variant: _iOS,
  );

  testWidgets('a plain button never reaches native as selected', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    expect(native.bar(_control), containsPair('selected', false));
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
