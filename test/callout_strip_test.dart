// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCallout(strip: true): the one-line notice band. 36 at text scale 1.0
// (the --ctl rung), edge to edge and square under the lit edge with a 1px
// line-soft bottom inside the 36, the page gutter at 768 and under; the glyph,
// the condition (500 --t-3/1.3, text) and the actions on one line, the
// actions dropping to their own row once the condition keeps under 200px
// (scaled with the text) beside them; a ghost small action (--ctl-sm 30, 0/12
// padding, 500 --t-2, the drawn .btn-primary rest label, no fill) with its 48
// Android / 44 iOS ring; two stacked share one line; at 2.0 the condition
// wraps and the strip grows; title, onDismiss and bleed are refused; detail
// is spoken after the body and never drawn. The numbers are a rendered
// strip's, never the widget's own.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart' show cloudyCalloutGround;
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/hit_ring.dart';

const _condition = 'Could not check for missed messages';
const _detail = 'phone did not answer in time. Try again.';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.android,
  double width = 393,
  double scale = 1,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => CloudyHitAreaRouter(child: child!),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(size: Size(width, 900), textScaler: TextScaler.linear(scale)),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

CloudyCallout _strip({
  CloudyCalloutVariant variant = CloudyCalloutVariant.warning,
  String body = _condition,
  String? detail,
  bool actions = true,
  bool pageNotice = false,
  VoidCallback? onRetry,
  Key? key,
}) => CloudyCallout(
  key: key,
  strip: true,
  variant: variant,
  body: body,
  detail: detail,
  pageNotice: pageNotice,
  actions: [
    if (actions)
      CloudyButton(
        key: const ValueKey('retry'),
        label: 'Retry',
        onPressed: onRetry ?? () {},
      ),
  ],
);

final Finder _band = find.byKey(const ValueKey('cloudyCalloutBody'));
final Finder _bodyText = find.byKey(const ValueKey('cloudyCalloutBodyText'));
final Finder _bodyParagraph = find.descendant(
  of: _bodyText,
  matching: find.byType(RichText),
);
final Finder _retryBox = find.descendant(
  of: find.byKey(const ValueKey('retry')),
  matching: find.byKey(const ValueKey('cloudyButtonBody')),
);

Color _status(CloudyPalette p, CloudyCalloutVariant v) => switch (v) {
  CloudyCalloutVariant.neutral => p.text3,
  CloudyCalloutVariant.success => p.success,
  CloudyCalloutVariant.warning => p.warning,
  CloudyCalloutVariant.danger => p.danger,
};

/// `.callout-<status>`: the in-flow callout's own tint, which
/// test/callout_test.dart pins to Chrome's paint of the web rule.
Color _ground(CloudyPalette p, CloudyCalloutVariant v) =>
    cloudyCalloutGround(p, v);

/// The drawn `.btn-primary` rest label: accentText dark; light, the web's
/// `color-mix(in srgb, var(--accent) 50%, var(--text))` on the tokens'
/// declared channels, as the iOS 27.0 simulator capture of the strip read it.
Color _actionLabel(CloudyPalette p, Brightness b) =>
    b == Brightness.dark ? p.accentText : const Color(0xFF025478);

void _expectColour(Color actual, Color expected, String reason) {
  int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  for (final shift in [24, 16, 8, 0]) {
    expect(
      (ch(actual, shift) - ch(expected, shift)).abs(),
      lessThanOrEqualTo(1),
      reason:
          '$reason: ${actual.toARGB32().toRadixString(16)} vs '
          '${expected.toARGB32().toRadixString(16)}',
    );
  }
}

/// The colours painted at column [x], one per row in [ys], at 1x.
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

TextStyle _bodyStyle(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(_bodyParagraph).text.style!;

/// How many lines the condition lays out on: its selection boxes' rows.
int _lines(WidgetTester tester) {
  final paragraph = tester.renderObject<RenderParagraph>(_bodyParagraph);
  final length = paragraph.text.toPlainText().length;
  return paragraph
      .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: length))
      .map((box) => box.top)
      .toSet()
      .length;
}

void main() {
  group('#1 the band', () {
    testWidgets('36 at 1.0, edge to edge, square, the tint over surface1, the '
        'lit edge and a 1px line-soft bottom inside the 36', (tester) async {
      for (final (brightness, p) in [
        (Brightness.dark, cloudyMocha),
        (Brightness.light, cloudyLatte),
      ]) {
        for (final variant in CloudyCalloutVariant.values) {
          await tester.pumpWidget(
            _app(_strip(variant: variant), brightness: brightness),
          );
          await tester.pumpAndSettle();
          final when = '${brightness.name} ${variant.name}';
          expect(tester.getRect(_band), const Rect.fromLTWH(0, 0, 393, 36));
          final deco =
              tester.widget<Container>(_band).decoration!
                  as CloudyLitEdgeDecoration;
          expect(deco.borderRadius, BorderRadius.zero, reason: when);
          expect(deco.border, p.litEdge, reason: when);
          expect(deco.boxShadow, isNull, reason: when);
          expect(
            deco.layoutBorder,
            Border(bottom: BorderSide(color: p.lineSoft)),
            reason: when,
          );
          _expectColour(deco.color!, _ground(p, variant), when);
        }
      }
    });

    testWidgets('the line-soft row is the last of the 36, the lit edge on '
        'its theme row', (tester) async {
      for (final (brightness, p) in [
        (Brightness.dark, cloudyMocha),
        (Brightness.light, cloudyLatte),
      ]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(393, 900);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(
            RepaintBoundary(
              key: const ValueKey('boundary'),
              child: _strip(actions: false),
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final ground = _ground(p, CloudyCalloutVariant.warning);
        final lit = brightness == Brightness.dark
            ? p.litEdge.top.color
            : p.litEdge.bottom.color;
        final litRow = Color.alphaBlend(lit, ground);
        final line = Color.alphaBlend(p.lineSoft, ground);
        final rows = await _rows(tester, x: 2, ys: [0, 1, 33, 34, 35]);
        final expected = brightness == Brightness.dark
            ? [litRow, ground, ground, ground, line]
            : [ground, ground, ground, litRow, line];
        for (var i = 0; i < rows.length; i++) {
          _expectColour(rows[i], expected[i], '${brightness.name} row $i');
        }
      }
    });
  });

  testWidgets('#2 the gutter is 16 at 768 and under, 32 above it', (
    tester,
  ) async {
    for (final (width, gutter) in [
      (393.0, 16.0),
      (768.0, 16.0),
      (769.0, 32.0),
    ]) {
      await tester.pumpWidget(_app(_strip(), width: width));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(CloudyIcon)).dx,
        gutter,
        reason: '$width',
      );
      expect(tester.getRect(_retryBox).right, width - gutter, reason: '$width');
    }
  });

  group('#3 one line', () {
    testWidgets('the glyph, the condition and the action share one line; '
        'the action ends it', (tester) async {
      for (final (brightness, p) in [
        (Brightness.dark, cloudyMocha),
        (Brightness.light, cloudyLatte),
      ]) {
        await tester.pumpWidget(_app(_strip(), brightness: brightness));
        await tester.pumpAndSettle();
        final glyph = tester.getRect(find.byType(CloudyIcon));
        expect(glyph.size, const Size(16, 16));
        final text = tester.getRect(_bodyText);
        final action = tester.getRect(_retryBox);
        expect(glyph.center.dy, closeTo(text.center.dy, 0.01));
        expect(action.center.dy, closeTo(text.center.dy, 0.01));
        expect(action.right, 393 - 16);
        final style = _bodyStyle(tester);
        expect(style.fontSize, 14);
        expect(style.height, 1.3);
        expect(style.fontWeight, FontWeight.w500);
        expect(style.color, p.text, reason: brightness.name);
        expect(_lines(tester), 1);
        final icon = tester.widget<IconTheme>(
          find
              .ancestor(
                of: find.byType(CloudyIcon),
                matching: find.byType(IconTheme),
              )
              .first,
        );
        expect(icon.data.color, p.warning, reason: brightness.name);
      }
    });

    testWidgets('the actions drop once the condition keeps under 200px beside '
        'them, the 200 scaled with the text', (tester) async {
      for (final scale in [1.0, 1.5]) {
        await tester.pumpWidget(_app(_strip(), width: 900, scale: scale));
        await tester.pumpAndSettle();
        final action = tester.getSize(_retryBox).width;
        // gutter + glyph + gap + basis + gap + action + gutter
        final fits = 16 + 16 + 12 + 200 * scale + 12 + action + 16;
        for (final (width, oneLine) in [
          (fits.ceilToDouble() + 1, true),
          (fits.floorToDouble() - 1, false),
        ]) {
          await tester.pumpWidget(_app(_strip(), width: width, scale: scale));
          await tester.pumpAndSettle();
          final text = tester.getRect(_bodyText);
          final box = tester.getRect(_retryBox);
          expect(
            box.top < text.bottom,
            oneLine,
            reason: 'scale $scale at $width',
          );
          expect(box.right, width - 16, reason: 'scale $scale at $width');
        }
      }
    });
  });

  group('#4 the action', () {
    testWidgets('a ghost small button: 30 tall, 0/12, 500 --t-2, the drawn '
        'primary rest label, no fill, no edge', (tester) async {
      for (final (brightness, p) in [
        (Brightness.dark, cloudyMocha),
        (Brightness.light, cloudyLatte),
      ]) {
        await tester.pumpWidget(_app(_strip(), brightness: brightness));
        await tester.pumpAndSettle();
        final box = tester.getRect(_retryBox);
        expect(box.height, 30, reason: brightness.name);
        final label = find.descendant(
          of: find.byKey(const ValueKey('retry')),
          matching: find.text('Retry'),
        );
        final labelRect = tester.getRect(label);
        // `.btn`'s 1px edge, then `.btn-sm`'s 0 12 padding.
        expect(labelRect.left - box.left, 1 + 12, reason: brightness.name);
        expect(box.right - labelRect.right, 1 + 12, reason: brightness.name);
        final style = tester.renderObject<RenderParagraph>(label).text.style!;
        expect(style.fontSize, 12);
        expect(style.fontWeight, FontWeight.w500);
        _expectColour(
          style.color!,
          _actionLabel(p, brightness),
          brightness.name,
        );
        final deco =
            tester.widget<Container>(_retryBox).decoration! as BoxDecoration;
        expect(deco.color!.a, 0, reason: 'no fill ${brightness.name}');
        expect(
          (deco.border! as Border).top.color.a,
          0,
          reason: 'no edge ${brightness.name}',
        );
      }
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('its tap target is the ${platform.name} ring', (
        tester,
      ) async {
        CloudyGlassSupport.debugOverride(available: false);
        addTearDown(CloudyGlassSupport.debugReset);
        var taps = 0;
        await tester.pumpWidget(_app(_strip(), platform: platform));
        await tester.pumpAndSettle();
        final width = tester.getSize(_retryBox).width;
        await expectTouchRing(
          tester,
          platform: platform,
          build: () =>
              SizedBox(width: 393, child: _strip(onRetry: () => taps++)),
          box: _retryBox,
          size: Size(width, 30),
          count: () => taps,
        );
      });
    }
  });

  testWidgets('#5 two stacked are 72 and share one line', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(393, 900);
    addTearDown(tester.view.reset);
    const p = cloudyMocha;
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: const ValueKey('boundary'),
          child: Column(
            key: const ValueKey('stack'),
            mainAxisSize: MainAxisSize.min,
            children: [
              _strip(key: const ValueKey('a'), actions: false),
              _strip(
                key: const ValueKey('b'),
                actions: false,
                body: 'A long message did not load',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('stack'))).height, 72);
    final ground = _ground(p, CloudyCalloutVariant.warning);
    final line = Color.alphaBlend(p.lineSoft, ground);
    final rows = await _rows(tester, x: 2, ys: [34, 35, 36, 37, 71]);
    final isLine = [for (final c in rows) c.toARGB32() == line.toARGB32()];
    expect(isLine, [false, true, false, false, true]);
  });

  testWidgets('#6 at 2.0 the condition wraps, never cut, and the strip grows '
      'to 115', (tester) async {
    await tester.pumpWidget(_app(_strip(), scale: 2));
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderParagraph>(_bodyParagraph);
    expect(_lines(tester), 2);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(paragraph.maxLines, isNull);
    expect(paragraph.overflow, TextOverflow.clip);
    final text = tester.getRect(_bodyText);
    expect(paragraph.size.height, text.height);
    expect(tester.getSize(_band).height, 115);
    final glyph = tester.getRect(find.byType(CloudyIcon));
    expect(glyph.left, 16);
    expect(glyph.center.dy, closeTo(text.center.dy, 0.01));
    final action = tester.getRect(_retryBox);
    expect(action.top, greaterThan(text.bottom));
    expect(action.right, 393 - 16);
  });

  group('#7 #24 refused params', () {
    Future<List<FlutterErrorDetails>> collect(
      WidgetTester tester,
      Future<void> Function() body, {
      List<FlutterErrorDetails>? into,
    }) async {
      final errors = into ?? <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await body();
      } finally {
        FlutterError.onError = previous;
      }
      return errors;
    }

    CloudyCallout refused({
      bool title = false,
      bool dismiss = false,
      bool bleed = false,
    }) => CloudyCallout(
      strip: true,
      variant: CloudyCalloutVariant.warning,
      body: _condition,
      title: title ? 'A title' : null,
      onDismiss: dismiss ? () {} : null,
      dismissLabel: dismiss ? 'Dismiss' : null,
      bleed: bleed,
    );

    for (final (name, build) in [
      ('title', () => refused(title: true)),
      ('onDismiss', () => refused(dismiss: true)),
      ('bleed', () => refused(bleed: true)),
    ]) {
      testWidgets('#7 a strip with $name reports naming it and draws the '
          'strip', (tester) async {
        final errors = await collect(tester, () async {
          await tester.pumpWidget(_app(build()));
          await tester.pumpAndSettle();
        });
        expect(errors, hasLength(1));
        expect(errors.single.exception, isA<FlutterError>());
        expect(errors.single.exception.toString(), contains(name));
        expect(find.text('A title'), findsNothing);
        expect(find.byKey(const ValueKey('cloudyCalloutClose')), findsNothing);
        expect(tester.getRect(_band), const Rect.fromLTWH(0, 0, 393, 36));
        expect(tester.getTopLeft(find.byType(CloudyIcon)).dx, 16);
      });
    }

    testWidgets('#24 a fresh instance with the same refusal reports nothing '
        'more; a new refused set reports again', (tester) async {
      final errors = <FlutterErrorDetails>[];
      await collect(tester, into: errors, () async {
        await tester.pumpWidget(_app(refused(title: true)));
        await tester.pumpWidget(_app(refused(title: true)));
        await tester.pump();
        expect(errors.length, 1, reason: 'the same refusal');
        await tester.pumpWidget(_app(refused(title: true, dismiss: true)));
        expect(errors.length, 2, reason: 'a new refused set');
        await tester.pumpWidget(_app(refused()));
        await tester.pumpWidget(_app(refused(title: true)));
        expect(errors.length, 3, reason: 'refused again after a clean pump');
      });
      expect(errors[1].exception.toString(), contains('onDismiss'));
    });
  });

  group('#8 detail', () {
    testWidgets("never painted; read after the body as the strip's text", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(_strip(detail: _detail)));
      await tester.pumpAndSettle();
      expect(find.textContaining('did not answer'), findsNothing);
      final painted = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .map((r) => r.text.toPlainText())
          .join('|');
      expect(painted, isNot(contains('did not answer')));
      expect(find.semantics.byLabel('$_condition\n$_detail'), findsOne);
      semantics.dispose();
    });

    for (final (variant, role) in [
      (CloudyCalloutVariant.warning, SemanticsRole.status),
      (CloudyCalloutVariant.danger, SemanticsRole.alert),
    ]) {
      testWidgets('a page-notice strip announces body then detail as '
          '${role.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(_strip(variant: variant, detail: _detail, pageNotice: true)),
        );
        await tester.pumpAndSettle();
        final live = <SemanticsNode>[];
        void walk(SemanticsNode n) {
          if (n.flagsCollection.isLiveRegion) live.add(n);
          n.visitChildren((c) {
            walk(c);
            return true;
          });
        }

        walk(
          tester
              .binding
              .renderViews
              .first
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!,
        );
        expect(live, hasLength(1));
        expect(live.single.label, startsWith('$_condition\n$_detail'));
        expect(live.single.parent!.role, role);
        semantics.dispose();
      });
    }
  });

  testWidgets('#10 the text, the glyph and the action label clear 4.5:1 on '
      'every tint, both themes', (tester) async {
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      for (final variant in CloudyCalloutVariant.values) {
        final ground = _ground(p, variant);
        final when = '${brightness.name} ${variant.name}';
        expect(
          contrastRatio(p.text, ground),
          greaterThanOrEqualTo(4.5),
          reason: 'text $when',
        );
        expect(
          contrastRatio(_status(p, variant), ground),
          greaterThanOrEqualTo(4.5),
          reason: 'glyph $when',
        );
        expect(
          contrastRatio(_actionLabel(p, brightness), ground),
          greaterThanOrEqualTo(4.5),
          reason: 'action $when',
        );
      }
    }
  });
}
