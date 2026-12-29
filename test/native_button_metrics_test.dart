// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native button's estimate before its own report reads every
// part of the metrics native measures: the title font (which carries the
// user's text size), each shape at each of Apple's sizes, and the metrics
// native sends again after a text size change.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart'
    show
        cloudyMeasuredButtonMetrics,
        cloudyMeasuredSegmentedMetrics,
        cloudyMeasuredSelectMetrics;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/pixel_grid.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Apple's buttons at a larger text size, the medium one's title in Onest
/// at 17.
final Map<String, Object?> _large = {
  ...cloudyMeasuredButtonMetrics,
  'medium': {
    'font': 17.0,
    'title': {'width': 30.0, 'height': 38.0},
    'glyphTitle': {'width': 58.0, 'height': 40.0},
    'spinnerTitle': {'width': 58.0, 'height': 40.0},
    'glyph': {'width': 48.0, 'height': 48.0},
  },
};

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

/// The title as the oracle lays it out: Onest 500 at [font], no text scale.
Widget _oracle(String title, double font) => Text(
  title,
  key: ValueKey(('oracle', title)),
  textScaler: TextScaler.noScaling,
  style: CloudyType.reading.copyWith(
    fontSize: font,
    fontWeight: CloudyType.w500,
  ),
);

Widget _screen(String title, double font) => _app(
  Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyButton(key: const ValueKey('b'), label: title, onPressed: () {}),
      _oracle(title, font),
    ],
  ),
);

/// A first screen showing no button, whose switch starts the probe.
Widget _launch() =>
    _app(CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'));

Size _button(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('b')));

double _oracleWidth(WidgetTester tester, String title) =>
    tester.getSize(find.byKey(ValueKey(('oracle', title)))).width;

Future<void> _nativeSends(WidgetTester tester, String method, Object? args) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'cloudy_xui',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );

/// Collects every error the package reports until the test ends.
List<FlutterErrorDetails> _reported() {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);
  return errors;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets("the title's width is measured in the font native reports", (
    tester,
  ) async {
    GlassNative(tester)
      ..buttonMetrics = _large
      ..install();
    await tester.pumpWidget(_screen('Deploy now', 17));
    await tester.pumpAndSettle();
    expect(
      _button(tester),
      Size(onPixelGrid(30 + _oracleWidth(tester, 'Deploy now')), 38),
    );
  }, variant: _iOS);

  for (final (missing, metrics) in [
    (
      'font',
      {
        ...cloudyMeasuredButtonMetrics,
        'medium': {
          'title': {'width': 24.0, 'height': 32.0},
          'glyphTitle': {'width': 44.0, 'height': 34.0},
          'spinnerTitle': {'width': 45.0, 'height': 35.0},
          'glyph': {'width': 44.0, 'height': 44.0},
        },
      },
    ),
    (
      'a shape',
      {
        ...cloudyMeasuredButtonMetrics,
        'medium': {
          'font': 14.0,
          'title': {'width': 24.0, 'height': 32.0},
          'glyphTitle': {'width': 44.0, 'height': 34.0},
          'glyph': {'width': 44.0, 'height': 44.0},
        },
      },
    ),
  ]) {
    testWidgets(
      'metrics missing $missing are reported once; the button waits for its '
      'own report',
      (tester) async {
        final native = GlassNative(tester)
          ..buttonMetrics = metrics
          ..install();
        final errors = _reported();
        await tester.pumpWidget(_screen('Save', 14));
        await tester.pumpAndSettle();
        expect(errors, hasLength(1));
        expect(errors.single.library, 'cloudy_xui');
        expect(errors.single.exception, isA<FormatException>());
        expect(_button(tester), Size.zero);
        await native.barEvent(_control, 'size', {
          'width': 70.0,
          'height': 32.0,
        });
        await tester.pump();
        expect(_button(tester), const Size(70, 32));
      },
      variant: _iOS,
    );
  }

  testWidgets(
    'after a text size change a new button lays out at the metrics native '
    'sends again',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(_launch());
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isTrue);
      await _nativeSends(tester, 'metrics', {
        'button': _large,
        'segmented': cloudyMeasuredSegmentedMetrics,
        'select': cloudyMeasuredSelectMetrics,
      });
      await tester.pumpWidget(_screen('Deploy now', 17));
      await tester.pumpAndSettle();
      expect(
        _button(tester),
        Size(onPixelGrid(30 + _oracleWidth(tester, 'Deploy now')), 38),
      );
    },
    variant: _iOS,
  );

  testWidgets(
    'malformed metrics native sends again are reported once and change '
    'nothing',
    (tester) async {
      GlassNative(tester).install();
      final errors = _reported();
      await tester.pumpWidget(_launch());
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isTrue);
      await _nativeSends(tester, 'metrics', {
        'button': {
          ...cloudyMeasuredButtonMetrics,
          'medium': {'font': 17.0},
        },
        'segmented': cloudyMeasuredSegmentedMetrics,
        'select': cloudyMeasuredSelectMetrics,
      });
      await tester.pumpWidget(_screen('Save', 14));
      await tester.pumpAndSettle();
      expect(errors, hasLength(1));
      expect(errors.single.exception, isA<FormatException>());
      final measured =
          GlassNative.measuredButtonMetrics['medium']! as Map<String, Object?>;
      final title = measured['title']! as Map<String, Object?>;
      expect(
        _button(tester),
        Size(
          onPixelGrid(
            (title['width']! as double) + _oracleWidth(tester, 'Save'),
          ),
          title['height']! as double,
        ),
      );
    },
    variant: _iOS,
  );
}
