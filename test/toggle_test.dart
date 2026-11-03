// CloudyToggle behaviour pins: semantics (a switch, not a button), the whole
// wrap as one target, disabled, the knob's slide timing, reduced motion, the
// fine/coarse track ladder, the tap floor, focus and keyboard activation.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';
import 'helpers/spring_oracle.dart';

void _noop(bool value) {}

Widget _app(Widget child) {
  // Centered so the tap-target guideline does not skip a control touching the
  // screen edge.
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

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));
final Finder _knob = find.byKey(const ValueKey('cloudyToggleKnob'));

/// The knob's left edge relative to the track's (the widget is centered, so a
/// global coordinate reads the screen centre, not the 3px inset).
double _knobDx(WidgetTester tester) =>
    tester.getTopLeft(_knob).dx - tester.getTopLeft(_track).dx;

void main() {
  testWidgets('semantics: a switch announces toggled, not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyToggle(value: true, onChanged: _noop, label: 'Auto-scale'),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.label, 'Auto-scale');
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.pumpWidget(
      _app(
        const CloudyToggle(value: false, onChanged: null, label: 'Auto-scale'),
      ),
    );
    data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.flagsCollection.isToggled, Tristate.isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('the bare form announces its semantic label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: false,
          onChanged: _noop,
          semanticLabel: 'Telemetry',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyToggle));
    expect(data.label, 'Telemetry');
    handle.dispose();
  });

  testWidgets('a tap anywhere on the wrap toggles', (tester) async {
    var calls = 0;
    var last = false;
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          label: 'Auto-scale',
          onChanged: (v) {
            calls++;
            last = v;
          },
        ),
      ),
    );
    await tester.tap(find.text('Auto-scale'));
    expect(calls, 1);
    expect(last, isTrue);
    // Tapping the track drives the same toggle (the value is controlled, so it
    // stays false and the callback fires with true again).
    await tester.tap(_track);
    expect(calls, 2);
    expect(last, isTrue);
  });

  testWidgets('a disabled toggle neither calls back nor hovers', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          label: 'Auto-scale',
          onChanged: (v) => calls++,
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        const CloudyToggle(value: false, onChanged: null, label: 'Auto-scale'),
      ),
    );
    await tester.tap(find.text('Auto-scale'));
    expect(calls, 0);
  });

  testWidgets('Enter and Space activate a focused toggle', (tester) async {
    var calls = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudyToggle(
          value: false,
          onChanged: (v) => calls++,
          label: 'Auto-scale',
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
    'the knob slides over dur-near and the track fades over dur-tint',
    (tester) async {
      await tester.pumpWidget(
        _appPlatform(
          TargetPlatform.macOS,
          const CloudyToggle(
            value: false,
            onChanged: _noop,
            semanticLabel: 'x',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_knobDx(tester), 3);
      final align = tester.widget<AnimatedAlign>(
        find.byType(AnimatedAlignPreserved),
      );
      final track = tester.widget<AnimatedContainer>(_track);
      expect(align.duration, CloudyMotion.near);
      expect(track.duration, CloudyMotion.tint);

      await tester.pumpWidget(
        _appPlatform(
          TargetPlatform.macOS,
          const CloudyToggle(value: true, onChanged: _noop, semanticLabel: 'x'),
        ),
      );
      await tester.pump();
      await tester.pump(CloudyMotion.near * 0.5);
      final mid = _knobDx(tester);
      expect(mid, greaterThan(3));
      expect(mid, lessThan(19));
      await tester.pump(CloudyMotion.near);
      expect(_knobDx(tester), 19);
    },
  );

  testWidgets('android: the knob rides the fast spring, the track keeps '
      'dur-tint', (tester) async {
    Widget toggle({required bool value}) => _appPlatform(
      TargetPlatform.android,
      CloudyToggle(value: value, onChanged: _noop, semanticLabel: 'x'),
    );
    await tester.pumpWidget(toggle(value: false));
    await tester.pumpAndSettle();
    // The coarse track: 44 wide, a 20px knob at a 3px inset.
    expect(_knobDx(tester), 3);
    final track = tester.widget<AnimatedContainer>(_track);
    expect(track.duration, CloudyMotion.tint);
    expect(track.curve, CloudyMotion.standard);

    await tester.pumpWidget(toggle(value: true));
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60, 120]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        _knobDx(tester),
        closeTo(springLerp(m3Fast, 3, 21, elapsed), 0.01),
        reason: 'knob at ${elapsed.inMilliseconds}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(_knobDx(tester), 21);
  });

  testWidgets('reduced motion snaps the knob and keeps the track fade', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudyToggle(
              value: false,
              onChanged: _noop,
              semanticLabel: 'x',
            ),
          ),
        ),
      ),
    );
    final align = tester.widget<AnimatedAlign>(
      find.byType(AnimatedAlignPreserved),
    );
    final track = tester.widget<AnimatedContainer>(_track);
    expect(align.duration, Duration.zero);
    expect(track.duration, CloudyMotion.tint);
  });

  testWidgets('the fine track is 38x22; the coarse track is 44x26', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyToggle(value: false, onChanged: _noop, semanticLabel: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_track), const Size(38, 22));

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(
        _appPlatform(
          platform,
          const CloudyToggle(
            value: false,
            onChanged: _noop,
            semanticLabel: 'x',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_track), const Size(44, 26), reason: platform.name);
    }
  });

  testWidgets('the coarse knob is 20px with 18px travel', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.iOS,
        const CloudyToggle(value: false, onChanged: _noop, semanticLabel: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_knob), const Size(20, 20));
    expect(_knobDx(tester), 3);

    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.iOS,
        const CloudyToggle(value: true, onChanged: _noop, semanticLabel: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_knobDx(tester), 21);
  });

  testWidgets('the labelled row carries the 44px floor on iOS and Android', (
    tester,
  ) async {
    // The drawn toggle: on iOS the probe answers no Liquid Glass, so the
    // native switch stays out.
    await CloudyGlassSupport.debugReset();
    GlassNative(tester)
      ..support = {'available': false, 'reduceTransparency': false}
      ..install();
    final handle = tester.ensureSemantics();
    // A failing assertion must not leak the override into the tests after it.
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(
        _app(
          const CloudyToggle(
            value: false,
            onChanged: _noop,
            label: 'Auto-scale',
          ),
        ),
      );
      final reason = '${platform.name} labelled toggle';
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: reason,
      );
      expect(
        tester.getSize(find.byType(CloudyToggle)).height,
        44,
        reason: '$reason row height',
      );
    }
    debugDefaultTargetPlatformOverride = null;
    handle.dispose();
  });

  testWidgets('the fine labelled row keeps its natural 22px height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyToggle(value: false, onChanged: _noop, label: 'Auto-scale'),
      ),
    );
    await tester.pumpAndSettle();
    // The 22px track and the 14px label's 1.55 line (21.7, which the test
    // font rounds to 22); the focus ring takes no layout.
    expect(tester.getSize(find.byType(CloudyToggle)).height, 22);
  });

  testWidgets('the focus ring is 2px at a 3px offset around the track', (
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
        CloudyToggle(
          value: false,
          onChanged: _noop,
          semanticLabel: 'x',
          focusNode: node,
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    final ring = find
        .ancestor(of: _track, matching: find.byType(CustomPaint))
        .first;
    // The web's outline: 2px at a 3px offset, outside the box, no layout.
    final box = tester.getSize(_track);
    expect(tester.getSize(find.byType(CloudyToggle)), box);
    expect(
      tester.renderObject(ring),
      paints
        // The keyline: a 1px ring just outside the box, never a fill under it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            const Radius.circular(CloudyRadii.pill + 1),
          ),
          inner: RRect.fromRectAndRadius(
            Offset.zero & box,
            const Radius.circular(CloudyRadii.pill),
          ),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            const Radius.circular(CloudyRadii.pill + 5),
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            const Radius.circular(CloudyRadii.pill + 3),
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  testWidgets('android: the 48 ring takes a tap under the router; iOS keeps '
      'the box', (tester) async {
    var taps = 0;
    // The labelled row carries the 44 floor; the bare switch is its 44x26
    // track.
    await expectAndroidRing(
      tester,
      build: () => CloudyToggle(
        value: false,
        onChanged: (_) => taps++,
        label: 'Auto-scale',
      ),
      box: find.byType(CloudyToggle),
      height: 44,
      count: () => taps,
    );
    await expectAndroidRing(
      tester,
      build: () => CloudyToggle(
        value: false,
        onChanged: (_) => taps++,
        semanticLabel: 'Auto-scale',
      ),
      box: find.byType(CloudyToggle),
      width: 44,
      height: 26,
      count: () => taps,
    );
  });

  // The track is opaque in every focused state, so the keyline shows only
  // outside it: the web's `box-shadow` rides no transition there (`.toggle`
  // transitions its background only).
  testWidgets('focus lands the bg keyline outside the track on its first '
      'frame', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: CloudyToggle(
            value: true,
            onChanged: (_) {},
            semanticLabel: 'Auto-scale',
          ),
        ),
      ),
    );
    cloudyProbeFocus(tester, _track);
    await tester.pump();
    final track = tester.getRect(_track);
    final [rim] = await cloudyProbePixels(tester, [
      Offset(track.center.dx, track.top - 0.5),
    ]);
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });
}
