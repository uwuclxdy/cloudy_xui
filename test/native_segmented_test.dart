// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native segmented control's Flutter side: on iOS with Liquid
// Glass, CloudySegmented is Apple's UISegmentedControl in a
// `cloudy_xui/control` platform view, fed as data; everywhere else it stays the
// package's own.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const _segments = ['Day', 'Week', 'Month'];

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Center(child: child),
  );
}

Widget _segmented(
  int selected,
  ValueChanged<int> onSelected, {
  List<String> segments = _segments,
  Brightness brightness = Brightness.dark,
}) => _app(
  CloudySegmented(
    segments: segments,
    selectedIndex: selected,
    onSelected: onSelected,
  ),
  brightness: brightness,
);

/// Every `cloudy_xui/control` view Dart asked the platform to create.
int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "iOS with Liquid Glass: Apple's segmented control, fed the segments",
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_segmented(1, (_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final params = native.bar(_control);
      expect(params, containsPair('kind', 'segmented'));
      expect(params, containsPair('segments', _segments));
      expect(params, containsPair('value', 1));
      expect(params, containsPair('enabled', true));
      expect(params, containsPair('dark', true));
      expect(find.text('Week'), findsNothing);
    },
    variant: _iOS,
  );

  testWidgets("a pick on Apple's control calls onSelected once", (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final heard = <int>[];
    await tester.pumpWidget(_segmented(1, heard.add));
    await tester.pumpAndSettle();
    await native.barEvent(_control, 'changed', {'value': 2});
    await tester.pump();
    expect(heard, [2]);
  }, variant: _iOS);

  testWidgets('a pick outside the segments is reported, never heard', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final heard = <int>[];
    await tester.pumpWidget(_segmented(1, heard.add));
    await tester.pumpAndSettle();
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    final before = native.barUpdates[_control]?.length ?? 0;
    await native.barEvent(_control, 'changed', {'value': 3});
    await native.barEvent(_control, 'changed', {'value': -1});
    await tester.pump();
    FlutterError.onError = previous;
    expect(heard, isEmpty);
    expect(reported, hasLength(2));
    expect(reported.first.library, 'cloudy_xui');
    // Each refused report sends native back to the app's segment.
    expect(native.barUpdates[_control], hasLength(before + 2));
    expect(native.bar(_control)['value'], 1);
  }, variant: _iOS);

  testWidgets(
    'a new pick, new segments and a theme switch reach the live view, never '
    'a new one',
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_segmented(1, (_) {}));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_segmented(2, (_) {}));
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('value', 2));
      await tester.pumpWidget(
        _segmented(0, (_) {}, segments: const ['List', 'Grid']),
      );
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('segments', ['List', 'Grid']));
      expect(native.bar(_control), containsPair('value', 0));
      await tester.pumpWidget(
        _segmented(
          0,
          (_) {},
          segments: const ['List', 'Grid'],
          brightness: Brightness.light,
        ),
      );
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('dark', false));
      expect(_created(native), 1);
    },
    variant: _iOS,
  );

  testWidgets('iOS without Liquid Glass keeps the drawn control', (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..support = {'available': false, 'reduceTransparency': false}
      ..install();
    await tester.pumpWidget(_segmented(1, (_) {}));
    await tester.pumpAndSettle();
    expect(_created(native), 0);
    expect(find.text('Week'), findsOneWidget);
  }, variant: _iOS);

  testWidgets('Reduce Transparency on keeps the native control', (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..support = {'available': true, 'reduceTransparency': true}
      ..install();
    await tester.pumpWidget(_segmented(1, (_) {}));
    await tester.pumpAndSettle();
    expect(_created(native), 1);
  }, variant: _iOS);

  testWidgets('every other platform keeps the drawn control', (tester) async {
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(_segmented(1, (_) {}));
    await tester.pumpAndSettle();
    expect(_created(native), 0);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.text('Week'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
