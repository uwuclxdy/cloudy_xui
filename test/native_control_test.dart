// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native controls' Flutter side: on iOS with Liquid Glass,
// CloudyToggle, CloudySlider and a setting row's switch are Apple's UISwitch /
// UISlider in a `cloudy_xui/control` platform view, fed as data; everywhere
// else they stay the package's own.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Center(child: child),
  );
}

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

  group('CloudyToggle', () {
    testWidgets(
      "iOS with Liquid Glass: Apple's switch, fed the toggle as data, the "
      "label on the view's own node",
      (tester) async {
        final semantics = tester.ensureSemantics();
        final native = GlassNative(tester)..install();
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
        expect(_created(native), 1);
        final params = native.bar(_control);
        expect(params, containsPair('kind', 'switch'));
        expect(params, containsPair('value', true));
        expect(params, containsPair('enabled', true));
        // A zero-size view's node is no screen-reader element: the switch's
        // report sizes it.
        await native.barEvent(_control, 'size', {
          'width': 63.0,
          'height': 28.0,
        });
        await tester.pump();
        expect(find.semantics.byLabel('Wi-Fi'), findsOne);
        // The on-track takes the accent, not Apple's green.
        expect(params, containsPair('tint', cloudyMocha.accent.toARGB32()));
        expect(_track, findsNothing);
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('Reduce Transparency on keeps the native switch', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': true, 'reduceTransparency': true}
        ..install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: false, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      expect(_track, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('iOS without Liquid Glass keeps the drawn switch', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(_track, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('every other platform keeps the drawn switch', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(find.byType(UiKitView), findsNothing);
      expect(_track, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'a new value and a theme switch reach the live view, never a new one',
      (tester) async {
        final native = GlassNative(tester)..install();
        Widget toggle({required bool value, required Brightness brightness}) =>
            _app(
              CloudyToggle(
                value: value,
                onChanged: (_) {},
                semanticLabel: 'Wi-Fi',
              ),
              brightness: brightness,
            );
        await tester.pumpWidget(
          toggle(value: true, brightness: Brightness.dark),
        );
        await tester.pumpAndSettle();
        expect(_created(native), 1);
        await tester.pumpWidget(
          toggle(value: false, brightness: Brightness.dark),
        );
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('value', false));
        await tester.pumpWidget(
          toggle(value: false, brightness: Brightness.light),
        );
        await tester.pumpAndSettle();
        expect(
          native.bar(_control),
          containsPair('tint', cloudyLatte.accent.toARGB32()),
        );
        expect(_created(native), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("the user's flip on Apple's switch calls onChanged once", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <bool>[];
      await tester.pumpWidget(
        _app(
          CloudyToggle(
            value: true,
            onChanged: heard.add,
            semanticLabel: 'Wi-Fi',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pump();
      expect(heard, [false]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('onChanged null disables the native switch', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          const CloudyToggle(
            value: true,
            onChanged: null,
            semanticLabel: 'Wi-Fi',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      expect(native.bar(_control), containsPair('enabled', false));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  test(
    'a busy native switch node exposes no tap even with a live onChanged',
    () {
      CloudyNativeSwitch spec({required bool busy}) => CloudyNativeSwitch(
        value: true,
        enabled: true,
        busy: busy,
        label: 'Wi-Fi',
      );
      var taps = 0;
      SemanticsProperties node(CloudyNativeSwitch spec) => spec.semantics(
        onChanged: (_) => taps++,
        onPressed: null,
        open: () {},
        expanded: null,
      );
      expect(node(spec(busy: true)).onTap, isNull);
      node(spec(busy: false)).onTap!();
      expect(taps, 1);
    },
  );

  group('CloudySlider', () {
    Widget slider(ValueChanged<double> onChanged) => _app(
      SizedBox(
        width: 300,
        // A quarter grid keeps the fractional drags below on their values.
        child: CloudySlider(value: 30, step: 0.25, onChanged: onChanged),
      ),
    );

    testWidgets(
      "iOS with Liquid Glass: Apple's slider, fed the range and the accent",
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(slider((_) {}));
        await tester.pumpAndSettle();
        expect(_created(native), 1);
        final params = native.bar(_control);
        expect(params, containsPair('kind', 'slider'));
        expect(params, containsPair('value', 30.0));
        expect(params, containsPair('min', 0.0));
        expect(params, containsPair('max', 100.0));
        expect(params, containsPair('tint', cloudyMocha.accent.toARGB32()));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("a drag on Apple's slider reaches onChanged", (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <double>[];
      await tester.pumpWidget(slider(heard.add));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'changed', {'value': 41.5});
      await native.barEvent(_control, 'changed', {'value': 57.25});
      await tester.pump();
      expect(heard, [41.5, 57.25]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'a drag native sent before a new range landed never reaches the app',
      (tester) async {
        final native = GlassNative(tester)..install();
        final heard = <double>[];
        Widget ranged(double max) => _app(
          SizedBox(
            width: 300,
            child: CloudySlider(
              value: 5,
              max: max,
              step: 0.5,
              onChanged: heard.add,
            ),
          ),
        );
        await tester.pumpWidget(ranged(100));
        await tester.pumpAndSettle();
        final gate = Completer<void>();
        native.updateGate = gate;
        await tester.pumpWidget(ranged(10));
        // A thumb 80% along the old 0..100 track.
        await native.barEvent(_control, 'changed', {'value': 80.0});
        gate.complete();
        native.updateGate = null;
        await tester.pumpAndSettle();
        expect(heard, isEmpty);
        await native.barEvent(_control, 'changed', {'value': 7.5});
        await tester.pump();
        expect(heard, [7.5]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('every other platform keeps the drawn slider', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(slider((_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(find.byType(UiKitView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('CloudySettingRow', () {
    Widget row(ValueChanged<bool>? onChanged) => _app(
      SizedBox(
        width: 480,
        child: CloudyBlock(
          children: [
            CloudySettingRow(
              label: 'Notifications',
              value: true,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );

    testWidgets("iOS with Liquid Glass: the row shows Apple's switch", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(row((_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      expect(native.bar(_control), containsPair('kind', 'switch'));
      expect(native.bar(_control), containsPair('value', true));
      expect(_track, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      "a tap on the row's label flips Apple's switch through onChanged",
      (tester) async {
        GlassNative(tester).install();
        final heard = <bool>[];
        await tester.pumpWidget(row(heard.add));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Notifications'));
        await tester.pump();
        expect(heard, [false]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('a disabled row disables the native switch', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(row(null));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      expect(native.bar(_control), containsPair('enabled', false));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
