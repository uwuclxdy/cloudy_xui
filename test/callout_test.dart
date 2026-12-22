// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCallout pins: the bare callout on surface1 with a text3 glyph, a
// status variant's 6 percent tint over surface1 with its glyph in the status
// colour; the card's drawn line, r2 and the 12/20 padding in flow; the title
// and body treatments; the wrapping row (components.css "---- Callout / alert
// ----": the text on a 200px basis, the actions and the close ending a wrapped
// row at the right edge); the 30px / 36px `.close` with the remove hover; the
// `callout-out` exit before onDismiss; the bleed form; and the live region.
// The tints are Chrome's paint of the web rules and the contrast pins are
// computed from those pixels and the Chrome-pinned token hexes, never read
// back off the widget.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/glass.dart' show CloudyGlassShape;
import 'package:cloudy_xui/src/surface.dart'
    show CloudyLitEdgeDecoration, CloudyPanelSurface;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/content_inset.dart';
import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/table_announce.dart';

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

/// The view y of the first alphabetic baseline [text] draws.
double _baselineOfText(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  final baseline = paragraph.getDryBaseline(
    paragraph.constraints,
    TextBaseline.alphabetic,
  )!;
  return paragraph.localToGlobal(Offset(0, baseline)).dy;
}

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

CloudyCallout _full({
  CloudyCalloutVariant variant = CloudyCalloutVariant.warning,
  VoidCallback? onDismiss,
  bool pageNotice = false,
}) => CloudyCallout(
  variant: variant,
  title: _title,
  body: _text,
  pageNotice: pageNotice,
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

final Finder _body = find.byKey(const ValueKey('cloudyCalloutBody'));
final Finder _textBox = find.byKey(const ValueKey('cloudyCalloutText'));
final Finder _close = find.byKey(const ValueKey('cloudyCalloutClose'));
final Finder _action = find.byKey(const ValueKey('action'));

Color _glyphColour(WidgetTester tester) => tester
    .widget<IconTheme>(
      find
          .ancestor(
            of: find.byType(CloudyIcon),
            matching: find.byType(IconTheme),
          )
          .first,
    )
    .data
    .color!;

void main() {
  testWidgets('the drawn line takes no layout: the content sits 12px in', (
    tester,
  ) async {
    // `.callout { padding: var(--space-5); padding-block: var(--space-3) }`
    // under `box-shadow: 0 0 0 1px var(--card-line)`, drawn outside the box.
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        _app(
          const CloudyCallout(title: _title, body: _text),
          brightness: brightness,
        ),
      );
      final insets = contentInsets(tester, _body);
      expect(insets.top, 12, reason: brightness.name);
      expect(insets.bottom, 12, reason: brightness.name);
    }
  });

  testWidgets('each variant paints its ground, the card line and its glyph', (
    tester,
  ) async {
    // web: the bare `.callout { background: var(--surface-1) }` and its icon
    // `--text-3`; a status ground is Chrome's paint of
    // `color-mix(in srgb, var(--<status>) 6%, var(--surface-1))`, dark.
    // Warning's red sits on the half level, 49.499997 of 255: Chrome paints
    // #313643, the palette's six-decimal channels round it to #323643.
    for (final (variant, status, glyph, web) in [
      (
        CloudyCalloutVariant.neutral,
        cloudyMocha.text3,
        CloudyIcons.info,
        0xFF262D40,
      ),
      (
        CloudyCalloutVariant.success,
        cloudyMocha.success,
        CloudyIcons.success,
        0xFF2C3846,
      ),
      (
        CloudyCalloutVariant.warning,
        cloudyMocha.warning,
        CloudyIcons.warning,
        0xFF323643,
      ),
      (
        CloudyCalloutVariant.danger,
        cloudyMocha.danger,
        CloudyIcons.error,
        0xFF333648,
      ),
    ]) {
      await tester.pumpWidget(
        _app(CloudyCallout(title: _title, body: _text, variant: variant)),
      );
      final box = tester.widget<Container>(_body);
      final deco = box.decoration! as BoxDecoration;
      expect(Color(deco.color!.toARGB32()), Color(web), reason: variant.name);
      expect(deco.borderRadius, CloudyRadii.allR2);
      expect(deco.border, isNull, reason: 'no lit edge in flow');
      expect(deco.boxShadow, [cloudyMocha.cardLine]);
      expect(
        box.padding,
        const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      );
      final icon = tester.widget<CloudyIcon>(find.byType(CloudyIcon));
      expect(icon.icon, glyph, reason: variant.name);
      expect(tester.getSize(find.byType(CloudyIcon)), const Size(16, 16));
      expect(_glyphColour(tester), status, reason: variant.name);
    }
  });

  testWidgets('the default is neutral in both themes', (tester) async {
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      await tester.pumpWidget(
        _app(
          const CloudyCallout(title: _title, body: _text),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      final deco = tester.widget<Container>(_body).decoration! as BoxDecoration;
      expect(deco.color, p.surface1, reason: brightness.name);
      expect(_glyphColour(tester), p.text3, reason: brightness.name);
    }
  });

  testWidgets('title and body take the panel treatments', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyCallout(title: _title, body: _text)),
    );
    // `.callout-title { font: 500 var(--t-3)/1.3 }`, `.callout-body {
    // font-size: var(--t-2); color: var(--text-2) }`.
    final title = tester.widget<Text>(find.text(_title)).style!;
    expect(title.fontSize, 14);
    expect(title.fontWeight, FontWeight.w500);
    expect(title.height, 1.3);
    expect(title.color, cloudyMocha.text);
    final body = tester.widget<Text>(find.text(_text)).style!;
    expect(body.fontSize, 12);
    expect(body.fontWeight, FontWeight.w400);
    expect(body.color, cloudyMocha.text2);
    expect(
      tester.getTopLeft(find.text(_text)).dy -
          tester.getBottomLeft(find.text(_title)).dy,
      2,
    );
  });

  test('every text level and the glyph clear their floors on every ground', () {
    // Worst pair over the bare ground and the three tints, and the remove
    // hover beside `.close:hover`, from Chrome's paint of the three tints and
    // the token hexes tokens_test pins against Chrome; the ratios computed off
    // those pixels. Two reds sit on a half level and land one level off Chrome:
    // dark warning (see above) and light success, 236.515 of 255, which Chrome
    // paints 0xEC.
    for (final (p, grounds, title, body, icon, close, hover) in [
      (
        cloudyMocha,
        const [0xFF262D40, 0xFF2C3846, 0xFF323643, 0xFF333648],
        10.344,
        8.277,
        7.341,
        7.568,
        10.815,
      ),
      (
        cloudyLatte,
        const [0xFFFCFDFF, 0xFFEDF3F3, 0xFFF3F2F0, 0xFFF6EEF3],
        17.026,
        9.372,
        8.357,
        8.809,
        7.613,
      ),
    ]) {
      for (final v in CloudyCalloutVariant.values) {
        expect(
          _painted(cloudyCalloutGround(p, v)),
          Color(grounds[v.index]),
          reason: v.name,
        );
      }
      double worst(Color Function(CloudyCalloutVariant) fg) =>
          CloudyCalloutVariant.values
              .map((v) => _contrast(fg(v), _painted(cloudyCalloutGround(p, v))))
              .reduce((a, b) => a < b ? a : b);
      expect(worst((_) => p.text), closeTo(title, 0.01));
      expect(worst((_) => p.text2), closeTo(body, 0.01));
      expect(worst((v) => cloudyCalloutStatus(p, v)), closeTo(icon, 0.01));
      expect(worst((_) => p.text3), closeTo(close, 0.01));
      final h = cloudyCalloutCloseColors(p, hovered: true);
      expect(_contrast(h.glyph, h.fill), closeTo(hover, 0.01));
      expect(worst((_) => p.text2), greaterThanOrEqualTo(4.5));
      expect(worst((_) => p.text3), greaterThanOrEqualTo(4.5));
      expect(worst((v) => cloudyCalloutStatus(p, v)), greaterThanOrEqualTo(3));
    }
  });

  testWidgets('a wide callout keeps one row, the close at its right edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_full()));
    final body = tester.getRect(_body);
    final close = tester.getRect(_close);
    final action = tester.getRect(_action);
    final glyph = tester.getRect(find.byType(CloudyIcon).first);
    final text = tester.getRect(_textBox);
    expect(glyph.left, body.left + 20);
    expect(text.left, glyph.right + 12);
    expect(close.right, body.right - 20);
    expect(close.size, const Size(30, 30));
    // The action and the close sit side by side, both after the grown text.
    expect(action.right + 12, closeTo(close.left, 0.01));
    expect(text.right + 12, closeTo(action.left, 0.01));
    // One row: every item centres on the row's own centre.
    expect(close.center.dy, closeTo(text.center.dy, 0.01));
    expect(glyph.center.dy, closeTo(text.center.dy, 0.01));
  });

  testWidgets('390: a one-sentence callout keeps the close on its row', (
    tester,
  ) async {
    // The callout on a 390 viewport's page column (390 - 2 * 16 = 358
    // wide): 358 - 2 * 20 padding - the 16px glyph - two 12px gaps - the 30px
    // close leaves the text 248px, over its 200px basis.
    await tester.pumpWidget(
      _app(
        CloudyCallout(
          title: _title,
          body: _text,
          onDismiss: () {},
          dismissLabel: 'Dismiss',
        ),
        width: 358,
      ),
    );
    expect(tester.getSize(_textBox).width, 248);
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
    // Row one: the glyph and the text, grown to the inner width.
    expect(text.width, 358 - 40 - 16 - 12);
    // Row two, under row one: the action then the close, at the end.
    expect(action.top, greaterThan(text.bottom));
    expect(close.right, body.right - 20);
    expect(action.right + 12, closeTo(close.left, 0.01));
    expect(close.center.dy, closeTo(action.center.dy, 0.01));
  });

  testWidgets('the close is 30px fine and 36px coarse, its glyph 14px', (
    tester,
  ) async {
    for (final (platform, side) in [
      (TargetPlatform.macOS, 30.0),
      (TargetPlatform.iOS, 36.0),
      (TargetPlatform.android, 36.0),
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
    // The 36 box's 44 ring is the iOS target under the router an app holds.
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(routedApp(TargetPlatform.iOS, _full()));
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
    Opacity opacity() => tester.widget<Opacity>(
      find.ancestor(of: _body, matching: find.byType(Opacity)).first,
    );
    double shift() => tester
        .widget<Transform>(
          find.ancestor(of: _body, matching: find.byType(Transform)).first,
        )
        .transform
        .getTranslation()
        .y;
    expect(opacity().opacity, inExclusiveRange(0, 1));
    expect(shift(), inExclusiveRange(-4, 0));
    await tester.pump(CloudyMotion.outNear);
    expect(calls, 1);
    expect(opacity().opacity, 0);
    expect(shift(), -4);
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
    // No `.close` rule sets a box-shadow, so `.callout .close:focus-visible`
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
    await tester.pumpWidget(_app(_full(pageNotice: true)));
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
    // The title and the body announce as one condition.
    expect(labels, [
      '$_title\n$_text',
      'Update card',
      'Dismiss the card notice',
    ]);
    handle.dispose();
  });

  testWidgets('no dismiss and no actions: only the glyph and the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyCallout(title: _title, body: _text)),
    );
    expect(_close, findsNothing);
    expect(find.byType(Wrap), findsNothing);
  });

  testWidgets('a spinner (any widget) can take the icon slot', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyCallout(
          title: _title,
          body: _text,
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

  testWidgets('a long unbroken token wraps inside the box', (tester) async {
    const hash =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await tester.pumpWidget(
      _app(const CloudyCallout(title: _title, body: hash), width: 200),
    );
    final size = tester.getSize(
      find.byKey(const ValueKey('cloudyCalloutBodyText')),
    );
    expect(size.height, greaterThan(30));
  });

  group('the bleed form', () {
    Future<void> pumpAt(WidgetTester tester, double viewport) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(viewport, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          CloudyCallout(
            bleed: true,
            title: _title,
            body: _text,
            onDismiss: () {},
            dismissLabel: 'Dismiss',
          ),
          width: viewport,
        ),
      );
    }

    testWidgets('square, a line-soft bottom edge under the lit edge', (
      tester,
    ) async {
      await pumpAt(tester, 1440);
      final deco =
          tester.widget<Container>(_body).decoration!
              as CloudyLitEdgeDecoration;
      expect(deco.borderRadius, BorderRadius.zero);
      expect(deco.border, cloudyMocha.litEdge);
      expect(deco.boxShadow, isNull, reason: 'no card line on the bleed');
      expect(
        deco.layoutBorder,
        Border(bottom: BorderSide(color: cloudyMocha.lineSoft)),
      );
      expect(tester.getSize(_body).width, 1440);
    });

    testWidgets('the lit edge paints in both themes and takes no layout; the '
        'line-soft bottom takes 1px', (tester) async {
      // `.callout-bleed { box-shadow: var(--lit-1) }` is an inset shadow: it
      // paints inside the padding box and moves nothing, a top edge dark and
      // a bottom edge light; `border-bottom: 1px solid var(--line-soft)` is a
      // real border under it. So the content sits 12px under the top and 13px
      // over the bottom, the last row is line-soft and the lit edge sits on
      // the row its theme names.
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
              child: CloudyCallout(
                bleed: true,
                title: _title,
                body: _text,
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
        final ground = p.surface1;
        final lit = brightness == Brightness.dark
            ? p.litEdge.top.color
            : p.litEdge.bottom.color;
        final litRow = Color.alphaBlend(lit, ground);
        final line = Color.alphaBlend(p.lineSoft, ground);
        final expected = brightness == Brightness.dark
            ? [litRow, ground, ground, line]
            : [ground, ground, litRow, line];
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
        find.byKey(const ValueKey('cloudyCalloutInner')),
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
      (CloudyCalloutVariant.neutral, SemanticsRole.status),
      (CloudyCalloutVariant.success, SemanticsRole.status),
      (CloudyCalloutVariant.warning, SemanticsRole.status),
      (CloudyCalloutVariant.danger, SemanticsRole.alert),
    ]) {
      await tester.pumpWidget(_app(_full(variant: variant, pageNotice: true)));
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

  testWidgets('a title-less callout draws and announces only its body', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyCallout(
          body: _text,
          onDismiss: () {},
          dismissLabel: 'Dismiss',
          pageNotice: true,
        ),
      ),
    );
    final texts = tester.widgetList<Text>(
      find.descendant(of: _textBox, matching: find.byType(Text)),
    );
    expect(texts.map((t) => t.data), [_text]);
    // No title run and no 2px gap: the text box is the body's own height.
    expect(
      tester.getSize(_textBox).height,
      tester.getSize(find.text(_text)).height,
    );
    expect(tester.getSemantics(_body).label, _text);
    handle.dispose();
  });

  group('inside a card', () {
    // components.css: `:is(.card, ...) :is(.callout, ...):not(.callout-bleed)
    // { box-shadow: none }`, and the bare one `{ background: var(--well) }`.
    BoxDecoration deco(WidgetTester tester) =>
        tester.widget<Container>(_body).decoration! as BoxDecoration;

    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      testWidgets('the bare one sinks to well and drops its line, '
          '${brightness.name}', (tester) async {
        await tester.pumpWidget(
          _app(
            const CloudyCard(
              child: CloudyCallout(title: _title, body: _text),
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(deco(tester).color, p.well);
        expect(deco(tester).boxShadow, isNull);
      });
    }

    testWidgets('a tinted one keeps its tint and drops its line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyCallout(
              title: _title,
              body: _text,
              variant: CloudyCalloutVariant.warning,
            ),
          ),
        ),
      );
      // The warning tint, dark.
      expect(Color(deco(tester).color!.toARGB32()), const Color(0xFF323643));
      expect(deco(tester).boxShadow, isNull);
    });

    testWidgets('the bleed form keeps its lit edge in a card', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyCallout(title: _title, body: _text, bleed: true),
          ),
        ),
      );
      final d = deco(tester) as CloudyLitEdgeDecoration;
      expect(d.color, cloudyMocha.surface1);
      expect(d.border, cloudyMocha.litEdge);
    });

    // The web's in-card rule is a descendant selector: a card's ground sets
    // the marker, a new surface (a panel, a sheet, a page) clears it, and
    // everything else, inline grounds included, passes it through.
    void expectInCard(WidgetTester tester) {
      expect(deco(tester).color, cloudyMocha.well);
      expect(deco(tester).boxShadow, isNull);
    }

    void expectOffCard(WidgetTester tester) {
      expect(deco(tester).color, cloudyMocha.surface1);
      expect(deco(tester).boxShadow, [cloudyMocha.cardLine]);
    }

    // A navigator inside the card, its first page the given builder's.
    Widget nested(WidgetBuilder page) => CloudyCard(
      child: SizedBox(
        height: 400,
        child: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => page(context),
          ),
        ),
      ),
    );

    testWidgets('a bare page on a navigator inside a card stays on the card', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(nested((_) => const CloudyCallout(title: _title, body: _text))),
      );
      expectInCard(tester);
    });

    testWidgets("an app's bare overlay portal over a card stays on the card", (
      tester,
    ) async {
      final controller = OverlayPortalController()..show();
      await tester.pumpWidget(
        _app(
          CloudyCard(
            child: OverlayPortal(
              controller: controller,
              overlayChildBuilder: (_) => const Align(
                alignment: Alignment.bottomRight,
                child: SizedBox(
                  width: 300,
                  child: CloudyCallout(title: _title, body: _text),
                ),
              ),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets("a callout as a tooltip's child in a card stays on the card", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyTooltip(
              message: 'More',
              child: CloudyCallout(title: _title, body: _text),
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets("a callout as a menu's anchor in a card stays on the card", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyCard(
            child: CloudyMenu(
              open: false,
              onOpenChanged: (_) {},
              anchor: const CloudyCallout(title: _title, body: _text),
              items: const [CloudyMenuItem(label: 'Copy')],
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    // The web's in-card rule is a descendant selector: an inline ground
    // inside the card (a table, its cells and its empty slot) keeps it.
    testWidgets("a callout in a data table's empty slot in a card stays on "
        'the card', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyDataTable(
              columns: [CloudyTableColumn(label: 'Name')],
              rows: [],
              empty: CloudyCallout(title: _title, body: _text),
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets('a callout in a data table cell in a card stays on the card', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyDataTable(
              columns: [CloudyTableColumn(label: 'Name')],
              rows: [
                CloudyTableRow(
                  key: 'r',
                  cells: [CloudyCallout(title: _title, body: _text)],
                ),
              ],
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets("a callout in a callout's actions in a card stays on the "
        'card', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyCallout(
              title: _title,
              body: _text,
              variant: CloudyCalloutVariant.warning,
              actions: [
                CloudyCallout(
                  key: ValueKey('inner'),
                  title: 'Inner',
                  body: 'Nested.',
                ),
              ],
            ),
          ),
        ),
      );
      final inner =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byKey(const ValueKey('inner')),
                      matching: _body,
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(inner.color, cloudyMocha.well);
      expect(inner.boxShadow, isNull);
    });

    testWidgets('a callout on a CloudySky page in a card stays on the card', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _app(
          CloudyCard(
            child: SizedBox(
              height: 300,
              child: CloudySky(
                controller: scroll,
                child: ListView(
                  controller: scroll,
                  children: const [CloudyCallout(title: _title, body: _text)],
                ),
              ),
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets("a callout under an input's leading slot in a card stays on "
        'the card', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: SizedBox(
              width: 400,
              child: CloudyInput(
                // The slot is a 14px box; the callout overflows it unclipped,
                // which is enough to read the ground it is built on.
                leading: OverflowBox(
                  maxWidth: 360,
                  maxHeight: 200,
                  alignment: Alignment.topLeft,
                  child: CloudyCallout(title: _title, body: _text),
                ),
              ),
            ),
          ),
        ),
      );
      expectInCard(tester);
    });

    testWidgets('a CloudyScaffold page on a navigator inside a card is off '
        'the card', (tester) async {
      await tester.pumpWidget(
        _app(
          nested(
            (_) => const CloudyScaffold(
              body: CloudyCallout(title: _title, body: _text),
            ),
          ),
        ),
      );
      expectOffCard(tester);
    });

    testWidgets('a sheet opened inside a card is off the card', (tester) async {
      await tester.pumpWidget(
        _app(
          nested(
            (context) => CloudyButton(
              label: 'Open',
              onPressed: () => showCloudySheet<void>(
                context: context,
                builder: (_, _) =>
                    const CloudyCallout(title: _title, body: _text),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expectOffCard(tester);
    });

    testWidgets('a modal opened inside a card is off the card', (tester) async {
      await tester.pumpWidget(
        _app(
          nested(
            (context) => CloudyButton(
              label: 'Open',
              onPressed: () => showCloudyModal<void>(
                context: context,
                useRootNavigator: false,
                builder: (_) => const CloudyCallout(title: _title, body: _text),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expectOffCard(tester);
    });

    testWidgets('a panel opened over a card is not in the card', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyCard(
            child: CloudyPanelSurface(
              shape: CloudyGlassShape.radius(CloudyRadii.r2),
              tonalRadius: CloudyRadii.allR2,
              child: CloudyCallout(title: _title, body: _text),
            ),
          ),
        ),
      );
      expect(deco(tester).color, cloudyMocha.surface1);
      expect(deco(tester).boxShadow, [cloudyMocha.cardLine]);
    });
  });

  group('only the page-level notice announces', () {
    // components.md "The page-level notice": the same `.callout` with
    // `role="status"` (`role="alert"` on danger), an actions row and a close;
    // the reference's inline callouts carry no role.
    bool live(SemanticsNode n) {
      var found = n.flagsCollection.isLiveRegion;
      n.visitChildren((c) {
        found = found || live(c);
        return true;
      });
      return found;
    }

    bool roled(SemanticsNode n) {
      final role = n.getSemanticsData().role;
      var found = role == SemanticsRole.status || role == SemanticsRole.alert;
      n.visitChildren((c) {
        found = found || roled(c);
        return true;
      });
      return found;
    }

    testWidgets('an inline callout is no live region and has no role', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final v in CloudyCalloutVariant.values) {
        await tester.pumpWidget(
          _app(CloudyCallout(title: _title, body: _text, variant: v)),
        );
        var root = tester.getSemantics(_body);
        while (root.parent != null) {
          root = root.parent!;
        }
        expect(live(root), isFalse, reason: v.name);
        expect(roled(root), isFalse, reason: v.name);
      }
      handle.dispose();
    });

    for (final (variant, role) in [
      (CloudyCalloutVariant.neutral, SemanticsRole.status),
      (CloudyCalloutVariant.danger, SemanticsRole.alert),
    ]) {
      testWidgets('a page notice announces as ${role.name}, ${variant.name}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            CloudyCallout(
              title: _title,
              body: _text,
              variant: variant,
              pageNotice: true,
            ),
          ),
        );
        final node = tester.getSemantics(_body);
        expect(node.flagsCollection.isLiveRegion, isTrue);
        expect(node.parent!.getSemanticsData().role, role);
        handle.dispose();
      });
    }

    // Each part alone, then all three: no part, and no set of parts, makes a
    // callout announce without the flag.
    for (final (name, actions, dismiss, bleed) in [
      ('actions', true, false, false),
      ('a dismiss', false, true, false),
      ('the bleed form', false, false, true),
      ('actions, a dismiss and the bleed form', true, true, true),
    ]) {
      testWidgets('without the flag, a callout with $name announces nothing', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            CloudyCallout(
              title: _title,
              body: _text,
              variant: CloudyCalloutVariant.danger,
              actions: [
                if (actions) CloudyButton(label: 'Go', onPressed: () {}),
              ],
              onDismiss: dismiss ? () {} : null,
              dismissLabel: dismiss ? 'Dismiss' : null,
              bleed: bleed,
            ),
          ),
        );
        var root = tester.getSemantics(_body);
        while (root.parent != null) {
          root = root.parent!;
        }
        expect(live(root), isFalse);
        expect(roled(root), isFalse);
        handle.dispose();
      });
    }

    /// Shows [notice] after a page without it and returns what was heard.
    Future<Announcements> arrive(
      WidgetTester tester,
      CloudyCallout notice,
    ) async {
      await tester.pumpWidget(_app(const SizedBox.shrink()));
      final heard = Announcements(tester, holder: find.byType(MaterialApp));
      await heard.show(_app(notice));
      return heard;
    }

    testWidgets('a page notice with a labelled spinner in its icon slot '
        'announces once, the spinner still read on a walk', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(
        tester,
        const CloudyCallout(
          title: 'Sync',
          body: 'Reconnecting',
          icon: CloudySpinner(semanticLabel: 'Retrying'),
          pageNotice: true,
        ),
      );
      expect(heard.ios, ['Sync\nReconnecting']);
      expect(heard.android, ['Sync\nReconnecting']);
      final walk = [
        for (final n in tester.semantics.simulatedAccessibilityTraversal())
          n.getSemanticsData().label,
      ];
      expect(walk, contains('Retrying'));
      handle.dispose();
    });

    testWidgets('a page notice speaks its title and body trimmed, a blank '
        'part not at all', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(
        tester,
        const CloudyCallout(title: '  Sync ', body: ' \n', pageNotice: true),
      );
      expect(heard.ios, ['Sync']);
      expect(heard.android, ['Sync']);
      handle.dispose();
    });

    // The notice is one post on arrival, a spinner in it included; a spinner
    // change after that posts on its own.
    CloudyCallout notice({String body = 'Reconnecting', String? spinner}) =>
        CloudyCallout(
          title: 'Sync',
          body: body,
          icon: spinner == null ? null : CloudySpinner(semanticLabel: spinner),
          pageNotice: true,
        );

    void expectHeard(Announcements heard, List<String> labels) {
      expect(heard.ios, labels);
      expect(heard.android, labels);
    }

    testWidgets('a spinner swapped into a standing page notice posts its '
        'label once', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(tester, notice());
      await heard.show(_app(notice(spinner: 'Retrying')));
      expectHeard(heard, ['Sync\nReconnecting', 'Retrying']);
      handle.dispose();
    });

    testWidgets("a page notice's spinner relabelled after the notice arrived "
        'posts the new label once', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(tester, notice(spinner: 'Retrying'));
      await heard.show(_app(notice(spinner: 'Retrying, attempt 2')));
      expectHeard(heard, ['Sync\nReconnecting', 'Retrying, attempt 2']);
      handle.dispose();
    });

    testWidgets('a page notice shown again with its spinner posts once '
        'again', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(tester, notice(spinner: 'Retrying'));
      await heard.show(_app(const SizedBox.shrink()));
      await heard.show(_app(notice(spinner: 'Retrying')));
      expectHeard(heard, ['Sync\nReconnecting', 'Sync\nReconnecting']);
      handle.dispose();
    });

    testWidgets('a page notice whose text changes with its spinner posts '
        'the new text, then the spinner its own label', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await arrive(tester, notice(spinner: 'Retrying'));
      await heard.show(
        _app(notice(body: 'Still offline', spinner: 'Retrying, attempt 2')),
      );
      expectHeard(heard, [
        'Sync\nReconnecting',
        'Sync\nStill offline',
        'Retrying, attempt 2',
      ]);
      handle.dispose();
    });
  });

  testWidgets('a bleed form in a loose parent spans it and centres the '
      'column', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: const Align(
          alignment: Alignment.topLeft,
          child: CloudyCallout(title: _title, body: _text, bleed: true),
        ),
      ),
    );
    expect(tester.getSize(_body).width, 1440);
    final inner = tester.getRect(
      find.byKey(const ValueKey('cloudyCalloutInner')),
    );
    // `.callout-inner { max-width: calc(var(--page-w) - 2 * var(--space-8));
    // margin-inline: auto }`: 1200 - 64 = 1136, (1440 - 1136) / 2 = 152.
    expect(inner.width, 1136);
    expect(inner.left, 152);
  });

  testWidgets('the close takes a tap in its ring under the router: 48 on '
      'Android, 44 on iOS', (tester) async {
    var dismissed = 0;
    await expectPhoneRings(
      tester,
      build: () =>
          SizedBox(width: 600, child: _full(onDismiss: () => dismissed++)),
      box: _close,
      width: 36,
      count: () => dismissed,
    );
  });

  testWidgets('an RTL callout mirrors: the icon at the right, the close at '
      'the left', (tester) async {
    // The web's `.callout` is a flex row, which a `dir="rtl"` page mirrors.
    await tester.pumpWidget(
      _app(
        Directionality(
          textDirection: TextDirection.rtl,
          child: CloudyCallout(
            title: _title,
            body: _text,
            icon: const SizedBox.square(
              key: ValueKey('rtlIcon'),
              dimension: 16,
            ),
            onDismiss: () {},
            dismissLabel: 'Dismiss',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final icon = tester.getRect(find.byKey(const ValueKey('rtlIcon')));
    final body = tester.getRect(
      find.byKey(const ValueKey('cloudyCalloutBodyText')),
    );
    final close = tester.getRect(_close);
    expect(icon.left, greaterThanOrEqualTo(body.right));
    expect(close.right, lessThanOrEqualTo(body.left));
    // The LTR control: the same callout keeps the icon left, the close right.
    await tester.pumpWidget(
      _app(
        CloudyCallout(
          title: _title,
          body: _text,
          icon: const SizedBox.square(key: ValueKey('rtlIcon'), dimension: 16),
          onDismiss: () {},
          dismissLabel: 'Dismiss',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const ValueKey('rtlIcon'))).right,
      lessThanOrEqualTo(
        tester
            .getRect(find.byKey(const ValueKey('cloudyCalloutBodyText')))
            .left,
      ),
    );
  });

  testWidgets('the callout answers its glyph box bottom as its baseline', (
    tester,
  ) async {
    // The callout's first flow child is its status glyph, which answers its
    // box's bottom as the SDK `Icon` does, so a baseline `Row` beside a `Ref`
    // text aligns the callout on the glyph's bottom.
    for (final scale in const [1.0, 2.0]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: const Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 600,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('Ref'),
                      Flexible(
                        child: SizedBox(
                          width: 300,
                          child: CloudyCallout(
                            body: 'Could not check for missed messages',
                            variant: CloudyCalloutVariant.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: '${scale}x');
      final callout = find.byType(CloudyCallout);
      expect(
        _baselineOfText(tester, 'Ref') - tester.getRect(callout).top,
        closeTo(
          tester.getRect(find.byType(CloudyIcon)).bottom -
              tester.getRect(callout).top,
          0.01,
        ),
        reason: '${scale}x: the glyph box bottom',
      );
    }
  });
}
