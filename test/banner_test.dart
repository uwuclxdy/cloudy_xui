// CloudyBanner pins: the callout's material (6 percent status tint over
// surface1, lit edge, r2) on 12/16 padding; the variant's sprite glyph at
// 16px in the status colour; the title and text treatments; the wrapping row
// (components.css "---- Banner ----": the body on a 200px basis, the actions
// and the close ending a wrapped row at the right edge); the 30px / 44px
// `.close` with the remove hover; the `.closing` exit before onDismiss; and
// the live region. The contrast pins are the web's own readings beside the
// rule, an independent source for the mixes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/banner.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/content_inset.dart';
import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 600,
  bool reduceMotion = false,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

/// The colours the `boundary` repaint boundary paints at column [x], one per
/// row in [ys], at 1x.
Future<List<Color>> _rows(
  WidgetTester tester, {
  required int x,
  required List<int> ys,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('boundary')),
  );
  final (bytes, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (data!, width);
  }))!;
  return [
    for (final y in ys)
      Color.fromARGB(
        bytes.getUint8((y * width + x) * 4 + 3),
        bytes.getUint8((y * width + x) * 4),
        bytes.getUint8((y * width + x) * 4 + 1),
        bytes.getUint8((y * width + x) * 4 + 2),
      ),
  ];
}

/// A painted pixel against an expected colour, within one 8-bit level per
/// channel.
void _expectPixel(Color actual, Color expected, String reason) {
  int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  for (final shift in [16, 8, 0]) {
    expect(
      (ch(actual, shift) - ch(expected, shift)).abs(),
      lessThanOrEqualTo(1),
      reason:
          '$reason: ${actual.toARGB32().toRadixString(16)} vs '
          '${expected.toARGB32().toRadixString(16)}',
    );
  }
}

/// The 8-bit colour a mix paints as, what a Chrome pixel read compares to.
Color _painted(Color c) => Color(c.toARGB32());

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

const _title = 'Your card expires in 6 days';
const _text = 'Runs keep going until 7 september, then queue.';

CloudyBanner _full({
  CloudyBannerVariant variant = CloudyBannerVariant.warning,
  VoidCallback? onDismiss,
}) => CloudyBanner(
  variant: variant,
  title: _title,
  text: _text,
  actions: [
    CloudyButton(
      key: const ValueKey('action'),
      label: 'Update card',
      size: CloudyButtonSize.sm,
      onPressed: () {},
    ),
  ],
  onDismiss: onDismiss ?? () {},
  dismissLabel: 'Dismiss the card notice',
);

final Finder _body = find.byKey(const ValueKey('cloudyBannerBody'));
final Finder _textBox = find.byKey(const ValueKey('cloudyBannerText'));
final Finder _close = find.byKey(const ValueKey('cloudyBannerClose'));
final Finder _action = find.byKey(const ValueKey('action'));

void main() {
  testWidgets('the lit edge takes no layout: the content sits 12px in', (
    tester,
  ) async {
    // `.banner { padding: var(--space-3) var(--space-4) }` under `--lit-1`,
    // an inset box-shadow: a top edge dark, a bottom edge light.
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        _app(const CloudyBanner(text: _text), brightness: brightness),
      );
      final insets = contentInsets(tester, _body);
      expect(insets.top, 12, reason: brightness.name);
      expect(insets.bottom, 12, reason: brightness.name);
    }
  });

  testWidgets('each variant tints surface1 6 percent and draws its glyph', (
    tester,
  ) async {
    // web: Chrome 155's paint of `.banner-<variant>`'s `color-mix(in srgb,
    // var(--<status>) 6%, var(--surface-1))`, dark (a screenshot pixel).
    for (final (variant, status, glyph, web) in [
      (
        CloudyBannerVariant.info,
        cloudyMocha.accent,
        CloudyIcons.info,
        0xFF2F3545,
      ),
      (
        CloudyBannerVariant.success,
        cloudyMocha.success,
        CloudyIcons.success,
        0xFF30373F,
      ),
      (
        CloudyBannerVariant.warning,
        cloudyMocha.warning,
        CloudyIcons.warning,
        0xFF36363D,
      ),
      (
        CloudyBannerVariant.danger,
        cloudyMocha.danger,
        CloudyIcons.error,
        0xFF37313F,
      ),
    ]) {
      await tester.pumpWidget(
        _app(CloudyBanner(text: _text, variant: variant)),
      );
      final box = tester.widget<Container>(_body);
      final deco = box.decoration! as BoxDecoration;
      expect(Color(deco.color!.toARGB32()), Color(web), reason: variant.name);
      expect(deco.borderRadius, CloudyRadii.allR2);
      expect(deco.border, cloudyMocha.litEdge);
      expect(
        box.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );
      final icon = tester.widget<CloudyIcon>(find.byType(CloudyIcon));
      expect(icon.icon, glyph, reason: variant.name);
      expect(tester.getSize(find.byType(CloudyIcon)), const Size(16, 16));
      expect(
        tester
            .widget<IconTheme>(
              find
                  .ancestor(
                    of: find.byType(CloudyIcon),
                    matching: find.byType(IconTheme),
                  )
                  .first,
            )
            .data
            .color,
        status,
        reason: variant.name,
      );
    }
  });

  testWidgets('title and text take the panel treatments', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyBanner(title: _title, text: _text)),
    );
    final title = tester.widget<Text>(find.text(_title)).style!;
    expect(title.fontSize, 14);
    expect(title.fontWeight, FontWeight.w500);
    expect(title.height, 1.35);
    expect(title.color, cloudyMocha.text);
    final text = tester.widget<Text>(find.text(_text)).style!;
    expect(text.fontSize, 14);
    expect(text.fontWeight, FontWeight.w400);
    expect(text.height, 1.55);
    expect(text.color, cloudyMocha.text2);
    expect(
      tester.getTopLeft(find.text(_text)).dy -
          tester.getBottomLeft(find.text(_title)).dy,
      2,
    );
  });

  test('every text level and the glyph clear their floors on every tint', () {
    // Worst pair over the four tints and the remove hover beside
    // `.close:hover`, read off Chrome 155's painted pixels of the web rules
    // (components.css "---- Banner ----", 2026-10-16). The ratios its comment
    // writes measure the declared colours, up to 0.033 off the paint. The
    // tints themselves, info / success / warning / danger, are Chrome's too.
    for (final (p, tints, title, body, icon, close, hover) in [
      (
        cloudyMocha,
        const [0xFF2F3545, 0xFF30373F, 0xFF36363D, 0xFF37313F],
        8.848,
        6.380,
        4.756,
        4.809,
        6.634,
      ),
      (
        cloudyLatte,
        const [0xFFEBF5FB, 0xFFECF5F3, 0xFFF5F4EE, 0xFFF9F0F4],
        12.245,
        7.623,
        4.234,
        5.360,
        4.887,
      ),
    ]) {
      for (final v in CloudyBannerVariant.values) {
        expect(
          _painted(cloudyBannerTint(p, v)),
          Color(tints[v.index]),
          reason: v.name,
        );
      }
      double worst(Color Function(CloudyBannerVariant) fg) =>
          CloudyBannerVariant.values
              .map((v) => _contrast(fg(v), _painted(cloudyBannerTint(p, v))))
              .reduce((a, b) => a < b ? a : b);
      expect(worst((_) => p.text), closeTo(title, 0.01));
      expect(worst((_) => p.text2), closeTo(body, 0.01));
      expect(worst((v) => cloudyBannerStatus(p, v)), closeTo(icon, 0.01));
      expect(worst((_) => p.text3), closeTo(close, 0.01));
      final h = cloudyBannerCloseColors(p, hovered: true);
      expect(_contrast(h.glyph, h.fill), closeTo(hover, 0.01));
      expect(worst((_) => p.text2), greaterThanOrEqualTo(4.5));
      expect(worst((_) => p.text3), greaterThanOrEqualTo(4.5));
      expect(worst((v) => cloudyBannerStatus(p, v)), greaterThanOrEqualTo(3));
    }
  });

  testWidgets('a wide banner keeps one row, the close at its right edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_full()));
    final body = tester.getRect(_body);
    final close = tester.getRect(_close);
    final action = tester.getRect(_action);
    final glyph = tester.getRect(find.byType(CloudyIcon).first);
    final text = tester.getRect(_textBox);
    expect(glyph.left, body.left + 16);
    expect(text.left, glyph.right + 12);
    expect(close.right, body.right - 16);
    expect(close.size, const Size(30, 30));
    // The action and the close sit side by side, both after the grown body.
    expect(action.right + 12, closeTo(close.left, 0.01));
    expect(text.right + 12, closeTo(action.left, 0.01));
    // One row: every item centres on the row's own centre.
    expect(close.center.dy, closeTo(text.center.dy, 0.01));
    expect(glyph.center.dy, closeTo(text.center.dy, 0.01));
  });

  testWidgets('390: a one-sentence banner leaves the body 256px', (
    tester,
  ) async {
    // components.css: "390 leaves 256px beside the icon and the close", the
    // banner on a 390 viewport's page column (390 - 2 * 16 = 358 wide).
    await tester.pumpWidget(
      _app(
        CloudyBanner(text: _text, onDismiss: () {}, dismissLabel: 'Dismiss'),
        width: 358,
      ),
    );
    expect(tester.getSize(_textBox).width, 256);
    expect(
      tester.getCenter(_close).dy,
      closeTo(tester.getCenter(_textBox).dy, 0.01),
    );
  });

  testWidgets('390: the actions drop to their own row and end at the right', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_full(), width: 358));
    final body = tester.getRect(_body);
    final text = tester.getRect(_textBox);
    final action = tester.getRect(_action);
    final close = tester.getRect(_close);
    // Row one: the glyph and the body, grown to the inner width.
    expect(text.width, 358 - 32 - 16 - 12);
    // Row two, 12px under row one: the action then the close, at the end.
    expect(action.top, greaterThan(text.bottom));
    expect(close.right, body.right - 16);
    expect(action.right + 12, closeTo(close.left, 0.01));
    expect(close.center.dy, closeTo(action.center.dy, 0.01));
  });

  testWidgets('the close is 30px fine and 44px coarse, its glyph 14px', (
    tester,
  ) async {
    for (final (platform, side) in [
      (TargetPlatform.macOS, 30.0),
      (TargetPlatform.iOS, 44.0),
      (TargetPlatform.android, 44.0),
    ]) {
      await tester.pumpWidget(_app(_full(), platform: platform));
      // MaterialApp animates a theme change; settle onto the new platform.
      await tester.pumpAndSettle();
      expect(tester.getSize(_close), Size(side, side), reason: '$platform');
      expect(
        tester.getSize(
          find.descendant(of: _close, matching: find.byType(CloudyIcon)),
        ),
        const Size(14, 14),
      );
    }
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_full(), platform: TargetPlatform.iOS));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('the close takes the remove hover over the tint duration', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_full()));
    Color fill() =>
        (tester.widget<AnimatedContainer>(_close).decoration! as BoxDecoration)
            .color!;
    Color glyph() => tester
        .widget<IconTheme>(
          find
              .ancestor(
                of: find.descendant(
                  of: _close,
                  matching: find.byType(CloudyIcon),
                ),
                matching: find.byType(IconTheme),
              )
              .first,
        )
        .data
        .color!;
    expect(glyph(), cloudyMocha.text3);
    expect(fill().a, 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_close));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(glyph(), cloudyMocha.danger);
    expect(fill(), cloudyMocha.well);
    await mouse.removePointer();
  });

  testWidgets('dismissing plays the exit, then calls onDismiss once', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(_app(_full(onDismiss: () => calls++)));
    await tester.tap(_close);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear ~/ 2);
    expect(calls, 0);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: _body, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, inExclusiveRange(0, 1));
    final shift = tester
        .widget<Transform>(
          find.ancestor(of: _body, matching: find.byType(Transform)).first,
        )
        .transform
        .getTranslation()
        .y;
    expect(shift, inExclusiveRange(-4, 0));
    await tester.pump(CloudyMotion.outNear);
    expect(calls, 1);
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(of: _body, matching: find.byType(Opacity)).first,
          )
          .opacity,
      0,
    );
    expect(
      tester
          .widget<Transform>(
            find.ancestor(of: _body, matching: find.byType(Transform)).first,
          )
          .transform
          .getTranslation()
          .y,
      -4,
    );
  });

  testWidgets('reduced motion keeps the fade and drops the rise', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(_full(onDismiss: () => calls++), reduceMotion: true),
    );
    await tester.tap(_close);
    await tester.pump();
    await tester.pump(CloudyMotion.outNear ~/ 2);
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(of: _body, matching: find.byType(Opacity)).first,
          )
          .opacity,
      inExclusiveRange(0, 1),
    );
    expect(
      tester
          .widget<Transform>(
            find.ancestor(of: _body, matching: find.byType(Transform)).first,
          )
          .transform
          .getTranslation()
          .y,
      0,
    );
    await tester.pump(CloudyMotion.outNear);
    expect(calls, 1);
  });

  testWidgets('Enter on the focused close dismisses', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(_full(onDismiss: () => calls++)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab); // the action
    await tester.sendKeyEvent(LogicalKeyboardKey.tab); // the close
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('the focused close rings over the bg keyline', (tester) async {
    await tester.pumpWidget(_app(_full(onDismiss: () {})));
    cloudyProbeFocus(tester, _close);
    await tester.pumpAndSettle();
    final box = tester.getSize(_close);
    final ring = find
        .ancestor(of: _close, matching: find.byType(CustomPaint))
        .first;
    // No `.close` rule sets a box-shadow, so `.banner .close:focus-visible`
    // keeps the base `0 0 0 1px var(--bg)`.
    expect(
      tester.renderObject(ring),
      paints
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

  testWidgets('a live region; the close is a named button, the glyph silent', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_full()));
    expect(
      tester.getSemantics(_close),
      matchesSemantics(
        label: 'Dismiss the card notice',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    final region = tester.getSemantics(_body);
    var node = region;
    while (!node.flagsCollection.isLiveRegion && node.parent != null) {
      node = node.parent!;
    }
    expect(node.flagsCollection.isLiveRegion, isTrue);
    final labels = <String>[];
    void walk(SemanticsNode n) {
      if (n.label.isNotEmpty) labels.add(n.label);
      n.visitChildren((c) {
        walk(c);
        return true;
      });
    }

    walk(node);
    // The title and the text announce as one condition.
    expect(labels, [
      '$_title\n$_text',
      'Update card',
      'Dismiss the card notice',
    ]);
    handle.dispose();
  });

  testWidgets('no dismiss and no actions: only the glyph and the body', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyBanner(text: _text)));
    expect(_close, findsNothing);
    expect(find.byType(Wrap), findsNothing);
  });

  testWidgets('a spinner (any widget) can take the icon slot', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyBanner(
          text: _text,
          icon: SizedBox(key: ValueKey('busy')),
        ),
      ),
    );
    expect(find.byType(CloudyIcon), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey('busy'))),
      const Size(16, 16),
    );
  });

  group('the bleed form', () {
    Future<void> pumpAt(WidgetTester tester, double viewport) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(viewport, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          CloudyBanner(
            bleed: true,
            text: _text,
            onDismiss: () {},
            dismissLabel: 'Dismiss',
          ),
          width: viewport,
        ),
      );
    }

    testWidgets('square, a line-soft bottom edge over the lit top', (
      tester,
    ) async {
      await pumpAt(tester, 1440);
      final deco =
          tester.widget<Container>(_body).decoration!
              as CloudyLitEdgeDecoration;
      expect(deco.borderRadius, isNull);
      expect(deco.border, cloudyMocha.litEdge);
      expect(
        deco.layoutBorder,
        Border(bottom: BorderSide(color: cloudyMocha.lineSoft)),
      );
      expect(tester.getSize(_body).width, 1440);
    });

    testWidgets('the lit edge paints in both themes and takes no layout; the '
        'line-soft bottom takes 1px', (tester) async {
      // `.banner { box-shadow: var(--lit-1) }` is an inset shadow: it paints
      // inside the padding box and moves nothing, a top edge dark and a
      // bottom edge light; `.banner-bleed { border-bottom: 1px solid
      // var(--line-soft) }` is a real border under it. So the content sits
      // 12px under the top and 13px over the bottom, the last row is
      // line-soft and the lit edge sits on the row its theme names.
      for (final (brightness, p) in [
        (Brightness.dark, cloudyMocha),
        (Brightness.light, cloudyLatte),
      ]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1440, 900);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(
            RepaintBoundary(
              key: const ValueKey('boundary'),
              child: CloudyBanner(
                bleed: true,
                text: _text,
                onDismiss: () {},
                dismissLabel: 'Dismiss',
              ),
            ),
            brightness: brightness,
            width: 1440,
          ),
        );
        // The theme swap animates: read the pixels once it lands.
        await tester.pumpAndSettle();
        final height = tester.getSize(_body).height.round();
        final rows = await _rows(
          tester,
          x: 4,
          ys: [0, 1, height - 2, height - 1],
        );
        final tint = cloudyBannerTint(p, CloudyBannerVariant.info);
        final lit = brightness == Brightness.dark
            ? p.litEdge.top.color
            : p.litEdge.bottom.color;
        final litRow = Color.alphaBlend(lit, tint);
        final line = Color.alphaBlend(p.lineSoft, tint);
        final expected = brightness == Brightness.dark
            ? [litRow, tint, tint, line]
            : [tint, tint, litRow, line];
        for (var i = 0; i < rows.length; i++) {
          _expectPixel(rows[i], expected[i], '${brightness.name} row $i');
        }
        final insets = contentInsets(tester, _body);
        expect(insets.top, 12, reason: brightness.name);
        expect(insets.bottom, 13, reason: brightness.name);
      }
    });

    testWidgets('1440: the row holds to the column, on the first word', (
      tester,
    ) async {
      // components.css: the inner column is --page-w minus the page gutter,
      // "measured 120 against 152 at a 1440 viewport": the first word at 152.
      await pumpAt(tester, 1440);
      final inner = tester.getRect(
        find.byKey(const ValueKey('cloudyBannerInner')),
      );
      expect(inner.width, 1200 - 2 * 32);
      expect(inner.left, 152);
      expect(tester.getTopLeft(find.byType(CloudyIcon).first).dx, 152);
      expect(tester.getTopRight(_close).dx, 1440 - 152);
    });

    testWidgets('769: the gutter is 32px; 768 and under: 16px', (tester) async {
      for (final (viewport, gutter) in [(769.0, 32.0), (768.0, 16.0)]) {
        await pumpAt(tester, viewport);
        expect(
          tester.getTopLeft(find.byType(CloudyIcon).first).dx,
          gutter,
          reason: '$viewport',
        );
        expect(
          tester.getTopRight(_close).dx,
          viewport - gutter,
          reason: '$viewport',
        );
      }
    });
  });

  testWidgets('the role is status, alert on danger; the live region holds', (
    tester,
  ) async {
    // status.md: `role="status"`, or `role="alert"` for the danger variant.
    // The framework forbids a role and a live region on one node, and only
    // the live region flag announces on iOS and Android, so a role node
    // wraps a live region node.
    final handle = tester.ensureSemantics();
    for (final (variant, role) in [
      (CloudyBannerVariant.info, SemanticsRole.status),
      (CloudyBannerVariant.success, SemanticsRole.status),
      (CloudyBannerVariant.warning, SemanticsRole.status),
      (CloudyBannerVariant.danger, SemanticsRole.alert),
    ]) {
      await tester.pumpWidget(_app(_full(variant: variant)));
      final live = tester.getSemantics(_body);
      expect(live.flagsCollection.isLiveRegion, isTrue, reason: variant.name);
      expect(live.label, '$_title\n$_text', reason: variant.name);
      final roleNode = live.parent!;
      expect(roleNode.getSemanticsData().role, role, reason: variant.name);
      expect(
        roleNode.flagsCollection.isLiveRegion,
        isFalse,
        reason: variant.name,
      );
    }
    handle.dispose();
  });

  testWidgets('android: the close takes a tap in its 48 ring under the '
      'router; iOS keeps the box', (tester) async {
    var dismissed = 0;
    await expectAndroidRing(
      tester,
      build: () =>
          SizedBox(width: 600, child: _full(onDismiss: () => dismissed++)),
      box: _close,
      width: 44,
      height: 44,
      count: () => dismissed,
    );
  });
}
