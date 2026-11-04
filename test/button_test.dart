// CloudyButton behaviour pins: semantics, the coarse tap floor, the jelly
// press transform, reduced motion, disabled, keyboard activation, and the
// label family.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';

void _noop() {}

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

/// A light palette whose well is dark: the round-1 label rule proxied dark/light
/// off `well.computeLuminance()`, so this is the fixture that catches it.
CloudyPalette _latteWithDarkWell() => CloudyPalette(
  well: const Color(0xFF000000),
  bg: cloudyLatte.bg,
  surface1: cloudyLatte.surface1,
  surface2: cloudyLatte.surface2,
  surface3: cloudyLatte.surface3,
  line: cloudyLatte.line,
  lineSoft: cloudyLatte.lineSoft,
  text: cloudyLatte.text,
  text2: cloudyLatte.text2,
  text3: cloudyLatte.text3,
  text4: cloudyLatte.text4,
  textPlaceholder: cloudyLatte.textPlaceholder,
  textDisabled: cloudyLatte.textDisabled,
  skyPeak: cloudyLatte.skyPeak,
  skyMid: cloudyLatte.skyMid,
  bandAccent: cloudyLatte.bandAccent,
  accent: cloudyLatte.accent,
  accentHover: cloudyLatte.accentHover,
  accentPress: cloudyLatte.accentPress,
  accentText: cloudyLatte.accentText,
  accentQuiet: cloudyLatte.accentQuiet,
  accentLine: cloudyLatte.accentLine,
  accentGlow: cloudyLatte.accentGlow,
  onAccent: cloudyLatte.onAccent,
  accent2: cloudyLatte.accent2,
  success: cloudyLatte.success,
  warning: cloudyLatte.warning,
  danger: cloudyLatte.danger,
  dangerText: cloudyLatte.dangerText,
  onDanger: cloudyLatte.onDanger,
  chartSeries: cloudyLatte.chartSeries,
  backdrop: cloudyLatte.backdrop,
  elev1: cloudyLatte.elev1,
  elev2: cloudyLatte.elev2,
  elevFloat: cloudyLatte.elevFloat,
  litEdge: cloudyLatte.litEdge,
  litEdge2: cloudyLatte.litEdge2,
  cardLine: cloudyLatte.cardLine,
  brandRing: cloudyLatte.brandRing,
  glassBarTint: cloudyLatte.glassBarTint,
  glassTint: cloudyLatte.glassTint,
  glassText2: cloudyLatte.glassText2,
  glassDim: cloudyLatte.glassDim,
  glassDanger: cloudyLatte.glassDanger,
  glassDangerText: cloudyLatte.glassDangerText,
  glassDisabled: cloudyLatte.glassDisabled,
  glassEdge: cloudyLatte.glassEdge,
  glassSeries: cloudyLatte.glassSeries,
  glassAccentText: cloudyLatte.glassAccentText,
  glassAccent: cloudyLatte.glassAccent,
  glassQuietShare: cloudyLatte.glassQuietShare,
  glassLineShare: cloudyLatte.glassLineShare,
  tintGround: cloudyLatte.tintGround,
  glassGround: cloudyLatte.glassGround,
  iconDim: cloudyLatte.iconDim,
  declared: cloudyLatte.declared,
);

Matrix4 _transform(WidgetTester tester) {
  return tester.widget<Transform>(find.byType(Transform)).transform;
}

void main() {
  testWidgets('semantics carries role, label and enabled state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: _noop)),
    );
    var data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Deploy');
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: null)),
    );
    data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Deploy');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('an icon-only button announces its semantic label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyButton(
          onPressed: _noop,
          icon: CloudyIcons.settings,
          semanticLabel: 'Settings',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Settings');
    handle.dispose();
  });

  testWidgets('every size lands on the 44px floor on iOS and Android', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final size in CloudyButtonSize.values) {
        await tester.pumpWidget(
          _app(CloudyButton(label: 'Deploy', size: size, onPressed: _noop)),
        );
        final reason = '${platform.name} ${size.name}';
        expect(
          tester.getSize(find.byType(CloudyButton)).height,
          CloudyControls.minTarget,
          reason: reason,
        );
        await expectLater(
          tester,
          meetsGuideline(iOSTapTargetGuideline),
          reason: reason,
        );
      }
    }
    debugDefaultTargetPlatformOverride = null;
    handle.dispose();
  });

  testWidgets('a held press settles on the token scales and release restores', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: _noop)),
    );
    final center = tester.getCenter(find.byType(CloudyButton));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    var matrix = _transform(tester);
    expect(matrix.storage[0], closeTo(CloudyMotion.pressScaleX, 0.001));
    expect(matrix.storage[5], closeTo(CloudyMotion.pressScaleY, 0.001));

    await gesture.up();
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    matrix = _transform(tester);
    expect(matrix.storage[0], closeTo(1.0, 0.001));
    expect(matrix.storage[5], closeTo(1.0, 0.001));
  });

  testWidgets('no transform under disableAnimations', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudyButton(label: 'Deploy', onPressed: _noop),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(CloudyButton));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final matrix = _transform(tester);
    expect(matrix.storage[0], closeTo(1.0, 0.001));
    expect(matrix.storage[5], closeTo(1.0, 0.001));
    await gesture.up();
    await tester.pump();
  });

  testWidgets('a disabled button neither calls back nor transforms', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Deploy',
          onPressed: () {
            calls++;
          },
        ),
      ),
    );
    // Rebuild disabled.
    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: null)),
    );
    final center = tester.getCenter(find.byType(CloudyButton));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final matrix = _transform(tester);
    expect(matrix.storage[0], closeTo(1.0, 0.001));
    expect(matrix.storage[5], closeTo(1.0, 0.001));
    await gesture.up();
    await tester.pump();
    expect(calls, 0);
  });

  testWidgets('Enter and Space activate a focused button', (tester) async {
    var calls = 0;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Deploy',
          onPressed: () {
            calls++;
          },
          focusNode: focusNode,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('the label never renders in a mono family', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: _noop)),
    );
    final text = tester.widget<Text>(find.text('Deploy'));
    expect(text.style!.fontFamily, CloudyType.sansFamily);
    expect(text.style!.fontFamily, isNot(CloudyType.monoFamily));
  });

  testWidgets('fine platform shows 30/36/44; iOS and Android floor at 44', (
    tester,
  ) async {
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    for (final (size, expected) in [
      (CloudyButtonSize.sm, 30.0),
      (CloudyButtonSize.md, 36.0),
      (CloudyButtonSize.lg, 44.0),
    ]) {
      await tester.pumpWidget(
        _appPlatform(
          TargetPlatform.macOS,
          CloudyButton(label: 'Deploy', size: size, onPressed: _noop),
        ),
      );
      // MaterialApp animates theme changes; settle so the platform read is the
      // new theme, not the previous frame's.
      await tester.pumpAndSettle();
      expect(
        tester.getSize(body).height,
        expected,
        reason: 'macOS ${size.name}',
      );
    }
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      for (final size in CloudyButtonSize.values) {
        await tester.pumpWidget(
          _appPlatform(
            platform,
            CloudyButton(label: 'Deploy', size: size, onPressed: _noop),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(body).height,
          44.0,
          reason: '${platform.name} ${size.name}',
        );
      }
    }
  });

  // `.btn-icon` fixes the width at --ctl and leaves the height to the size
  // class: Chrome lays `.btn.btn-icon.btn-sm` out 36 x 30 on the reference
  // sheet's pager (x3d-data probe `probe.py`); the coarse block floors both
  // to 44.
  testWidgets('the icon form keeps 36 wide, takes its size height; '
      '44 square coarse', (tester) async {
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    for (final (size, height) in [
      (CloudyButtonSize.sm, 30.0),
      (CloudyButtonSize.md, 36.0),
      (CloudyButtonSize.lg, 44.0),
    ]) {
      await tester.pumpWidget(
        _appPlatform(
          TargetPlatform.macOS,
          CloudyButton(
            onPressed: _noop,
            size: size,
            icon: CloudyIcons.settings,
            semanticLabel: 'Settings',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(body),
        Size(36, height),
        reason: 'macOS icon ${size.name}',
      );
    }
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      for (final size in CloudyButtonSize.values) {
        await tester.pumpWidget(
          _appPlatform(
            platform,
            CloudyButton(
              onPressed: _noop,
              size: size,
              icon: CloudyIcons.settings,
              semanticLabel: 'Settings',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(body),
          const Size(44, 44),
          reason: '${platform.name} icon ${size.name}',
        );
      }
    }
  });

  testWidgets('the focus ring is 2px at a 3px offset', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: CloudyButton(
            label: 'Deploy',
            onPressed: _noop,
            focusNode: node,
            autofocus: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final ring = find
        .ancestor(of: body, matching: find.byType(CustomPaint))
        .first;
    // The web's outline: 2px at a 3px offset, outside the box, no layout.
    final box = tester.getSize(body);
    expect(tester.getSize(find.byType(CloudyButton)), box);
    expect(
      tester.renderObject(ring),
      paints
        // The keyline: a 1px ring just outside the box, never a fill under it.
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(1),
            const Radius.circular(CloudyRadii.r1 + 1),
          ),
          inner: RRect.fromRectAndRadius(
            Offset.zero & box,
            const Radius.circular(CloudyRadii.r1),
          ),
          color: cloudyMocha.bg,
        )
        ..drrect(
          outer: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(5),
            const Radius.circular(CloudyRadii.r1 + 5),
          ),
          inner: RRect.fromRectAndRadius(
            (Offset.zero & box).inflate(3),
            const Radius.circular(CloudyRadii.r1 + 3),
          ),
          color: cloudyMocha.accent,
        ),
    );
  });

  testWidgets('the loading ring is the 12px web ring', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const CloudyButton(
              label: 'Deploy',
              onPressed: _noop,
              loading: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(CloudySpinner),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(paint.size, const Size.square(12));
  });

  testWidgets('light theme picks the light label rule even with a dark well', (
    tester,
  ) async {
    final theme = buildCloudyTheme(brightness: Brightness.light)
        .copyWith(extensions: [CloudyTokens(_latteWithDarkWell())]);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Center(
          child: CloudyButton(label: 'Deploy', onPressed: _noop),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('Deploy'));
    expect(text.style!.color, isNot(cloudyLatte.accentText));
    // Chrome paints the light 50/50 label 0xFF025478 (button_colors_test).
    expect(Color(text.style!.color!.toARGB32()), const Color(0xFF025478));
  });

  testWidgets('android: every size takes a tap in its 48 ring under the '
      'router; iOS keeps the 44 box', (tester) async {
    var taps = 0;
    for (final size in CloudyButtonSize.values) {
      await expectAndroidRing(
        tester,
        build: () =>
            CloudyButton(label: 'Deploy', size: size, onPressed: () => taps++),
        box: find.byType(CloudyButton),
        height: 44,
        count: () => taps,
      );
    }
    await expectAndroidRing(
      tester,
      build: () => CloudyButton(
        onPressed: () => taps++,
        icon: CloudyIcons.settings,
        semanticLabel: 'Settings',
      ),
      box: find.byType(CloudyButton),
      width: 44,
      height: 44,
      count: () => taps,
    );
  });

  testWidgets('android: in a tight row of buttons a tap 1px above the left '
      'one fires it', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(label: 'Cancel', onPressed: () => taps.add('cancel')),
            const SizedBox(width: 8),
            CloudyButton(label: 'Deploy', onPressed: () => taps.add('deploy')),
          ],
        ),
      ),
    );
    final left = tester.getRect(find.byType(CloudyButton).first);
    await tester.tapAt(Offset(left.center.dx, left.top - 1));
    await tester.pumpAndSettle();
    expect(taps, ['cancel']);
  });

  testWidgets('a focused clear button shows the card through it, bg only on '
      'the 1px rim', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: CloudyButton(
            variant: CloudyButtonVariant.secondary,
            label: 'Deploy',
            onPressed: () {},
          ),
        ),
      ),
    );
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    cloudyProbeFocus(tester, body);
    await tester.pumpAndSettle();
    final box = tester.getRect(body);
    final [inside, rim] = await cloudyProbePixels(tester, [
      // Inside the 1px edge, before the label's padding.
      Offset(box.left + 1.5, box.center.dy),
      Offset(box.left - 0.5, box.center.dy),
    ]);
    expect(inside, cloudyArgb(cloudyMocha.surface1));
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });
}
