// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native button's size before its own report: derived from the
// metrics native measures inside the launch probe and the button's own
// content, so a button's first frame already holds what UIKit draws, and each
// button's size follows its own title, glyph and loading state.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart' show CloudySelectableButton;
import 'package:cloudy_xui/src/glass.dart'
    show cloudyControlMetrics, cloudyMeasuredButtonMetrics;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/pixel_grid.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Native's measure of Apple's three sizes, as real native always sends them,
/// the medium one in round numbers: every shape's width less its title, and
/// the title's font.
final Map<String, Object?> _metrics = {
  ...cloudyMeasuredButtonMetrics,
  'medium': {
    'font': 14.0,
    'title': {'width': 24.0, 'height': 32.0},
    'glyphTitle': {'width': 44.0, 'height': 34.0},
    'spinnerTitle': {'width': 45.0, 'height': 35.0},
    'glyph': {'width': 44.0, 'height': 44.0},
  },
};

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

/// The title as the oracle lays it out: Onest 500 at the font native
/// reported, no text scale, as its own Text widget.
Widget _oracle(String title) => Text(
  title,
  key: ValueKey(('oracle', title)),
  textScaler: TextScaler.noScaling,
  style: CloudyType.base.copyWith(fontSize: 14, fontWeight: CloudyType.w500),
);

double _oracleWidth(WidgetTester tester, String title) =>
    tester.getSize(find.byKey(ValueKey(('oracle', title)))).width;

/// The first frame of a screen mounting after the app's first frame, the
/// probe answered and the button already measured (an earlier screen showed
/// one).
Future<void> _later(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(_app(CloudyButton(label: 'Home', onPressed: () {})));
  final support = CloudyGlassSupport.instance;
  await tester.pumpAndSettle();
  expect(support.available, isTrue);
  expect(cloudyControlMetrics, contains('button'));
  await tester.pumpWidget(_app(screen));
}

Size _button(WidgetTester tester, String key) =>
    tester.getSize(find.byKey(ValueKey(key)));

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "the first frame lays a titled button out at UIKit's measured size",
    (tester) async {
      GlassNative(tester)
        ..buttonMetrics = _metrics
        ..install();
      await _later(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(
              key: const ValueKey('save'),
              label: 'Save',
              onPressed: () {},
            ),
            _oracle('Save'),
          ],
        ),
      );
      expect(
        _button(tester, 'save'),
        Size(onPixelGrid(24 + _oracleWidth(tester, 'Save')), 32),
      );
    },
    variant: _iOS,
  );

  testWidgets(
    "a later button takes its own content's size, never another button's "
    'report',
    (tester) async {
      final native = GlassNative(tester)
        ..buttonMetrics = _metrics
        ..install();
      Widget buttons({required bool second}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CloudyButton(key: const ValueKey('a'), label: 'A', onPressed: () {}),
          if (second)
            CloudyButton(
              key: const ValueKey('b'),
              label: 'Deploy now',
              onPressed: () {},
            ),
          _oracle('Deploy now'),
        ],
      );
      await _later(tester, buttons(second: false));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 71.0, 'height': 28.0});
      await tester.pump();
      expect(_button(tester, 'a'), const Size(71, 28));
      await tester.pumpWidget(_app(buttons(second: true)));
      expect(
        _button(tester, 'b'),
        Size(onPixelGrid(24 + _oracleWidth(tester, 'Deploy now')), 32),
      );
    },
    variant: _iOS,
  );

  testWidgets('a new title lays out at its own size on the same frame', (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..buttonMetrics = _metrics
      ..install();
    Widget button(String label) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CloudyButton(key: const ValueKey('b'), label: label, onPressed: () {}),
        _oracle('Saved changes'),
      ],
    );
    await _later(tester, button('Save'));
    await tester.pumpAndSettle();
    await native.barEvent(_control, 'size', {'width': 60.0, 'height': 32.0});
    await tester.pump();
    await tester.pumpWidget(_app(button('Saved changes')));
    expect(
      _button(tester, 'b'),
      Size(onPixelGrid(24 + _oracleWidth(tester, 'Saved changes')), 32),
    );
  }, variant: _iOS);

  testWidgets(
    "a glyph button takes the glyph's shape, a loading one included",
    (tester) async {
      GlassNative(tester)
        ..buttonMetrics = _metrics
        ..install();
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.copy]));
      await _later(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(
              key: const ValueKey('icon'),
              icon: CloudyIcons.copy,
              semanticLabel: 'Copy',
              loading: true,
              onPressed: () {},
            ),
            CloudyButton(
              key: const ValueKey('both'),
              label: 'Copy',
              icon: CloudyIcons.copy,
              loading: true,
              onPressed: () {},
            ),
            CloudyButton(
              key: const ValueKey('busy'),
              label: 'Copy',
              loading: true,
              onPressed: () {},
            ),
            _oracle('Copy'),
          ],
        ),
      );
      final title = _oracleWidth(tester, 'Copy');
      expect(_button(tester, 'icon'), const Size(44, 44));
      expect(_button(tester, 'both'), Size(onPixelGrid(44 + title), 34));
      expect(_button(tester, 'busy'), Size(onPixelGrid(45 + title), 35));
    },
    variant: _iOS,
  );

  testWidgets(
    'malformed metrics are reported; a button waits for its own report',
    (tester) async {
      final native = GlassNative(tester)
        ..buttonMetrics = {
          'medium': {'font': '14'},
        }
        ..install();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(
        _app(
          CloudyButton(
            key: const ValueKey('b'),
            label: 'Save',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(_button(tester, 'b'), Size.zero);
      expect(errors, hasLength(1));
      expect(errors.single.library, 'cloudy_xui');
      expect(errors.single.exception, isA<FormatException>());
      expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
      await native.barEvent(_control, 'size', {'width': 70.0, 'height': 32.0});
      await tester.pump();
      expect(_button(tester, 'b'), const Size(70, 32));
    },
    variant: _iOS,
  );

  testWidgets(
    'metrics missing a whole size are reported once; a button of that size '
    'waits for its own report',
    (tester) async {
      final native = GlassNative(tester)
        ..buttonMetrics = {
          for (final MapEntry(:key, :value)
              in cloudyMeasuredButtonMetrics.entries)
            if (key != 'large') key: value,
        }
        ..install();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(
        _app(
          CloudyButton(
            key: const ValueKey('b'),
            label: 'Save',
            size: CloudyButtonSize.lg,
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(errors.single.library, 'cloudy_xui');
      expect(errors.single.exception, isA<FormatException>());
      expect(_button(tester, 'b'), Size.zero);
      await native.barEvent(_control, 'size', {'width': 90.0, 'height': 50.0});
      await tester.pump();
      expect(_button(tester, 'b'), const Size(90, 50));
    },
    variant: _iOS,
  );

  testWidgets(
    "a plain button and the pager's page both keep UIKit's width under "
    'their height',
    (tester) async {
      final narrow = {
        ...cloudyMeasuredButtonMetrics,
        'medium': {
          'font': 14.0,
          'title': {'width': 4.0, 'height': 32.0},
          'glyphTitle': {'width': 44.0, 'height': 34.0},
          'spinnerTitle': {'width': 45.0, 'height': 35.0},
          'glyph': {'width': 44.0, 'height': 44.0},
        },
      };
      final native = GlassNative(tester)
        ..buttonMetrics = narrow
        ..install();
      await _later(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(
              key: const ValueKey('plain'),
              label: '1',
              onPressed: () {},
            ),
            CloudySelectableButton(
              key: const ValueKey('page'),
              label: '1',
              selected: true,
              onPressed: () {},
            ),
            _oracle('1'),
          ],
        ),
      );
      final title = _oracleWidth(tester, '1');
      expect(4 + title, lessThan(32));
      expect(_button(tester, 'plain'), Size(onPixelGrid(4 + title), 32));
      expect(_button(tester, 'page'), Size(onPixelGrid(4 + title), 32));
      expect(
        native.barCreated[_control]!.where((p) => p.containsKey('square')),
        isEmpty,
      );
    },
    variant: _iOS,
  );

  testWidgets('a drag starting on the button stays with what it sits in', (
    tester,
  ) async {
    GlassNative(tester)
      ..buttonMetrics = _metrics
      ..install();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () {})),
    );
    await tester.pumpAndSettle();
    final view = tester.widget<UiKitView>(find.byType(UiKitView));
    expect(view.gestureRecognizers, isEmpty);
  }, variant: _iOS);
  group("the launch probe's metrics", () {
    testWidgets('an app showing no button asks native nothing past the probe', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isTrue);
      expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
    }, variant: _iOS);

    testWidgets(
      'the first button mounting after the first frame lays out at the '
      "probe's metrics on its own first frame, native asked nothing more",
      (tester) async {
        final native = GlassNative(tester)
          ..buttonMetrics = _metrics
          ..install();
        await tester.pumpWidget(
          _app(
            CloudyToggle(
              value: true,
              onChanged: (_) {},
              semanticLabel: 'Wi-Fi',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(CloudyGlassSupport.instance.available, isTrue);
        await tester.pumpWidget(
          _app(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(
                  key: const ValueKey('b'),
                  label: 'Save',
                  onPressed: () {},
                ),
                _oracle('Save'),
              ],
            ),
          ),
        );
        expect(
          _button(tester, 'b'),
          Size(onPixelGrid(24 + _oracleWidth(tester, 'Save')), 32),
        );
        await tester.pumpAndSettle();
        expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
      },
      variant: _iOS,
    );

    testWidgets(
      'iOS without Liquid Glass sends no metrics and reports nothing',
      (tester) async {
        GlassNative(tester)
          ..support = {'available': false, 'reduceTransparency': false}
          ..buttonMetrics = null
          ..install();
        final errors = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previous);
        await tester.pumpWidget(
          _app(CloudyButton(label: 'Save', onPressed: () {})),
        );
        await tester.pumpAndSettle();
        FlutterError.onError = previous;
        expect(errors, isEmpty);
        expect(find.text('Save'), findsOneWidget);
      },
      variant: _iOS,
    );

    testWidgets(
      'a button on the first screen holds the first frame until the probe '
      'lands, then lays out at its metrics, native asked once',
      (tester) async {
        final native = GlassNative(tester)
          ..buttonMetrics = _metrics
          ..supportGate = Completer<void>()
          ..install();
        tester.binding.resetFirstFrameSent();
        await tester.pumpWidget(
          _app(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(
                  key: const ValueKey('a'),
                  label: 'Save',
                  onPressed: () {},
                ),
                CloudyButton(
                  key: const ValueKey('b'),
                  label: 'Cancel',
                  onPressed: () {},
                ),
                _oracle('Save'),
              ],
            ),
          ),
        );
        expect(tester.binding.sendFramesToEngine, isFalse);
        native.supportGate!.complete();
        await tester.pump();
        await tester.pump();
        expect(tester.binding.sendFramesToEngine, isTrue);
        expect(
          _button(tester, 'a'),
          Size(onPixelGrid(24 + _oracleWidth(tester, 'Save')), 32),
        );
        expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
      },
      variant: _iOS,
    );

    testWidgets(
      'no metrics in the probe reply: reported once, the first frame goes out '
      'once the probe lands, and the button lays out at its own report',
      (tester) async {
        final native = GlassNative(tester)
          ..buttonMetrics = null
          ..install();
        final errors = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previous);
        tester.binding.resetFirstFrameSent();
        await tester.pumpWidget(
          _app(
            CloudyButton(
              key: const ValueKey('b'),
              label: 'Save',
              onPressed: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));
        expect(errors, hasLength(1));
        expect(errors.single.library, 'cloudy_xui');
        expect(errors.single.exception, isA<FormatException>());
        await tester.pump();
        expect(tester.binding.sendFramesToEngine, isTrue);
        await tester.pumpAndSettle();
        expect(native.supportCalls.map((c) => c.method), ['glassSupport']);
        FlutterError.onError = previous;
        expect(errors, hasLength(1));
        await native.barEvent(_control, 'size', {
          'width': 70.0,
          'height': 32.0,
        });
        await tester.pump();
        expect(_button(tester, 'b'), const Size(70, 32));
      },
      variant: _iOS,
    );
  });
}
