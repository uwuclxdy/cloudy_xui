// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCheckbox behaviour pins: semantics (checked / mixed / the radio's
// exclusive group), the tap step, disabled, the mark's scale+fade timing,
// reduced motion, the fine/coarse box ladder, the tap floor, focus, keyboard
// and the label hover.
import 'dart:ui' show CheckedState, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/spring_oracle.dart';

void _noop(bool value) {}

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Center(child: child),
  );
}

final Finder _box = find.byKey(const ValueKey('cloudyCheckboxBox'));

void main() {
  testWidgets('a checkbox announces checked and mixed, not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: true,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    expect(data.label, 'Auto-deploy');

    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: null,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isChecked, CheckedState.mixed);
    handle.dispose();
  });

  testWidgets('a radio announces its exclusive group', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          variant: CloudyCheckboxVariant.radio,
          value: true,
          onChanged: _noop,
          label: 'Production',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    handle.dispose();
  });

  testWidgets('a disabled checkbox announces disabled and ignores taps', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: (v) => calls++,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        const CloudyCheckbox(
          value: false,
          onChanged: null,
          label: 'Auto-deploy',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyCheckbox));
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, 0);
    handle.dispose();
  });

  testWidgets('a checkbox tap steps false -> true -> false, null -> true', (
    tester,
  ) async {
    final calls = <bool>[];
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: calls.add,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true]);

    await tester.pumpWidget(
      _app(
        CloudyCheckbox(value: true, onChanged: calls.add, label: 'Auto-deploy'),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true, false]);

    await tester.pumpWidget(
      _app(
        CloudyCheckbox(value: null, onChanged: calls.add, label: 'Auto-deploy'),
      ),
    );
    await tester.tap(find.text('Auto-deploy'));
    expect(calls, [true, false, true]);
  });

  testWidgets('a radio tap always selects', (tester) async {
    var last = false;
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          variant: CloudyCheckboxVariant.radio,
          value: false,
          onChanged: (v) => last = v,
          label: 'Production',
        ),
      ),
    );
    await tester.tap(find.text('Production'));
    expect(last, isTrue);
  });

  testWidgets('Enter and Space activate a focused checkbox', (tester) async {
    var calls = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: (v) => calls++,
          label: 'Auto-deploy',
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets(
    'the mark scales and fades over dur-near; the box fades over tint',
    (tester) async {
      await tester.pumpWidget(
        _appPlatform(
          TargetPlatform.macOS,
          const CloudyCheckbox(
            value: false,
            onChanged: _noop,
            label: 'Auto-deploy',
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The box's own veil is above the keyed box; the mark's fade is in it.
      final scale = tester.widget<AnimatedScale>(
        find.descendant(
          of: _box,
          matching: find.byType(AnimatedScalePreserved),
        ),
      );
      final opacity = tester.widget<AnimatedOpacity>(
        find.descendant(
          of: _box,
          matching: find.byType(AnimatedOpacityPreserved),
        ),
      );
      final box = tester.widget<AnimatedContainer>(_box);
      expect(scale.duration, CloudyMotion.near);
      expect(scale.curve, CloudyMotion.easeOut);
      expect(opacity.duration, CloudyMotion.near);
      expect(box.duration, CloudyMotion.tint);
    },
  );

  testWidgets('android: the mark scales on the fast spring and fades over '
      'dur-near', (tester) async {
    Widget box({required bool value}) => _appPlatform(
      TargetPlatform.android,
      CloudyCheckbox(value: value, onChanged: _noop, label: 'Auto-deploy'),
    );
    final markScale = find.descendant(
      of: find.byType(AnimatedScalePreserved),
      matching: find.byType(ScaleTransition),
    );
    await tester.pumpWidget(box(value: false));
    await tester.pumpAndSettle();
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: _box,
        matching: find.byType(AnimatedOpacityPreserved),
      ),
    );
    expect(opacity.duration, CloudyMotion.near);
    expect(opacity.curve, CloudyMotion.easeOut);
    expect(tester.widget<AnimatedContainer>(_box).duration, CloudyMotion.tint);

    await tester.pumpWidget(box(value: true));
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        tester.widget<ScaleTransition>(markScale).scale.value,
        closeTo(springLerp(m3Fast, 0.4, 1, elapsed), 1e-6),
        reason: 'scale at ${elapsed.inMilliseconds}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(tester.widget<ScaleTransition>(markScale).scale.value, 1);
  });

  testWidgets('reduced motion drops the mark scale and keeps its fade', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudyCheckbox(
              value: false,
              onChanged: _noop,
              label: 'Auto-deploy',
            ),
          ),
        ),
      ),
    );
    final scale = tester.widget<AnimatedScale>(
      find.byType(AnimatedScalePreserved),
    );
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: _box,
        matching: find.byType(AnimatedOpacityPreserved),
      ),
    );
    expect(scale.duration, Duration.zero);
    expect(opacity.duration, CloudyMotion.near);
  });

  testWidgets('the fine box is 16x16; the coarse box is 20x20', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyCheckbox(
          value: false,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_box), const Size(16, 16));

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(
        _appPlatform(
          platform,
          const CloudyCheckbox(
            value: false,
            onChanged: _noop,
            label: 'Auto-deploy',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_box), const Size(20, 20), reason: platform.name);
    }
  });

  // The mark's painted box: the ColoredBox under the clip (the check) or the
  // bar's own; a radio's dot is a DecoratedBox, not this finder.
  Rect markBox(WidgetTester tester) => tester.getRect(
    find.descendant(of: _box, matching: find.byType(ColoredBox)),
  );

  testWidgets('the checked coarse mark paints 12x12, 4 from each edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.android,
        const CloudyCheckbox(
          value: true,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(_box);
    expect(box.size, const Size(20, 20));
    final mark = markBox(tester);
    // The web's inset box: 20 - 2 border - 2 x 3 inset (components.css,
    // `.checkbox-label input[type="checkbox"]::after { inset: 3px }`).
    expect(mark.size, const Size(12, 12));
    expect(mark.center, box.center);
    expect(mark.left - box.left, 4);
    expect(box.right - mark.right, 4);
    expect(mark.top - box.top, 4);
    expect(box.bottom - mark.bottom, 4);
  });

  testWidgets('the checked fine mark paints 8x8, centred in the 16 box', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyCheckbox(
          value: true,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(_box);
    expect(box.size, const Size(16, 16));
    final mark = markBox(tester);
    expect(mark.size, const Size(8, 8));
    expect(mark.center, box.center);
    expect(mark.left - box.left, 4);
    expect(box.right - mark.right, 4);
    expect(mark.top - box.top, 4);
    expect(box.bottom - mark.bottom, 4);
  });

  testWidgets('the mixed bar keeps the web rule: box - 8 wide, 2 tall, '
      'centred (components.css, the :indeterminate::after)', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.android,
        const CloudyCheckbox(
          value: null,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(_box);
    expect(box.size, const Size(20, 20));
    final mark = markBox(tester);
    expect(mark.size, const Size(12, 2));
    expect(mark.center, box.center);

    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyCheckbox(
          value: null,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fineBox = tester.getRect(_box);
    expect(fineBox.size, const Size(16, 16));
    final fineMark = markBox(tester);
    expect(fineMark.size, const Size(8, 2));
    expect(fineMark.center, fineBox.center);
  });

  testWidgets(
    'the labelled checkbox carries the 44px floor on iOS and Android',
    (tester) async {
      final handle = tester.ensureSemantics();
      // A failing assertion must not leak the override into later tests.
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(
          _app(
            const CloudyCheckbox(
              value: false,
              onChanged: _noop,
              label: 'Auto-deploy',
            ),
          ),
        );
        final reason = '${platform.name} labelled checkbox';
        await expectLater(
          tester,
          meetsGuideline(iOSTapTargetGuideline),
          reason: reason,
        );
        expect(
          tester.getSize(find.byType(CloudyCheckbox)).height,
          44,
          reason: '$reason row height',
        );
      }
      debugDefaultTargetPlatformOverride = null;
      handle.dispose();
    },
  );

  testWidgets('the fine labelled row keeps its natural 22px height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyCheckbox(
          value: false,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The 14px label's 1.55 line (21.7, which the test font rounds to 22)
    // over the 16px box; the focus ring takes no layout.
    expect(tester.getSize(find.byType(CloudyCheckbox)).height, 22);
  });

  testWidgets('the label steps to text on hover (fine pointer)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyCheckbox(
          value: false,
          onChanged: _noop,
          label: 'Auto-deploy',
        ),
      ),
    );
    await tester.pumpAndSettle();
    var text = tester.widget<Text>(find.text('Auto-deploy'));
    expect(text.style!.color, cloudyMocha.text2);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(CloudyCheckbox)));
    await tester.pump();
    text = tester.widget<Text>(find.text('Auto-deploy'));
    expect(text.style!.color, cloudyMocha.text);
    await mouse.removePointer();
  });

  // `.checkbox-label:has(input:disabled)` / `.radio-label:has(...)`: the label
  // takes --text-disabled and the row takes no pointer, so no hover lift.
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    for (final variant in CloudyCheckboxVariant.values) {
      testWidgets(
        '${brightness.name} disabled ${variant.name} label dims and holds',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildCloudyTheme(brightness: brightness)
                  .copyWith(platform: TargetPlatform.macOS),
              home: Center(
                child: CloudyCheckbox(
                  value: true,
                  onChanged: null,
                  variant: variant,
                  label: 'Protect main',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          Color label() =>
              tester.widget<Text>(find.text('Protect main')).style!.color!;
          expect(label(), p.textDisabled, reason: 'rest');

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(find.text('Protect main')));
          await tester.pumpAndSettle();
          expect(label(), p.textDisabled, reason: 'under the mouse');
          await mouse.removePointer();
        },
      );
    }
  }

  testWidgets('the focus ring is 2px at a 3px offset around the box', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      _app(
        CloudyCheckbox(
          value: false,
          onChanged: _noop,
          label: 'Auto-deploy',
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    final ring = find
        .ancestor(of: _box, matching: find.byType(CustomPaint))
        .first;
    // The web's outline: 2px at a 3px offset, outside the box, no layout.
    final box = tester.getSize(_box);
    expect(
      tester.getTopLeft(_box).dx,
      tester.getTopLeft(find.byType(CloudyCheckbox)).dx,
    );
    expect(
      tester.renderObject(ring),
      paints
        // The keyline: a 1px ring just outside the box, never a fill under it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            const Radius.circular(CloudyRadii.r1 / 2 + 1),
          ),
          inner: RRect.fromRectAndRadius(
            Offset.zero & box,
            const Radius.circular(CloudyRadii.r1 / 2),
          ),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            const Radius.circular(CloudyRadii.r1 / 2 + 5),
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            const Radius.circular(CloudyRadii.r1 / 2 + 3),
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  testWidgets('android: the 48 ring takes a tap under the router; iOS keeps '
      'the box', (tester) async {
    var taps = 0;
    // The labelled row carries the 44 floor; the bare box is 20px coarse.
    await expectAndroidRing(
      tester,
      build: () => CloudyCheckbox(
        value: false,
        onChanged: (_) => taps++,
        label: 'Auto-deploy',
      ),
      box: find.byType(CloudyCheckbox),
      height: 44,
      count: () => taps,
    );
    await expectAndroidRing(
      tester,
      build: () => CloudyCheckbox(
        value: false,
        onChanged: (_) => taps++,
        semanticLabel: 'Auto-deploy',
      ),
      box: find.byType(CloudyCheckbox),
      width: 20,
      height: 20,
      count: () => taps,
    );
  });

  // The box is opaque in every focused state (well, or the accent fill), so
  // the keyline shows only outside it: the web's `box-shadow` rides no
  // transition there (the box transitions border-color and background only).
  testWidgets('focus lands the bg keyline outside the box on its first frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: CloudyCheckbox(
            value: true,
            onChanged: (_) {},
            semanticLabel: 'Auto-deploy',
          ),
        ),
      ),
    );
    cloudyProbeFocus(tester, _box);
    await tester.pump();
    final box = tester.getRect(_box);
    final [rim] = await cloudyProbePixels(tester, [
      Offset(box.left - 0.5, box.center.dy),
    ]);
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });
}
