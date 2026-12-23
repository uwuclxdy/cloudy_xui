// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider's disabled state: a slider turned off takes no drag, tap, key
// or focus, paints the quietest fill that still clears the 3:1 graphics floor
// on its track (the family's one disabled-fill rule, the web's meter costume),
// draws its value in textDisabled and drops its adjust actions; a disabled
// CloudySettingRow turns its slider off with the rest of the row, and Apple's
// slider is created off.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const String _control = 'cloudy_xui/control';

const Map<String, Object?> _iOSGlass = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'slider': {'width': null, 'height': 34.0},
  },
};

final Finder _track = find.byKey(const ValueKey('cloudySliderTrack'));
final Finder _fill = find.byKey(const ValueKey('cloudySliderFill'));
final Finder _thumb = find.byKey(const ValueKey('cloudySliderThumb'));
final Finder _value = find.byKey(const ValueKey('cloudySliderValue'));
final Finder _slider = find.byType(CloudySlider);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _paint(WidgetTester tester, Finder finder) =>
    (tester.widget<Container>(finder).decoration! as BoxDecoration).color!;

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 300, child: child)),
);

/// [slider] between two buttons: Tab skips it and takes the control after it.
/// The ring is not read here: a disabled slider never holds focus, so that
/// answer cannot fail (`a focused slider disabled in one rebuild paints no
/// ring on that frame` reads the frame that can).
Future<void> _expectNoFocus(
  WidgetTester tester,
  Widget slider,
  FocusNode node,
) async {
  final before = FocusNode();
  final after = FocusNode();
  addTearDown(before.dispose);
  addTearDown(after.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: Column(
          children: [
            TextButton(
              focusNode: before,
              onPressed: () {},
              child: const Text('Before'),
            ),
            SizedBox(width: 300, child: slider),
            TextButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(node.hasFocus, isFalse, reason: 'a disabled slider takes no focus');
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  expect(before.hasFocus, isTrue, reason: 'Tab reaches the control before it');
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  expect(after.hasFocus, isTrue, reason: 'Tab skips the disabled slider');
  expect(node.hasFocus, isFalse);
}

/// The focus ring around [ringAt] (`cloudyFocusRing`'s CustomPaint): an accent
/// drrect while focused, nothing otherwise.
Finder _ring(Finder ringAt) =>
    find.ancestor(of: ringAt, matching: find.byType(CustomPaint)).first;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a disabled slider takes no tap, drag, key or focus', (
    tester,
  ) async {
    final heard = <double>[];
    final node = FocusNode();
    addTearDown(node.dispose);
    await _expectNoFocus(
      tester,
      CloudySlider(
        value: 40,
        enabled: false,
        focusNode: node,
        autofocus: true,
        onChanged: heard.add,
      ),
      node,
    );
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + track.width * 0.75, track.center.dy),
    );
    await tester.pump();
    final gesture = await tester.startGesture(
      Offset(track.left + track.width * 0.25, track.center.dy),
    );
    await tester.pump();
    await gesture.moveTo(
      Offset(track.left + track.width * 0.8, track.center.dy),
    );
    await tester.pump();
    await gesture.up();
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    expect(heard, isEmpty);
  });

  testWidgets('a disabled slider paints the quiet fill and drops its adjust '
      'actions', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudySlider(
          value: 40,
          enabled: false,
          semanticLabel: 'Volume',
          onChanged: (_) {},
        ),
      ),
    );
    const p = cloudyMocha;
    final fill = _paint(tester, _fill);
    final thumb = _paint(tester, _thumb);
    expect(fill, isNot(p.accent), reason: 'the live accent reads as on');
    expect(thumb, fill, reason: 'the thumb takes the fill one tone down');
    expect(
      _contrast(fill, p.surface2),
      greaterThanOrEqualTo(3.0),
      reason: 'the fill keeps the 3:1 graphics floor on its track',
    );
    final value = tester.widget<Text>(_value);
    expect(value.style!.color, p.textDisabled);
    expect(
      tester.getSemantics(_slider),
      isSemantics(
        label: 'Volume',
        value: '40',
        hasIncreaseAction: false,
        hasDecreaseAction: false,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('an enabled slider keeps the accent and its actions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudySlider(value: 40, semanticLabel: 'Volume', onChanged: (_) {})),
    );
    expect(_paint(tester, _fill), cloudyMocha.accent);
    expect(
      tester.getSemantics(_slider),
      isSemantics(
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a disabled setting row turns its slider off with the row', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = <double>[];
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Workers',
                enabled: false,
                slider: CloudySlider(value: 40, onChanged: heard.add),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final track = tester.getRect(_track);
    await tester.tapAt(
      Offset(track.left + track.width * 0.75, track.center.dy),
    );
    await tester.pump();
    final gesture = await tester.startGesture(
      Offset(track.left + track.width * 0.25, track.center.dy),
    );
    await tester.pump();
    await gesture.moveTo(
      Offset(track.left + track.width * 0.8, track.center.dy),
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(heard, isEmpty);
    expect(
      tester.getSemantics(_slider),
      isSemantics(hasIncreaseAction: false, hasDecreaseAction: false),
    );
    final fill = _paint(tester, _fill);
    expect(fill, isNot(cloudyMocha.accent));
    expect(fill, _paint(tester, _thumb));
    expect(_contrast(fill, cloudyMocha.surface2), greaterThanOrEqualTo(3.0));
    handle.dispose();
  });

  testWidgets('a setting row turned off leaves its slider out of the focus '
      'order', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final node = FocusNode();
    addTearDown(node.dispose);
    await _expectNoFocus(
      tester,
      CloudySettingsCard(
        rows: [
          CloudySettingRow(
            label: 'Workers',
            enabled: false,
            slider: CloudySlider(value: 40, focusNode: node, onChanged: (_) {}),
          ),
        ],
      ),
      node,
    );
  });

  testWidgets(
    'iOS 26+: a disabled slider takes no focus, bare or in a setting row',
    (tester) async {
      GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final bare = FocusNode();
      addTearDown(bare.dispose);
      await _expectNoFocus(
        tester,
        CloudySlider(
          value: 40,
          enabled: false,
          focusNode: bare,
          autofocus: true,
          onChanged: (_) {},
        ),
        bare,
      );
      expect(find.byType(UiKitView), findsOneWidget);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final row = FocusNode();
      addTearDown(row.dispose);
      await _expectNoFocus(
        tester,
        CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Workers',
              enabled: false,
              slider: CloudySlider(
                value: 40,
                focusNode: row,
                onChanged: (_) {},
              ),
            ),
          ],
        ),
        row,
      );
      expect(find.byType(UiKitView), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "iOS 26+: a disabled slider is created off, and Apple's changes reach no "
    'one',
    (tester) async {
      final native = GlassNative(tester)
        ..support = Map.of(_iOSGlass)
        ..install();
      final heard = <double>[];
      await tester.pumpWidget(
        _app(CloudySlider(value: 40, enabled: false, onChanged: heard.add)),
      );
      await tester.pumpAndSettle();
      expect(native.barCreated[_control]!.last, containsPair('enabled', false));
      await native.barEvent(_control, 'changed', {'value': 80.0});
      await tester.pumpAndSettle();
      expect(heard, isEmpty, reason: 'the bare slider');

      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            body: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Workers',
                  enabled: false,
                  slider: CloudySlider(value: 40, onChanged: heard.add),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(native.barCreated[_control]!.last, containsPair('enabled', false));
      await native.barEvent(_control, 'changed', {'value': 80.0});
      await tester.pumpAndSettle();
      expect(heard, isEmpty, reason: 'the row-disabled slider');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  // The one frame an `enabled &&` guard has to answer: the rebuild that turns
  // a focused slider off builds while the slider's node still holds focus (the
  // Focus widget drops it after that build), so the ring's own reading is
  // what keeps that frame ringless.
  for (final nativeLeg in [false, true]) {
    for (final rowed in [false, true]) {
      testWidgets(
        '${nativeLeg ? 'iOS 26+: ' : ''}a focused slider disabled in one '
        'rebuild paints no ring on that frame, '
        '${rowed ? 'in a setting row' : 'bare'}',
        (tester) async {
          FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.alwaysTraditional;
          addTearDown(
            () => FocusManager.instance.highlightStrategy =
                FocusHighlightStrategy.automatic,
          );
          if (nativeLeg) {
            GlassNative(tester)
              ..support = Map.of(_iOSGlass)
              ..install();
          }
          final node = FocusNode();
          addTearDown(node.dispose);
          Finder ringAt() => nativeLeg ? find.byType(UiKitView) : _track;
          Widget body({required bool enabled}) => Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Before')),
              if (rowed)
                CloudySettingsCard(
                  rows: [
                    CloudySettingRow(
                      label: 'Workers',
                      enabled: enabled,
                      slider: CloudySlider(
                        value: 40,
                        focusNode: node,
                        onChanged: (_) {},
                      ),
                    ),
                  ],
                )
              else
                SizedBox(
                  width: 300,
                  child: CloudySlider(
                    value: 40,
                    enabled: enabled,
                    focusNode: node,
                    semanticLabel: 'Volume',
                    onChanged: (_) {},
                  ),
                ),
              TextButton(onPressed: () {}, child: const Text('After')),
            ],
          );
          Future<void> pumpBody({required bool enabled}) => tester.pumpWidget(
            MaterialApp(
              theme: buildCloudyTheme(),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(child: body(enabled: enabled)),
                ),
              ),
            ),
          );

          await pumpBody(enabled: true);
          node.requestFocus();
          await tester.pumpAndSettle();
          expect(
            tester.renderObject(_ring(ringAt())),
            paints
              ..drrect(color: cloudyMocha.bg)
              ..drrect(color: cloudyMocha.accent),
            reason: 'focused and enabled, the ring paints over its keyline',
          );
          await pumpBody(enabled: false);
          expect(tester.takeException(), isNull);
          expect(
            tester.renderObject(_ring(ringAt())),
            paintsExactlyCountTimes(#drawDRRect, 0),
            reason: 'the first frame after disabling paints no ring',
          );
          await tester.pump();
          expect(node.hasFocus, isFalse, reason: 'the next frame drops it');
        },
        variant: TargetPlatformVariant.only(
          nativeLeg ? TargetPlatform.iOS : TargetPlatform.android,
        ),
      );
    }
  }
}
