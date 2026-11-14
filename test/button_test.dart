// CloudyButton behaviour pins: semantics, the coarse tap floor, the jelly
// press transform, reduced motion, disabled, keyboard activation, the label
// family, and the busy fade (the label and the ring on one shared clock, the
// ring out of the layout).
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';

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

  // Going busy fades on the tint clock: the label runs 1 -> 0 and the ring
  // 0 -> 1 on CloudyMotion.standard over CloudyMotion.tint, sampled on
  // consecutive frames, and the box keeps its width throughout.
  testWidgets('going busy fades the label out and the ring in', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop),
      ),
    );
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final width = tester.getSize(body).width;
    double labelOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(of: find.text('Deploy'), matching: find.byType(Opacity))
              .first,
        )
        .opacity;
    double ringOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudySpinner),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop, loading: true),
      ),
    );
    // The flip frame holds the label whole and the ring still absent.
    await tester.pump();
    expect(labelOpacity(), 1);
    var elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        labelOpacity(),
        closeTo(1 - t, 1e-9),
        reason: 'label at ${elapsed}ms',
      );
      expect(ringOpacity(), closeTo(t, 1e-9), reason: 'ring at ${elapsed}ms');
      expect(
        tester.getSize(body).width,
        width,
        reason: 'width at ${elapsed}ms',
      );
    }
    // The fade lands: the label is gone, the ring whole.
    await tester.pump(const Duration(milliseconds: 16));
    expect(labelOpacity(), 0);
    expect(ringOpacity(), 1);
  });

  testWidgets('leaving busy fades the ring out and the label in', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop, loading: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    double labelOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(of: find.text('Deploy'), matching: find.byType(Opacity))
              .first,
        )
        .opacity;
    double ringOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudySpinner),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop),
      ),
    );
    // The flip frame holds the ring whole and the label still gone.
    await tester.pump();
    expect(labelOpacity(), 0);
    expect(ringOpacity(), 1);
    var elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        ringOpacity(),
        closeTo(1 - t, 1e-9),
        reason: 'ring at ${elapsed}ms',
      );
      expect(labelOpacity(), closeTo(t, 1e-9), reason: 'label at ${elapsed}ms');
    }
    // The fade lands: the label is back, the ring gone with it.
    await tester.pump(const Duration(milliseconds: 16));
    expect(labelOpacity(), 1);
    expect(find.byType(CloudySpinner), findsNothing);
  });

  testWidgets('an icon-only button fades the same way', (tester) async {
    Widget app({required bool loading}) => _appPlatform(
      TargetPlatform.macOS,
      CloudyButton(
        onPressed: _noop,
        icon: CloudyIcons.settings,
        semanticLabel: 'Settings',
        loading: loading,
      ),
    );
    await tester.pumpWidget(app(loading: false));
    await tester.pumpAndSettle();
    double glyphOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudyIcon),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    double ringOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudySpinner),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    await tester.pumpWidget(app(loading: true));
    await tester.pump();
    expect(glyphOpacity(), 1);
    var elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        glyphOpacity(),
        closeTo(1 - t, 1e-9),
        reason: 'glyph at ${elapsed}ms',
      );
      expect(ringOpacity(), closeTo(t, 1e-9), reason: 'ring at ${elapsed}ms');
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(glyphOpacity(), 0);
    expect(ringOpacity(), 1);
    // The reverse: the same shared clock fades the ring out and the glyph in.
    await tester.pumpWidget(app(loading: false));
    await tester.pump();
    expect(glyphOpacity(), 0);
    expect(ringOpacity(), 1);
    elapsed = 0;
    for (final step in const [16, 16, 16, 16, 16, 16, 16]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        ringOpacity(),
        closeTo(1 - t, 1e-9),
        reason: 'ring out at ${elapsed}ms',
      );
      expect(
        glyphOpacity(),
        closeTo(t, 1e-9),
        reason: 'glyph in at ${elapsed}ms',
      );
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(glyphOpacity(), 1);
    expect(find.byType(CloudySpinner), findsNothing);
  });

  // The busy ring overlays the content without sizing the box, so a label
  // narrower than the ring's 12px keeps its exact width on every frame of
  // both flips, on the icon-only frame and the coarse floor too.
  testWidgets("the busy ring keeps a one-glyph label's width", (tester) async {
    Future<void> pin({
      required TargetPlatform platform,
      required CloudyButtonSize size,
      required CloudyButtonVariant variant,
      required bool rtl,
      String label = '+',
      bool iconOnly = false,
    }) async {
      final desc =
          '${iconOnly ? 'icon' : label} ${variant.name} ${size.name}'
          '${rtl ? ' rtl' : ''} ${platform.name}';
      Widget app({required bool loading}) => _appPlatform(
        platform,
        Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: iconOnly
              ? CloudyButton(
                  onPressed: _noop,
                  icon: CloudyIcons.settings,
                  semanticLabel: 'Settings',
                  size: size,
                  variant: variant,
                  loading: loading,
                )
              : CloudyButton(
                  label: label,
                  onPressed: _noop,
                  size: size,
                  variant: variant,
                  loading: loading,
                ),
        ),
      );
      await tester.pumpWidget(app(loading: false));
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('cloudyButtonBody'));
      final width = tester.getSize(body).width;
      for (final (loading, leg) in const [
        (true, 'going busy'),
        (false, 'leaving busy'),
      ]) {
        await tester.pumpWidget(app(loading: loading));
        await tester.pump();
        expect(
          tester.getSize(body).width,
          width,
          reason: '$desc: width on the flip frame',
        );
        var elapsed = 0;
        for (final step in const [16, 16, 16, 16, 16, 16, 16, 16]) {
          await tester.pump(Duration(milliseconds: step));
          elapsed += step;
          expect(
            tester.getSize(body).width,
            width,
            reason: '$desc: width at ${elapsed}ms $leg',
          );
        }
      }
    }

    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      for (final size in CloudyButtonSize.values) {
        for (final variant in CloudyButtonVariant.values) {
          for (final rtl in [false, true]) {
            await pin(
              platform: platform,
              size: size,
              variant: variant,
              rtl: rtl,
            );
          }
        }
      }
      for (final glyph in const ['1', 'i', '×']) {
        for (final size in CloudyButtonSize.values) {
          for (final rtl in [false, true]) {
            await pin(
              platform: platform,
              size: size,
              variant: CloudyButtonVariant.primary,
              rtl: rtl,
              label: glyph,
            );
          }
        }
      }
      for (final size in CloudyButtonSize.values) {
        for (final rtl in [false, true]) {
          await pin(
            platform: platform,
            size: size,
            variant: CloudyButtonVariant.primary,
            rtl: rtl,
            iconOnly: true,
          );
        }
      }
    }
  });

  // A flip back mid-fade carries on from the pose on screen: the remaining
  // distance fades on the tint clock from where the swap finds it, never from
  // rest.
  testWidgets('a busy flip back mid-fade carries on from the pose', (
    tester,
  ) async {
    double labelOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(of: find.text('Deploy'), matching: find.byType(Opacity))
              .first,
        )
        .opacity;
    double ringOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudySpinner),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop, loading: true),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final labelPose = labelOpacity();
    final ringPose = ringOpacity();
    expect(ringPose, closeTo(CloudyMotion.standard.transform(48 / 120), 1e-9));
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(label: 'Deploy', onPressed: _noop),
      ),
    );
    await tester.pump();
    expect(labelOpacity(), labelPose, reason: 'the flip frame holds the pose');
    expect(ringOpacity(), ringPose, reason: 'the flip frame holds the pose');
    var elapsed = 0;
    for (final step in const [16, 32, 48]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        labelOpacity(),
        closeTo(labelPose + (1 - labelPose) * t, 1e-9),
        reason: 'label ${elapsed}ms after the flip back',
      );
      expect(
        ringOpacity(),
        closeTo(ringPose * (1 - t), 1e-9),
        reason: 'ring ${elapsed}ms after the flip back',
      );
    }
    // The fade lands: the label back, the ring unmounted.
    await tester.pump(const Duration(milliseconds: 48));
    expect(labelOpacity(), 1);
    expect(find.byType(CloudySpinner), findsNothing);
  });

  testWidgets('an icon-only flip back mid-fade carries on from the pose', (
    tester,
  ) async {
    Widget app({required bool loading}) => _appPlatform(
      TargetPlatform.macOS,
      CloudyButton(
        onPressed: _noop,
        icon: CloudyIcons.settings,
        semanticLabel: 'Settings',
        loading: loading,
      ),
    );
    double glyphOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudyIcon),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    double ringOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byType(CloudySpinner),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await tester.pumpWidget(app(loading: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(loading: true));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final glyphPose = glyphOpacity();
    final ringPose = ringOpacity();
    expect(ringPose, closeTo(CloudyMotion.standard.transform(48 / 120), 1e-9));
    await tester.pumpWidget(app(loading: false));
    await tester.pump();
    expect(glyphOpacity(), glyphPose, reason: 'the flip frame holds the pose');
    expect(ringOpacity(), ringPose, reason: 'the flip frame holds the pose');
    var elapsed = 0;
    for (final step in const [16, 32, 48]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final t = CloudyMotion.standard.transform(math.min(1, elapsed / 120));
      expect(
        glyphOpacity(),
        closeTo(glyphPose + (1 - glyphPose) * t, 1e-9),
        reason: 'glyph ${elapsed}ms after the flip back',
      );
      expect(
        ringOpacity(),
        closeTo(ringPose * (1 - t), 1e-9),
        reason: 'ring ${elapsed}ms after the flip back',
      );
    }
    // The fade lands: the glyph back, the ring unmounted.
    await tester.pump(const Duration(milliseconds: 48));
    expect(glyphOpacity(), 1);
    expect(find.byType(CloudySpinner), findsNothing);
  });

  // The package keeps fades under reduced motion, and under the OS
  // remove-animations flag the preserved clock runs the fade's whole length —
  // the second run, as an Android device with "remove animations" sets both.
  for (final osFlag in [false, true]) {
    testWidgets('the busy fade keeps its length under reduced motion'
        '${osFlag ? ' and the OS remove-animations flag' : ''}', (
      tester,
    ) async {
      if (osFlag) osRemoveAnimations(tester);
      double labelOpacity() => tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.text('Deploy'),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      double ringOpacity() => tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byType(CloudySpinner),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      Widget app({required bool loading}) => _appPlatform(
        TargetPlatform.macOS,
        Builder(
          builder: (context) => MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CloudyButton(
              label: 'Deploy',
              onPressed: _noop,
              loading: loading,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(loading: false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(loading: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));
      final t = CloudyMotion.standard.transform(25 / 120);
      expect(ringOpacity(), closeTo(t, 1e-9), reason: 'ring 25ms in');
      expect(labelOpacity(), closeTo(1 - t, 1e-9), reason: 'label 25ms in');
      // Land the fade so no clock is left running.
      await tester.pump(const Duration(milliseconds: 120));
    });
  }

  // The busy swap changes no semantics and takes no press.
  testWidgets('a busy button keeps its semantics and takes no press', (
    tester,
  ) async {
    var calls = 0;
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        CloudyButton(
          label: 'Deploy',
          onPressed: () {
            calls++;
          },
          loading: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Deploy');
    await tester.tap(find.byType(CloudyButton));
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, 0);
    handle.dispose();
  });
}
