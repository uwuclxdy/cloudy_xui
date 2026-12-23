// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A tooltip around two controls is refused in debug however the second one
// comes to act: a tap a native select gains once its view arrives, or one a
// button gains from its own state below the tooltip, never reruns the
// tooltip's count, so the count cannot wait for it. And a native slider
// whose bounds float32 cannot hold or tell apart still builds.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
  },
};

const List<CloudySelectOption<String>> _environments = [
  CloudySelectOption(value: 'production', label: 'Production'),
  CloudySelectOption(value: 'staging', label: 'Staging'),
];

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

Widget _toggle() =>
    CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi');

/// A subnormal step's value spells itself, where `toStringAsFixed` cannot.
String _subnormalText(double value) => value.toString();

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'a tooltip around a native select and a native toggle is refused once '
    "the select's view exists",
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Where it goes',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudySelect<String>(
                  value: 'production',
                  options: _environments,
                  semanticLabel: 'Environment',
                  onChanged: (_) {},
                ),
                _toggle(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNWidgets(2));
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(
        (error as FlutterError).message,
        startsWith('CloudyTooltip wraps exactly one trigger.\n'),
      );
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'a tooltip around a button that enables itself and a second control is '
    'refused from the first frame, whatever the button can do yet',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      final busy = GlobalKey<_SelfEnablingState>();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Save or sync',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SelfEnabling(key: busy),
                _toggle(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = tester.takeException();
      busy.currentState!.enable();
      await tester.pumpAndSettle();
      final later = tester.takeException();
      final error = first ?? later;
      expect(
        error,
        isA<FlutterError>(),
        reason: 'two controls under one tooltip, one of them disabled at first',
      );
      expect(
        (error as FlutterError).message,
        startsWith('CloudyTooltip wraps exactly one trigger.\n'),
      );
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  // A step that keeps each value on the slider's grid: a bound the grid
  // cannot spell gets its own step, and a subnormal one a formatter.
  final exotic =
      <(double, double, double, double, String Function(double)?, String)>[
        (16777216.5, 16777216.0, 16777217.0, 0.5, null, '16777216.5'),
        (
          1700000000500.0,
          1700000000000.0,
          1700000001000.0,
          1.0,
          null,
          '1700000000500',
        ),
        (0.0, -1.7e308, 1.7e308, 1.0, null, '0'),
        (1e38, 0.0, 1e39, 1.0, null, '1e+38'),
        (0.0, double.negativeInfinity, double.infinity, 1.0, null, '0'),
        (5e-324, 0.0, 1e-323, 5e-324, _subnormalText, '5e-324'),
      ];
  for (final (value, min, max, step, format, reads) in exotic) {
    testWidgets(
      'a native slider at $value of $min..$max, bounds float32 cannot hold '
      'or tell apart, builds and reads $reads',
      (tester) async {
        final semantics = tester.ensureSemantics();
        GlassNative(tester)
          ..support = Map.of(_measured)
          ..install();
        await tester.pumpWidget(
          _app(
            CloudySlider(
              value: value,
              min: min,
              max: max,
              step: step,
              format: format,
              onChanged: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(UiKitView), findsOneWidget);
        expect(
          find.semantics.byPredicate(
            (n) => n.getSemanticsData().value == reads,
          ),
          findsOne,
        );
        semantics.dispose();
      },
      variant: _iOS,
    );
  }

  testWidgets(
    'a native slider over bounds whose difference overflows a double steps '
    'a tenth of its range, never to a bound',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      final heard = <double>[];
      await tester.pumpWidget(
        _app(
          CloudySlider(
            value: 0,
            min: -1.7e308,
            max: 1.7e308,
            onChanged: heard.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final slider = find.semantics.byPredicate(
        (n) => n.getSemanticsData().flagsCollection.isSlider,
      );
      tester.semantics.increase(slider);
      tester.semantics.decrease(slider);
      // A tenth of the 3.4e308 range, hand-computed.
      expect(heard, [closeTo(3.4e307, 1e293), closeTo(-3.4e307, 1e293)]);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'a native slider over ordinary bounds steps exactly a tenth of its range, '
    'no last-bit drift',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      final heard = <double>[];
      await tester.pumpWidget(
        _app(
          CloudySlider(
            value: 1,
            min: 1,
            max: 8,
            step: 0.1,
            onChanged: heard.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.semantics.increase(
        find.semantics.byPredicate(
          (n) => n.getSemanticsData().flagsCollection.isSlider,
        ),
      );
      // 1 + 7 / 10, hand-computed; 8 / 10 - 1 / 10 would give
      // 1.7000000000000002.
      expect(heard, [1.7]);
      semantics.dispose();
    },
    variant: _iOS,
  );

  for (final (value, min, max, why) in [
    (
      0.0,
      double.negativeInfinity,
      double.infinity,
      'never handing the app an infinite value',
    ),
    (5e-324, 0.0, 1e-323, 'its tenth underflowing to 0'),
  ]) {
    testWidgets(
      'a native slider at $value of $min..$max offers no step, $why',
      (tester) async {
        final semantics = tester.ensureSemantics();
        GlassNative(tester)
          ..support = Map.of(_measured)
          ..install();
        await tester.pumpWidget(
          _app(
            CloudySlider(value: value, min: min, max: max, onChanged: (_) {}),
          ),
        );
        await tester.pumpAndSettle();
        final slider = find.semantics
            .byPredicate((n) => n.getSemanticsData().flagsCollection.isSlider)
            .evaluate()
            .single;
        expect(
          slider,
          isSemantics(hasIncreaseAction: false, hasDecreaseAction: false),
        );
        semantics.dispose();
      },
      variant: _iOS,
    );
  }
}

// A button that holds its own enabled state, as one running its own async
// work does: the change happens below the tooltip, with no rebuild above it.
class _SelfEnabling extends StatefulWidget {
  const new({super.key});

  @override
  State<_SelfEnabling> createState() => _SelfEnablingState();
}

class _SelfEnablingState extends State<_SelfEnabling> {
  bool _enabled = false;

  void enable() => setState(() => _enabled = true);

  @override
  Widget build(BuildContext context) =>
      CloudyButton(label: 'Save', onPressed: _enabled ? () {} : null);
}
