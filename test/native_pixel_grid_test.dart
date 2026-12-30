// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A content-sized native control laid out ahead of its own report (an app
// setting the value in code, a new view) rounds its derived width up to the
// pixel grid of the screen its Flutter view is on, as UIKit rounds the
// control it draws: a box a third of a point short wrapped Apple's select
// title onto two lines on the iOS 27.0 simulator.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart'
    show cloudyMeasuredButtonMetrics, cloudyMeasuredSelectMetrics;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

enum _Env { production, staging }

const List<CloudySelectOption<_Env>> _options = [
  CloudySelectOption(value: _Env.production, label: 'Production'),
  CloudySelectOption(value: _Env.staging, label: 'Staging'),
];

const _control = 'cloudy_xui/control';
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

// The title as UIKit sets it: Onest at [font] and [weight], no tracking, no
// text scale.
Widget _oracle(String label, double font, FontWeight weight) => Text(
  label,
  key: ValueKey('oracle:$label'),
  textScaler: TextScaler.noScaling,
  style: CloudyType.reading.copyWith(fontSize: font, fontWeight: weight),
);

Widget _app(Widget control, Widget oracle) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [control, oracle],
      ),
    ),
  ),
);

double _oracleWidth(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('oracle:Staging'))).width;

double _selectExtent() =>
    (cloudyMeasuredSelectMetrics['title']! as Map<String, Object?>)['width']!
        as double;

double get _selectFont => cloudyMeasuredSelectMetrics['font']! as double;

// [width] sits on the 1/[scale] grid, at or past [unrounded], less than a
// pixel past it.
void _onGrid(double width, double unrounded, double scale) {
  final pixels = width * scale;
  expect((pixels - pixels.roundToDouble()).abs(), lessThan(1e-6));
  expect(width, greaterThanOrEqualTo(unrounded - 1e-9));
  expect(width - unrounded, lessThan(1 / scale));
}

Widget _select(_Env value) => _app(
  CloudySelect<_Env>(
    value: value,
    options: _options,
    onChanged: (_) {},
    semanticLabel: 'Environment',
  ),
  _oracle('Staging', _selectFont, CloudyType.w400),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final scale in [2.0, 3.0]) {
    testWidgets(
      "a value the app sets lays Apple's select out on the view's pixel "
      'grid (@${scale}x)',
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = scale;
        GlassNative(tester).install();
        await tester.pumpWidget(_select(_Env.production));
        await tester.pumpAndSettle();
        // A form reset: the app sets the value in code, so the box derives
        // before native reports.
        await tester.pumpWidget(_select(_Env.staging));
        await tester.pump();
        _onGrid(
          tester.getSize(find.byType(UiKitView)).width,
          _selectExtent() + _oracleWidth(tester),
          scale,
        );
      },
      variant: _iOS,
    );

    testWidgets(
      "Apple's button lays out on the view's pixel grid (@${scale}x)",
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = scale;
        GlassNative(tester).install();
        final medium =
            cloudyMeasuredButtonMetrics['medium']! as Map<String, Object?>;
        final title = medium['title']! as Map<String, Object?>;
        await tester.pumpWidget(
          _app(
            CloudyButton(label: 'Staging', onPressed: () {}),
            _oracle('Staging', medium['font']! as double, CloudyType.w500),
          ),
        );
        await tester.pumpAndSettle();
        _onGrid(
          tester.getSize(find.byType(UiKitView)).width,
          (title['width']! as double) + _oracleWidth(tester),
          scale,
        );
      },
      variant: _iOS,
    );
  }

  testWidgets(
    'a view moving to a screen of another scale re-derives a size native has '
    'not reported yet',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 3;
      GlassNative(tester).install();
      await tester.pumpWidget(_select(_Env.staging));
      await tester.pumpAndSettle();
      tester.view.devicePixelRatio = 2;
      await tester.pump();
      _onGrid(
        tester.getSize(find.byType(UiKitView)).width,
        _selectExtent() + _oracleWidth(tester),
        2,
      );
    },
    variant: _iOS,
  );

  testWidgets(
    'a view moving to a screen of another scale keeps the size native '
    'reported',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 3;
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_select(_Env.staging));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 95.0, 'height': 32.0});
      await tester.pump();
      tester.view.devicePixelRatio = 2;
      await tester.pump();
      expect(tester.getSize(find.byType(UiKitView)), const Size(95, 32));
    },
    variant: _iOS,
  );
}
