// CloudyIconTile pins: the 32px r2 box with a 1px hairline, the level colour
// mixed OPAQUE into surface1 (16 / 38 percent dark, 12 / 34 light), the 16px
// glyph in the level colour, and no semantics node. The contrast pins are the
// web's own readings off the painted pixel (references/icons.md, the
// `.icon-tile` table), an independent source for the mix.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/icon_tile.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Center(child: child),
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _level(CloudyPalette p, CloudyIconTileVariant v) => switch (v) {
  CloudyIconTileVariant.accent => p.accent,
  CloudyIconTileVariant.accent2 => p.accent2,
  CloudyIconTileVariant.success => p.success,
  CloudyIconTileVariant.warning => p.warning,
  CloudyIconTileVariant.danger => p.danger,
};

void main() {
  testWidgets('a 32px r2 box with a 1px hairline and a 16px glyph', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyIconTile(CloudyIcons.terminal)));
    final body = find.byKey(const ValueKey('cloudyIconTileBody'));
    expect(tester.getSize(body), const Size(32, 32));
    final deco = tester.widget<Container>(body).decoration! as BoxDecoration;
    expect(deco.borderRadius, CloudyRadii.allR2);
    final border = deco.border! as Border;
    expect(border.isUniform, isTrue);
    expect(border.top.width, 1);
    expect(tester.getSize(find.byType(CloudyIcon)), const Size(16, 16));
    expect(tester.getCenter(find.byType(CloudyIcon)), tester.getCenter(body));
  });

  for (final (brightness, p, fill, line) in [
    (Brightness.dark, cloudyMocha, 0.16, 0.38),
    (Brightness.light, cloudyLatte, 0.12, 0.34),
  ]) {
    testWidgets('${brightness.name}: each level mixes opaque into surface1', (
      tester,
    ) async {
      for (final v in CloudyIconTileVariant.values) {
        await tester.pumpWidget(
          _app(
            CloudyIconTile(CloudyIcons.terminal, variant: v),
            brightness: brightness,
          ),
        );
        final level = _level(p, v);
        final deco =
            tester
                    .widget<Container>(
                      find.byKey(const ValueKey('cloudyIconTileBody')),
                    )
                    .decoration!
                as BoxDecoration;
        final wantFill = Color.alphaBlend(
          level.withValues(alpha: fill),
          p.surface1,
        );
        final wantLine = Color.alphaBlend(
          level.withValues(alpha: line),
          p.surface1,
        );
        expect(deco.color, wantFill, reason: v.name);
        expect(deco.color!.a, 1.0, reason: '${v.name} fill is opaque');
        expect((deco.border! as Border).top.color, wantLine, reason: v.name);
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
          level,
          reason: v.name,
        );
      }
    });
  }

  test("the glyph's contrast on its fill matches the web's reading", () {
    // icons.md: glyph on its own fill, read off Chrome's painted pixel. The
    // package mixes its per-channel-clipped tokens, a level off Chrome's
    // paint at most on the in-gamut levels; the widest gap measured is dark
    // warning, 5.76 against 5.81.
    const web = {
      Brightness.dark: [4.75, 4.07, 5.38, 5.81, 4.05],
      Brightness.light: [3.91, 4.87, 4.58, 4.96, 4.95],
    };
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      for (final v in CloudyIconTileVariant.values) {
        final c = cloudyIconTileColors(p, v, brightness: brightness);
        final ratio = _contrast(c.glyph, c.fill);
        expect(
          ratio,
          closeTo(web[brightness]![v.index], 0.06),
          reason: '${brightness.name} ${v.name}',
        );
        expect(ratio, greaterThanOrEqualTo(3), reason: 'graphics floor');
      }
    }
  });

  test('the dark accent fill lands on the web pixel', () {
    // icons.md: the accent tile on a card paints #354357 dark.
    final c = cloudyIconTileColors(
      cloudyMocha,
      CloudyIconTileVariant.accent,
      brightness: Brightness.dark,
    );
    const web = Color(0xFF354357);
    expect((c.fill.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
    expect((c.fill.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
    expect((c.fill.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
  });

  testWidgets('the tile adds no semantics node', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [CloudyIconTile(CloudyIcons.terminal), Text('deploy logs')],
        ),
      ),
    );
    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        walk(child);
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
    expect(labels, ['deploy logs']);
    handle.dispose();
  });
}
