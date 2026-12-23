// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A segmented control is one control to a tooltip around it, its segments
// keeping a node each; on iOS 26+ Apple's control sizes from its own titles
// through the metrics native measures, sent again after a text size change.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart'
    show cloudyMeasuredButtonMetrics, cloudyMeasuredSelectMetrics;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const _short = ['Day', 'Week', 'Month'];
const _long = ['Yesterday', 'Last week', 'Last month'];

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _segmented(List<String> segments, {Key? key}) => CloudySegmented(
  key: key,
  segments: segments,
  selectedIndex: 1,
  onSelected: (_) {},
);

Size _size(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('s')));

Future<void> _nativeSends(WidgetTester tester, String method, Object? args) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'cloudy_xui',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'a tooltip around a drawn segmented control keeps a node per segment',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(CloudyTooltip(message: 'Pick a range', child: _segmented(_short))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Day')),
        isSemantics(label: 'Day', isSelected: false, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Week')),
        isSemantics(label: 'Week', isSelected: true, hasTapAction: true),
      );
      semantics.dispose();
    },
  );

  testWidgets('two segmented controls under one tooltip are refused', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyTooltip(
          message: 'Pick a range',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [_segmented(_short), _segmented(_long)],
          ),
        ),
      ),
    );
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(
      (error as FlutterError).message,
      'CloudyTooltip wraps exactly one trigger.\n'
      'Its child holds 2 controls, which would merge into one node under one '
      'description.\n'
      'Wrap each control in its own CloudyTooltip.',
    );
    semantics.dispose();
  });

  testWidgets(
    "an equal new list of titles keeps native's report; new titles lay out "
    'at their own size',
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(_segmented(List.of(_short), key: const ValueKey('s'))),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 180.0, 'height': 32.0});
      await tester.pump();
      expect(_size(tester), const Size(180, 32));
      await tester.pumpWidget(
        _app(_segmented(List.of(_short), key: const ValueKey('s'))),
      );
      expect(_size(tester), const Size(180, 32));
      await tester.pumpWidget(
        _app(_segmented(_long, key: const ValueKey('s'))),
      );
      // Last month, Onest 500 at 13, rounds up to 70; every segment adds 18.
      expect(_size(tester), const Size(3 * (70 + 18), 32));
    },
    variant: _iOS,
  );

  testWidgets(
    'after a text size change a new segmented control lays out at the '
    'metrics native sends again',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      await _nativeSends(tester, 'metrics', {
        'button': cloudyMeasuredButtonMetrics,
        'segmented': {
          'font': 13.0,
          'segment': {'width': 30.0, 'height': 40.0},
        },
        'select': cloudyMeasuredSelectMetrics,
      });
      await tester.pumpWidget(
        _app(_segmented(_short, key: const ValueKey('s'))),
      );
      // Month, Onest 500 at 13, rounds up to 40.
      expect(_size(tester), const Size(3 * (40 + 30), 40));
    },
    variant: _iOS,
  );

  testWidgets(
    'segmented metrics missing their segment are reported once and change '
    'nothing',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await _nativeSends(tester, 'metrics', {
        'button': cloudyMeasuredButtonMetrics,
        'segmented': {'font': 17.0},
        'select': cloudyMeasuredSelectMetrics,
      });
      FlutterError.onError = previous;
      await tester.pumpWidget(
        _app(_segmented(_short, key: const ValueKey('s'))),
      );
      expect(errors, hasLength(1));
      expect(errors.single.exception, isA<FormatException>());
      expect(
        errors.single.context.toString(),
        "while reading the native segmented control's metrics; each "
        'segmented control keeps the metrics native sent before',
      );
      expect(_size(tester), const Size(3 * (40 + 18), 32));
    },
    variant: _iOS,
  );

  testWidgets(
    'a pick outside the segments while only a selection is in flight is '
    'reported',
    (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <int>[];
      Widget app(int selected) => _app(
        CloudySegmented(
          segments: _short,
          selectedIndex: selected,
          onSelected: heard.add,
        ),
      );
      await tester.pumpWidget(app(0));
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      native.updateGate = gate;
      await tester.pumpWidget(app(1));
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await native.barEvent(_control, 'changed', {'value': 5});
      FlutterError.onError = previous;
      gate.complete();
      native.updateGate = null;
      await tester.pumpAndSettle();
      expect(heard, isEmpty);
      expect(errors, hasLength(1));
      expect(errors.single.exception, isA<ArgumentError>());
    },
    variant: _iOS,
  );

  /// A launch whose segmented metrics are malformed: the button's seed.
  GlassNative launchWithBadSegmented(WidgetTester tester) => GlassNative(tester)
    ..buttonMetrics = null
    ..support = {
      'available': true,
      'reduceTransparency': false,
      'metrics': {
        'button': cloudyMeasuredButtonMetrics,
        'segmented': {'font': 13.0},
        'select': cloudyMeasuredSelectMetrics,
      },
    }
    ..install();

  testWidgets(
    "malformed segmented metrics at launch name each control's own report",
    (tester) async {
      launchWithBadSegmented(tester);
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(
        errors.single.context.toString(),
        "while reading the native segmented control's metrics; each "
        'segmented control lays out at its own report',
      );
    },
    variant: _iOS,
  );

  testWidgets(
    "metrics re-sent as no map name each kind's own fallback: the button "
    "keeps native's earlier ones, the segmented control its own report",
    (tester) async {
      launchWithBadSegmented(tester);
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      errors.clear();
      await _nativeSends(tester, 'metrics', 'not a map');
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(
        errors.single.context.toString(),
        "while reading the native controls' metrics; each button and select "
        'keeps the metrics native sent before; each segmented control lays '
        'out at its own report',
      );
    },
    variant: _iOS,
  );
}
