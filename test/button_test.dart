// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton behaviour pins: semantics, the coarse tap floor, the jelly
// press transform, reduced motion, disabled, keyboard activation, the label
// family, the busy fade (the label and the ring on one shared clock, the
// ring out of the layout), and the busy button keeping focus and its ring,
// its click cursor, its hover grow and tint and a press already held, while
// it refuses every new press.
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, SemanticsActionEvent, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/haptics.dart';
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

/// A light palette whose well is dark: a dark/light rule keyed on
/// `well.computeLuminance()` misreads it, so this is the fixture that catches
/// it.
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
  eye: cloudyLatte.eye,
  inkOnEye: cloudyLatte.inkOnEye,
  ink: cloudyLatte.ink,
  cel: cloudyLatte.cel,
  accent2: cloudyLatte.accent2,
  success: cloudyLatte.success,
  warning: cloudyLatte.warning,
  danger: cloudyLatte.danger,
  dangerText: cloudyLatte.dangerText,
  onDanger: cloudyLatte.onDanger,
  successQuiet: cloudyLatte.successQuiet,
  warningQuiet: cloudyLatte.warningQuiet,
  dangerQuiet: cloudyLatte.dangerQuiet,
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

/// The fill the button frame's decoration tween holds this frame.
Color? _frameFill(WidgetTester tester) {
  final decoration = tester
      .widget<Container>(find.byKey(const ValueKey('cloudyButtonBody')))
      .decoration!;
  return (decoration as BoxDecoration).color;
}

/// The transform the press container holds this frame: the hover grow, the
/// press squash and the rest all read off its matrix.
Matrix4 _buttonTransform(WidgetTester tester, String label) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.widgetWithText(CloudyButton, label),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform;

/// Expects [label]'s button to wear [x] across and [y] down this frame.
void _expectScale(
  WidgetTester tester,
  String label,
  double x,
  double y,
  String reason,
) {
  final matrix = _buttonTransform(tester, label);
  expect(matrix.storage[0], closeTo(x, 0.001), reason: '$reason, across');
  expect(matrix.storage[5], closeTo(y, 0.001), reason: '$reason, down');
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

  testWidgets('every size draws 36 on iOS and Android, its ring the 44 floor '
      'under the router', (tester) async {
    final handle = tester.ensureSemantics();
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final size in CloudyButtonSize.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            builder: (context, child) => CloudyHitAreaRouter(child: child!),
            home: Center(
              child: CloudyButton(
                label: 'Deploy',
                size: size,
                onPressed: _noop,
              ),
            ),
          ),
        );
        final reason = '${platform.name} ${size.name}';
        expect(
          tester.getSize(find.byType(CloudyButton)).height,
          CloudyControls.md,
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

  testWidgets('fine platform shows 30/36/44; iOS and Android draw all 36', (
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
          36.0,
          reason: '${platform.name} ${size.name}',
        );
      }
    }
  });

  // `.btn-icon` fixes the width at --ctl and leaves the height to the size
  // class: Chrome lays `.btn.btn-icon.btn-sm` out 36 x 30 on the reference
  // sheet's pager; the coarse block draws both at --ctl.
  testWidgets('the icon form keeps 36 wide, takes its size height; '
      '36 square coarse', (tester) async {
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
          const Size(36, 36),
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
    // Chrome paints the light 50/50 label 0xFF00336C (button_colors_test).
    expect(Color(text.style!.color!.toARGB32()), const Color(0xFF00336C));
  });

  testWidgets('every size takes a tap in its ring under the router: 48 on '
      'Android, 44 on iOS', (tester) async {
    var taps = 0;
    for (final size in CloudyButtonSize.values) {
      await expectPhoneRings(
        tester,
        build: () =>
            CloudyButton(label: 'Deploy', size: size, onPressed: () => taps++),
        box: find.byType(CloudyButton),
        count: () => taps,
      );
    }
    await expectPhoneRings(
      tester,
      build: () => CloudyButton(
        onPressed: () => taps++,
        icon: CloudyIcons.settings,
        semanticLabel: 'Settings',
      ),
      box: find.byType(CloudyButton),
      width: 36,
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

  // The busy swap keeps the role and the label and takes no press.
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

  // A busy button keeps focus and its ring, as the web's `.btn-loading`
  // `<button>` with no `disabled` does: a keyboard user keeps their place
  // while the app works, and Tab goes on to the control after it.
  for (final (how, activate) in <(String, Future<void> Function(WidgetTester))>[
    ('Enter', (t) => t.sendKeyEvent(LogicalKeyboardKey.enter)),
    ('Space', (t) => t.sendKeyEvent(LogicalKeyboardKey.space)),
    (
      'click',
      (t) => t.tap(
        find.widgetWithText(CloudyButton, 'Save'),
        kind: PointerDeviceKind.mouse,
      ),
    ),
  ]) {
    testWidgets('a button its own $how turns busy keeps focus and its ring, '
        'and Tab moves on from it', (tester) async {
      _drawnOnIos();
      final row = _BusyRow();
      await tester.pumpWidget(_app(row.build()));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'Tab reaches Save');

      await activate(tester);
      await tester.pump();
      expect(row.presses, 1);
      expect(row.busy.value, isTrue);
      // Across the busy fade and past it, frame by frame.
      for (var frame = 0; frame < 12; frame++) {
        expect(
          row.save.hasPrimaryFocus,
          isTrue,
          reason: 'focus at frame $frame',
        );
        expect(_ringOf(tester, 'Save'), _paintsRing, reason: 'frame $frame');
        await tester.pump(const Duration(milliseconds: 16));
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.after.hasPrimaryFocus, isTrue, reason: 'Tab goes on');
      await _shiftTab(tester);
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'busy is a stop');
      await _shiftTab(tester);
      expect(row.before.hasPrimaryFocus, isTrue, reason: 'Shift+Tab goes back');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.save.hasPrimaryFocus, isTrue);
      row.busy.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'live again in place');
      expect(_ringOf(tester, 'Save'), _paintsRing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(row.presses, 2, reason: 'the live button fires again');
      row.busy.value = false;
      await tester.pump(const Duration(milliseconds: 200));
    }, variant: _drawnPlatforms);
  }

  testWidgets('a focused busy button runs nothing on a tap, a click, Enter, '
      'Space or a reader tap, and plays no squash or haptic', (tester) async {
    _drawnOnIos();
    final haptics = recordHaptics(tester);
    final handle = tester.ensureSemantics();
    final save = FocusNode();
    addTearDown(save.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    var presses = 0;
    var shortcuts = 0;
    await tester.pumpWidget(
      CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () => shortcuts++,
          const SingleActivator(LogicalKeyboardKey.space): () => shortcuts++,
        },
        child: _app(
          CloudyButton(
            label: 'Save',
            focusNode: save,
            autofocus: true,
            loading: true,
            onPressed: () => presses++,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(save.hasPrimaryFocus, isTrue);

    final button = find.byType(CloudyButton);
    await tester.tap(button);
    await tester.tap(button, kind: PointerDeviceKind.mouse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(button).id,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(presses, 0);
    expect(shortcuts, 0, reason: "the refused keys stay the button's");
    expect(haptics, isEmpty);
    expect(save.hasPrimaryFocus, isTrue, reason: 'a refused press keeps it');

    // The mouse click's hover grow settles before the press leg: a press on a
    // busy button may not squash it off the grow.
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    final press = await tester.startGesture(tester.getCenter(button));
    for (var frame = 0; frame < 4; frame++) {
      _expectScale(
        tester,
        'Save',
        CloudyMotion.hoverScale,
        CloudyMotion.hoverScale,
        'no squash at frame $frame',
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await press.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(presses, 0);
    expect(haptics, isEmpty, reason: 'the held press plays none either');
    handle.dispose();
  }, variant: _drawnPlatforms);

  testWidgets('a busy button reads an enabled, focusable button with no tap '
      'action', (tester) async {
    _drawnOnIos();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', loading: true, onPressed: () {})),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getSemantics(find.byType(CloudyButton)),
      isSemantics(
        isButton: true,
        label: 'Save',
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  }, variant: _drawnPlatforms);

  // The pointer stays live over a busy control: the web's `.btn-loading`
  // keeps `cursor: pointer` and its `:hover` follows the mouse, only a new
  // press dies. The secondary variant pins it on plain tokens: its rest fill
  // is transparent, its hover fill surface2.
  testWidgets('a busy button keeps hearing the pointer: a mouse that enters '
      'while busy raises the hover tint', (tester) async {
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        const CloudyButton(
          label: 'Deploy',
          variant: CloudyButtonVariant.secondary,
          onPressed: _noop,
          loading: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      _frameFill(tester),
      Colors.transparent,
      reason: 'busy rests untinted',
    );

    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(body));
    // The tint's clock: the enter frame holds rest, the fade runs, it lands.
    await tester.pump();
    expect(
      _frameFill(tester),
      Colors.transparent,
      reason: 'the clock starts at rest',
    );
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _frameFill(tester);
    expect(mid, isNot(Colors.transparent), reason: 'the tint runs while busy');
    expect(mid, isNot(cloudyMocha.surface2), reason: 'still mid-fade');
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      _frameFill(tester),
      cloudyMocha.surface2,
      reason: 'the hover tint lands while busy',
    );
  });

  testWidgets('a busy button keeps hearing the pointer: a mouse that leaves '
      'while busy runs the tint back to rest, and busy ending leaves none of '
      'it behind', (tester) async {
    Widget b({required bool loading}) => _appPlatform(
      TargetPlatform.macOS,
      CloudyButton(
        label: 'Deploy',
        variant: CloudyButtonVariant.secondary,
        onPressed: _noop,
        loading: loading,
      ),
    );
    await tester.pumpWidget(b(loading: false));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_frameFill(tester), cloudyMocha.surface2, reason: 'hovered at rest');

    // Busy under the pointer: the hover holds.
    await tester.pumpWidget(b(loading: true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      _frameFill(tester),
      cloudyMocha.surface2,
      reason: 'the hover holds while busy',
    );

    // The pointer leaves while busy: the tint's clock runs back to rest.
    await gesture.moveTo(Offset.zero);
    await tester.pump();
    expect(
      _frameFill(tester),
      cloudyMocha.surface2,
      reason: 'the clock starts on the hover',
    );
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _frameFill(tester);
    expect(
      mid,
      isNot(cloudyMocha.surface2),
      reason: 'the tint leaves while busy',
    );
    expect(mid, isNot(Colors.transparent), reason: 'the clock runs, no jump');
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      _frameFill(tester),
      Colors.transparent,
      reason: 'back to rest while busy',
    );

    // Busy ends with the pointer gone: no hover tint behind.
    await tester.pumpWidget(b(loading: false));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      _frameFill(tester),
      Colors.transparent,
      reason: 'no hover tint behind',
    );
  });

  // The hover grow follows the pointer while busy, as the web's
  // `.btn-loading` still matches `.btn:not(:disabled):hover`: the app turning
  // a hovered button busy shrinks nothing, frame by frame, and busy ending
  // under the pointer grows nothing.
  testWidgets('a hovered button the app turns busy keeps the hover grow under '
      'the pointer, with no shrink dip on the flip', (tester) async {
    Widget b({required bool loading}) => _appPlatform(
      TargetPlatform.macOS,
      CloudyButton(
        label: 'Deploy',
        variant: CloudyButtonVariant.secondary,
        loading: loading,
        onPressed: _noop,
      ),
    );
    await tester.pumpWidget(b(loading: false));
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    const grow = CloudyMotion.hoverScale;
    _expectScale(tester, 'Deploy', grow, grow, 'hovered at rest');
    expect(
      _frameFill(tester),
      cloudyMocha.surface2,
      reason: 'hover tint at rest',
    );

    // The app flips busy under the pointer: the grow and the tint hold, frame
    // by frame across the flip.
    await tester.pumpWidget(b(loading: true));
    for (var frame = 0; frame < 8; frame++) {
      _expectScale(tester, 'Deploy', grow, grow, 'grow at frame $frame');
      expect(
        _frameFill(tester),
        cloudyMocha.surface2,
        reason: 'tint at frame $frame',
      );
      await tester.pump(const Duration(milliseconds: 60));
    }

    // Busy ends with the pointer still there: the grow holds.
    await tester.pumpWidget(b(loading: false));
    for (var frame = 0; frame < 4; frame++) {
      _expectScale(tester, 'Deploy', grow, grow, 'grow back at frame $frame');
      await tester.pump(const Duration(milliseconds: 60));
    }
  });

  testWidgets('a button its own click turns busy keeps the hover grow under '
      'the pointer, with no shrink to rest', (tester) async {
    final busy = ValueNotifier(false);
    addTearDown(busy.dispose);
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        ValueListenableBuilder<bool>(
          valueListenable: busy,
          builder: (context, loading, _) => CloudyButton(
            label: 'Deploy',
            variant: CloudyButtonVariant.secondary,
            loading: loading,
            onPressed: () => busy.value = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('cloudyButtonBody'));
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    const grow = CloudyMotion.hoverScale;
    _expectScale(tester, 'Deploy', grow, grow, 'hovered at rest');

    // The user's click: the press squashes live, the release fires the app's
    // flip. Past the release spring the grow is back and holds while busy.
    await gesture.down(tester.getCenter(body));
    await tester.pump(const Duration(milliseconds: 60));
    await gesture.up();
    await tester.pump();
    expect(busy.value, isTrue, reason: 'the click turned it busy');
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    _expectScale(tester, 'Deploy', grow, grow, 'the grow returns');
    expect(
      _frameFill(tester),
      cloudyMocha.surface2,
      reason: 'the tint holds while busy',
    );

    // Busy ends under the pointer: the grow holds, nothing dips.
    busy.value = false;
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    _expectScale(tester, 'Deploy', grow, grow, 'the grow holds when busy ends');
  });

  // A press already held when the app turns the button busy keeps its squash
  // until release, as the web's `.btn:not(:disabled):active` still matches a
  // `.btn-loading` button; the release fires nothing, and a new press on the
  // busy button never squashes.
  const held = <(PointerDeviceKind, TargetPlatform, double)>[
    (PointerDeviceKind.mouse, TargetPlatform.macOS, CloudyMotion.hoverScale),
    (PointerDeviceKind.touch, TargetPlatform.android, 1),
  ];
  for (final (kind, platform, released) in held) {
    testWidgets('a ${kind.name} press held when the app turns the button busy '
        'keeps its squash until release and fires nothing', (tester) async {
      var presses = 0;
      Widget b({required bool loading}) => _appPlatform(
        platform,
        CloudyButton(
          label: 'Deploy',
          variant: CloudyButtonVariant.secondary,
          loading: loading,
          onPressed: () => presses++,
        ),
      );
      await tester.pumpWidget(b(loading: false));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(CloudyButton));
      final gesture = await tester.createGesture(kind: kind, pointer: 1);
      if (kind == PointerDeviceKind.mouse) {
        await gesture.addPointer(location: center);
        addTearDown(gesture.removePointer);
      }
      await gesture.down(center);
      await tester.pump();
      await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
      const squashX = CloudyMotion.pressScaleX;
      const squashY = CloudyMotion.pressScaleY;
      _expectScale(tester, 'Deploy', squashX, squashY, 'held live');

      // The app flips busy under the held press: the squash holds, frame by
      // frame across the flip.
      await tester.pumpWidget(b(loading: true));
      for (var frame = 0; frame < 8; frame++) {
        _expectScale(
          tester,
          'Deploy',
          squashX,
          squashY,
          'squash at frame $frame',
        );
        await tester.pump(const Duration(milliseconds: 60));
      }

      // The release springs off the squash and runs nothing.
      await gesture.up();
      await tester.pump();
      await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
      _expectScale(tester, 'Deploy', released, released, 'released');
      expect(presses, 0, reason: 'a release on a busy button runs nothing');

      // A new press on the busy button never squashes.
      await gesture.down(center);
      for (var frame = 0; frame < 4; frame++) {
        _expectScale(
          tester,
          'Deploy',
          released,
          released,
          'no new squash at frame $frame',
        );
        await tester.pump(const Duration(milliseconds: 60));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(presses, 0);
    });
  }
}

/// Every platform the button draws itself on: iOS takes the drawn path with
/// no Liquid Glass.
const _drawnPlatforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
});

/// Answers the glass probe with no Liquid Glass, so iOS draws the button.
void _drawnOnIos() {
  CloudyGlassSupport.debugOverride(available: false);
  addTearDown(CloudyGlassSupport.debugReset);
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// The focus ring painter around [label]'s button body.
RenderObject _ringOf(WidgetTester tester, String label) => tester.renderObject(
  find
      .ancestor(
        of: find.descendant(
          of: find.widgetWithText(CloudyButton, label),
          matching: find.byKey(const ValueKey('cloudyButtonBody')),
        ),
        matching: find.byType(CustomPaint),
      )
      .first,
);

/// The keyline, then the accent ring.
final PaintPattern _paintsRing = paints
  ..drrect(color: cloudyMocha.bg)
  ..drrect(color: cloudyMocha.accent);

/// Before, Save and After in a row; Save's own press turns it busy. The
/// test's tear-down disposes its nodes and its notifier.
class _BusyRow {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  _BusyRow() {
    addTearDown(before.dispose);
    addTearDown(save.dispose);
    addTearDown(after.dispose);
    addTearDown(busy.dispose);
  }

  final FocusNode before = FocusNode();
  final FocusNode save = FocusNode();
  final FocusNode after = FocusNode();
  final ValueNotifier<bool> busy = ValueNotifier(false);
  int presses = 0;

  Widget build() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyButton(label: 'Before', focusNode: before, onPressed: _noop),
      ValueListenableBuilder<bool>(
        valueListenable: busy,
        builder: (context, loading, _) => CloudyButton(
          label: 'Save',
          focusNode: save,
          loading: loading,
          onPressed: () {
            presses++;
            busy.value = true;
          },
        ),
      ),
      CloudyButton(label: 'After', focusNode: after, onPressed: _noop),
    ],
  );
}
