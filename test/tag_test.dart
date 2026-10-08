// CloudyTag pins: the pill (components.css "---- Tag / Pill ----" `.tag`:
// 500 11px/1, 3px 8px padding, a 1px border, pill corners, a 5px gap), the
// 6px `.tag-dot` in the tag's own text colour, each variant's text, fill and
// edge against the colours Chrome paints for the web skill's reference sheet,
// and the chip form (`.filter-chip` + its `.close`: a 16px pill remove with an
// 8px glyph and a 4px end padding on a fine pointer; on a coarse one the chip
// row carries the 44px floor with a 22px remove and a 10px start padding).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Center(child: child),
);

final Finder _body = find.byKey(const ValueKey('cloudyTagBody'));
final Finder _dot = find.byKey(const ValueKey('cloudyTagDot'));
final Finder _close = find.byKey(const ValueKey('cloudyTagClose'));

/// The colours Chrome paints for `.tag.tag-<variant>` on the installed web
/// skill's reference sheet (computed style through a 1x1 canvas, 2026-10-08,
/// x3d-data lane probe `colours.py`), as 0xAARRGGBB: text, fill.
const _webDark = <CloudyTagVariant, (int, int)>{
  CloudyTagVariant.standard: (0xFFA0A3B8, 0xFF363847),
  CloudyTagVariant.accent: (0xFF77CFFF, 0x296ABBEC),
  CloudyTagVariant.success: (0xFF8FD7A4, 0x2478D58E),
  CloudyTagVariant.warning: (0xFFE4CC8C, 0x24E3C671),
  CloudyTagVariant.danger: (0xFFEA909D, 0x24EA7887),
  CloudyTagVariant.info: (0xFF7FC2EF, 0x246AB8EA),
};
const _webLight = <CloudyTagVariant, (int, int)>{
  CloudyTagVariant.standard: (0xFF60636E, 0xFFE8E9EF),
  CloudyTagVariant.accent: (0xFF006392, 0x1F007BB5),
  CloudyTagVariant.success: (0xFF006232, 0x24007832),
  CloudyTagVariant.warning: (0xFF664F00, 0x24805C00),
  CloudyTagVariant.danger: (0xFF912341, 0x24B81C47),
  CloudyTagVariant.info: (0xFF006392, 0x240078B8),
};

/// The light text mixes that sit off Chrome's paint, per channel (R, G, B).
/// Chrome mixes `color-mix(in srgb, <status> 70%, text 30%)` on the status's
/// UNCLAMPED channels: light accent is oklch(0.55 0.14 238), red -39.6 of 255
/// before the clip, so the mix lands at 0. CloudyMix mixes the clipped token
/// (red 0), so 30 percent of text's red (42.7) survives: +13. The gap is
/// pinned so a fix of the mix reds here and drops the row.
const _clippedMixGapLight = <CloudyTagVariant, (int, int, int)>{
  CloudyTagVariant.accent: (13, 0, 0),
  CloudyTagVariant.success: (13, 0, 0),
  CloudyTagVariant.warning: (0, 0, 17),
  CloudyTagVariant.info: (13, 0, 0),
};

/// Within [levels] sRGB levels per channel of [want] shifted by [gap], both
/// composited over [ground] (a 1x1 canvas read rounds a translucent colour's
/// channels).
Matcher _paints(
  int want,
  Color ground, {
  int levels = 2,
  (int, int, int) gap = (0, 0, 0),
}) => predicate<Color>((got) {
  final a = Color.alphaBlend(got, ground);
  final b = Color.alphaBlend(Color(want), ground);
  int ch(double v) => (v * 255).round();
  final (dr, dg, db) = gap;
  return (ch(a.r) - ch(b.r) - dr).abs() <= levels &&
      (ch(a.g) - ch(b.g) - dg).abs() <= levels &&
      (ch(a.b) - ch(b.b) - db).abs() <= levels;
}, 'paints 0x${want.toRadixString(16)} + $gap over $ground');

Color _labelColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.color!;

BoxDecoration _decoration(WidgetTester tester, Finder f) =>
    tester.widget<Container>(f).decoration! as BoxDecoration;

// The remove is the shared close, whose box tints on the tint clock.
BoxDecoration _closeDecoration(WidgetTester tester) =>
    tester.widget<AnimatedContainer>(_close).decoration! as BoxDecoration;

void main() {
  testWidgets('the pill is 19 tall: 11px/1 type, 3px padding, 1px edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyTag('live')));
    expect(tester.getSize(_body).height, 19);
    final style = tester.widget<Text>(find.text('live')).style!;
    expect(style.fontSize, 11);
    expect(style.height, 1);
    expect(style.fontWeight, FontWeight.w500);
    final box = _decoration(tester, _body);
    expect(box.borderRadius, CloudyRadii.pillAll);
    expect((box.border! as Border).top.width, 1);
    // 8px padding plus the 1px edge on each side of the label.
    final label = tester.getRect(find.text('live'));
    expect(label.left - tester.getRect(_body).left, 9);
    expect(tester.getRect(_body).right - label.right, 9);
  });

  testWidgets('the dot is a 6px circle 5px before the text in its colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyTag('live', variant: CloudyTagVariant.success, dot: true),
      ),
    );
    expect(tester.getSize(_dot), const Size(6, 6));
    final dot = _decoration(tester, _dot);
    expect(dot.shape, BoxShape.circle);
    expect(dot.color, _labelColor(tester, 'live'));
    expect(
      tester.getRect(find.text('live')).left - tester.getRect(_dot).right,
      5,
    );
    expect(tester.getRect(_dot).left - tester.getRect(_body).left, 9);
  });

  for (final (brightness, p, web) in [
    (Brightness.dark, cloudyMocha, _webDark),
    (Brightness.light, cloudyLatte, _webLight),
  ]) {
    for (final variant in CloudyTagVariant.values) {
      testWidgets('${brightness.name} ${variant.name} paints the web pair', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(CloudyTag('x', variant: variant), brightness: brightness),
        );
        final (text, fill) = web[variant]!;
        final gap = brightness == Brightness.light
            ? _clippedMixGapLight[variant]
            : null;
        expect(
          _labelColor(tester, 'x'),
          _paints(
            text,
            p.bg,
            levels: gap == null ? 2 : 1,
            gap: gap ?? (0, 0, 0),
          ),
        );
        final box = _decoration(tester, _body);
        expect(box.color, _paints(fill, p.bg));
        expect(box.color, _paints(fill, p.surface1));
        final edge = (box.border! as Border).top.color;
        if (variant == CloudyTagVariant.standard) {
          expect(edge, p.line);
        } else {
          expect(edge.a, 0, reason: 'a status tag keeps a transparent edge');
        }
      });
    }
  }

  testWidgets('the chip form: 4px end padding, a 16px pill remove, 8px glyph', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyTag(
          'live',
          variant: CloudyTagVariant.info,
          dot: true,
          onRemove: () {},
          removeLabel: 'Remove live filter',
        ),
      ),
    );
    expect(tester.getSize(_close), const Size(16, 16));
    expect(_closeDecoration(tester).borderRadius, CloudyRadii.pillAll);
    expect(
      tester.getSize(
        find.descendant(of: _close, matching: find.byType(CloudyIcon)),
      ),
      const Size(8, 8),
    );
    // 4px end padding plus the 1px edge; the remove sits 5px after the text.
    expect(tester.getRect(_body).right - tester.getRect(_close).right, 5);
    expect(
      tester.getRect(_close).left - tester.getRect(find.text('live')).right,
      5,
    );
    // 16 + 3 + 3 + 1 + 1: the remove sets the chip's height.
    expect(tester.getSize(_body).height, 24);
  });

  testWidgets('the remove glyph inherits the chip text colour at rest', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyTag(
          'live',
          variant: CloudyTagVariant.info,
          onRemove: () {},
          removeLabel: 'Remove live filter',
        ),
      ),
    );
    final glyph = IconTheme.of(tester.element(find.byType(CloudyIcon))).color;
    expect(glyph, _labelColor(tester, 'live'));
    expect(_closeDecoration(tester).color?.a ?? 0, 0);
  });

  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets('${brightness.name} remove hover: danger glyph on the well', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyTag(
            'live',
            variant: CloudyTagVariant.info,
            onRemove: () {},
            removeLabel: 'Remove live filter',
          ),
          brightness: brightness,
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_close));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      final glyph = IconTheme.of(tester.element(find.byType(CloudyIcon)));
      expect(glyph.color, p.danger);
      expect(_closeDecoration(tester).color, p.well);
      await mouse.removePointer();
    });
  }

  testWidgets('the remove fires onRemove and announces its own label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var removed = 0;
    await tester.pumpWidget(
      _app(
        CloudyTag(
          'live',
          variant: CloudyTagVariant.info,
          onRemove: () => removed++,
          removeLabel: 'Remove live filter',
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove live filter')),
      matchesSemantics(
        label: 'Remove live filter',
        isButton: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );
    await tester.tap(_close);
    expect(removed, 1);
    handle.dispose();
  });

  testWidgets('a plain tag is not a control', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const CloudyTag('archived')));
    expect(find.byType(CloudyIcon), findsNothing);
    expect(
      tester.getSemantics(find.text('archived')),
      matchesSemantics(label: 'archived'),
    );
    handle.dispose();
  });

  group('coarse pointer', () {
    Widget chip({VoidCallback? onRemove}) => CloudyTag(
      'live',
      variant: CloudyTagVariant.info,
      dot: true,
      onRemove: onRemove ?? () {},
      removeLabel: 'Remove live filter',
    );

    testWidgets('the chip row carries 44, the remove is 22, start pad 10', (
      tester,
    ) async {
      await tester.pumpWidget(_app(chip(), platform: TargetPlatform.iOS));
      expect(tester.getSize(_body).height, CloudyControls.minTarget);
      expect(tester.getSize(_close), const Size(22, 22));
      // 10px start padding plus the 1px edge.
      expect(tester.getRect(_dot).left - tester.getRect(_body).left, 11);
      expect(tester.getRect(_body).right - tester.getRect(_close).right, 5);
    });

    testWidgets('the whole chip is the remove target, at the iOS floor', (
      tester,
    ) async {
      var removed = 0;
      await tester.pumpWidget(
        _app(chip(onRemove: () => removed++), platform: TargetPlatform.iOS),
      );
      await tester.tap(find.text('live'));
      expect(removed, 1);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });

    testWidgets('the remove reaches 48 on Android only under the router', (
      tester,
    ) async {
      var removed = 0;
      await expectAndroidRing(
        tester,
        build: () => chip(onRemove: () => removed++),
        box: _body,
        height: CloudyControls.minTarget,
        count: () => removed,
      );
    });

    testWidgets('a plain tag keeps 19 on a coarse pointer', (tester) async {
      await tester.pumpWidget(
        _app(const CloudyTag('live'), platform: TargetPlatform.iOS),
      );
      expect(tester.getSize(_body).height, 19);
    });
  });

  testWidgets('the focused remove at rest stays clear on the chip, bg only on '
      'the 1px rim', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: CloudyTag(
            'live',
            variant: CloudyTagVariant.info,
            onRemove: () {},
            removeLabel: 'Remove live filter',
          ),
        ),
      ),
    );
    final box = tester.getRect(_close);
    // Inside the 16px pill, left of the 8px glyph.
    final inside = Offset(box.left + 2.5, box.center.dy);
    final [rest] = await cloudyProbePixels(tester, [inside]);
    cloudyProbeFocus(tester, _close);
    await tester.pumpAndSettle();
    final [focused, rim] = await cloudyProbePixels(tester, [
      inside,
      Offset(box.center.dx, box.top - 0.5),
    ]);
    expect(focused, cloudyArgb(rest));
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });
}
