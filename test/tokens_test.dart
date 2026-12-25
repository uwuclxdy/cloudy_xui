// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Hex pins for every generated token colour.
//
// Independent source: a headless Chrome canvas readback of the web tokens.css
// itself, never the generator's converter. Each token is set as a
// `background-color: var(--x)` under its theme, so Chrome resolves every alias
// and `color-mix()`; the computed colour is painted on a 1x1 canvas and read
// with getImageData. A translucent colour reads opaque, its alpha converted by
// hand (0.72 x 255 = 183.6 -> 0xB8).
//   method: google-chrome-stable --headless --disable-gpu --no-sandbox
//     --dump-dom of a local probe page
//   Chrome 159.0.8154.107
// Every colour matches Chrome to the level except four one-level Skia
// color-management artifacts: accent-2 in both themes (Chrome paints
// oklch(0.855 0.086 48) as #FFBF9F and oklch(0.410 0.140 42) as #842500, the
// standard route yields blue 158.498 and green 36.497, #FFBF9E and #842400),
// dark cat qml (Chrome #43A51D vs standard #44A51D) and light cat vue (Chrome
// #049460 vs standard #049360). The generator ships the standard route's value
// for each; the pins below carry a comment where they diverge.
// The four cursor-v1.css colours were read back the same way and match:
//   mocha cursor-comet #68BBEF, mocha cursor-halo-ink #ADDFFF,
//   latte cursor-comet #006BA4, latte cursor-halo-ink #B0E2FF
import 'dart:io';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mocha = <(String, Object, Object)>[
    ('well', cloudyMocha.well, const Color(0xFF131927)),
    ('bg', cloudyMocha.bg, const Color(0xFF1C2233)),
    ('surface1', cloudyMocha.surface1, const Color(0xFF262D40)),
    ('surface2', cloudyMocha.surface2, const Color(0xFF31394D)),
    ('surface3', cloudyMocha.surface3, const Color(0xFF3D465C)),
    ('line', cloudyMocha.line, const Color(0xFF31394D)),
    ('lineSoft', cloudyMocha.lineSoft, const Color(0xFF2F374A)),
    ('text', cloudyMocha.text, const Color(0xFFEAEFFA)),
    ('text2', cloudyMocha.text2, const Color(0xFFCFD7EC)),
    ('text3', cloudyMocha.text3, const Color(0xFFC5CEE5)),
    ('text4', cloudyMocha.text4, const Color(0xFFB9C4DE)),
    ('textPlaceholder', cloudyMocha.textPlaceholder, const Color(0xFF81899C)),
    ('textDisabled', cloudyMocha.textDisabled, const Color(0xFFA3ABBE)),
    ('skyPeak', cloudyMocha.skyPeak, const Color(0xFF3D4558)),
    ('skyMid', cloudyMocha.skyMid, const Color(0xFF1D2437)),
    ('bandAccent', cloudyMocha.bandAccent, const Color(0xFF172640)),
    ('accent', cloudyMocha.accent, const Color(0xFF68BBEF)),
    ('accentHover', cloudyMocha.accentHover, const Color(0xFF9BE1FF)),
    ('accentPress', cloudyMocha.accentPress, const Color(0xFF63B1E2)),
    ('accentText', cloudyMocha.accentText, const Color(0xFF8DD8FF)),
    ('accentQuiet', cloudyMocha.accentQuiet, const Color(0xFF33415A)),
    ('accentLine', cloudyMocha.accentLine, const Color(0x6168BBEF)),
    ('onAccent', cloudyMocha.onAccent, const Color(0xFF171A24)),
    ('focusRing', cloudyMocha.focusRing, const Color(0xFF68BBEF)),
    ('eye', cloudyMocha.eye, const Color(0xFF1E8FF0)),
    ('inkOnEye', cloudyMocha.inkOnEye, const Color(0xFF090D19)),
    ('ink', cloudyMocha.ink, const Color(0xFFCAD4ED)),
    ('cel', cloudyMocha.cel, const Color(0xFF424A5E)),
    // Chrome #FFBF9F; see the file header.
    ('accent2', cloudyMocha.accent2, const Color(0xFFFFBF9E)),
    ('success', cloudyMocha.success, const Color(0xFF8FE1A1)),
    ('warning', cloudyMocha.warning, const Color(0xFFE6C873)),
    ('danger', cloudyMocha.danger, const Color(0xFFFFB9BE)),
    ('dangerText', cloudyMocha.dangerText, const Color(0xFFFFCCCF)),
    ('onDanger', cloudyMocha.onDanger, const Color(0xFF231718)),
    ('successQuiet', cloudyMocha.successQuiet, const Color(0xFF1F3423)),
    ('warningQuiet', cloudyMocha.warningQuiet, const Color(0xFF352D18)),
    ('dangerQuiet', cloudyMocha.dangerQuiet, const Color(0xFF402527)),
    ('backdrop', cloudyMocha.backdrop, const Color(0xA80A0D16)),
    ('litEdge', cloudyMocha.litEdge.top.color, const Color(0x16FFFFFF)),
    ('litEdge2', cloudyMocha.litEdge2.top.color, const Color(0x1AFFFFFF)),
    ('cardLine', cloudyMocha.cardLine.color, const Color(0xFFCAD4ED)),
    ('brandRing', cloudyMocha.brandRing, const Color(0xFFCAD4ED)),
    ('glassBarTint', cloudyMocha.glassBarTint, const Color(0xB8090D19)),
    ('glassTint', cloudyMocha.glassTint, const Color(0xC7262D40)),
    ('glassText2', cloudyMocha.glassText2, const Color(0xFFCFD7EC)),
    ('glassDim', cloudyMocha.glassDim, const Color(0xFFCCD4E9)),
    ('glassDanger', cloudyMocha.glassDanger, const Color(0xFFFFC5CF)),
    ('glassDangerText', cloudyMocha.glassDangerText, const Color(0xFFFFC8D2)),
    ('glassDisabled', cloudyMocha.glassDisabled, const Color(0xFFA6AEC2)),
    ('glassEdge', cloudyMocha.glassEdge, const Color(0x1AFFFFFF)),
    (
      'glassSeries',
      cloudyMocha.glassSeries,
      const [Color(0xFF63B6E9), Color(0xFFF6946D)],
    ),
    ('glassAccentText', cloudyMocha.glassAccentText, const Color(0xFF88DFFF)),
    ('glassAccent', cloudyMocha.glassAccent, const Color(0xFF68BBEF)),
    // tokens.css `--glass-quiet-share: 16%`, `--glass-line-share: 38%`.
    ('glassQuietShare', cloudyMocha.glassQuietShare, 0.16),
    ('glassLineShare', cloudyMocha.glassLineShare, 0.38),
    // A tint off glass lies on whatever is under it.
    ('tintGround', cloudyMocha.tintGround, const Color(0x00000000)),
    // `--glass-ground: transparent`.
    ('glassGround', cloudyMocha.glassGround, const Color(0x00000000)),
    ('iconDim', cloudyMocha.iconDim, 0.7),
  ];
  for (final (name, actual, expected) in mocha) {
    test('mocha $name', () => expect(actual, expected));
  }

  test('mocha chartSeries', () {
    expect(cloudyMocha.chartSeries, const [
      Color(0xFF5FB1E5),
      Color(0xFFF2916A),
      Color(0xFFD7BDF8),
      Color(0xFF73C385),
    ]);
  });

  test('mocha accentGlow', () {
    expect(
      cloudyMocha.accentGlow,
      const BoxShadow(color: Color(0x8C68BBEF), blurRadius: 10),
    );
  });

  test('mocha elevation coats', () {
    expect(cloudyMocha.elev1, const [
      BoxShadow(
        color: Color(0xB802040D),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0xA802040D),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x9902040D),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -4,
      ),
    ]);
    expect(cloudyMocha.elev2, const [
      BoxShadow(
        color: Color(0xA802040D),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x9E02040D),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -2,
      ),
      BoxShadow(
        color: Color(0x9402040D),
        offset: Offset(0, 10),
        blurRadius: 18,
        spreadRadius: -8,
      ),
    ]);
    expect(cloudyMocha.elevFloat, const [
      BoxShadow(
        color: Color(0xB8010208),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0xAD010208),
        offset: Offset(0, 6),
        blurRadius: 12,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0xA8010208),
        offset: Offset(0, 14),
        blurRadius: 22,
        spreadRadius: -10,
      ),
    ]);
  });

  test('mocha cardLine is the 1px drawn hairline outside the box', () {
    expect(
      cloudyMocha.cardLine,
      const BoxShadow(color: Color(0xFFCAD4ED), spreadRadius: 1),
    );
    expect(cloudyMocha.cardLine.offset, Offset.zero);
    expect(cloudyMocha.cardLine.blurRadius, 0);
  });

  final latte = <(String, Object, Object)>[
    ('well', cloudyLatte.well, const Color(0xFFE2E6EF)),
    ('bg', cloudyLatte.bg, const Color(0xFFEDF0F7)),
    ('surface1', cloudyLatte.surface1, const Color(0xFFFCFDFF)),
    ('surface2', cloudyLatte.surface2, const Color(0xFFE6E9F3)),
    ('surface3', cloudyLatte.surface3, const Color(0xFFDBE0EB)),
    ('line', cloudyLatte.line, const Color(0xFFD6DBE6)),
    ('lineSoft', cloudyLatte.lineSoft, const Color(0xFFE0E4EE)),
    ('text', cloudyLatte.text, const Color(0xFF090D19)),
    ('text2', cloudyLatte.text2, const Color(0xFF363E52)),
    ('text3', cloudyLatte.text3, const Color(0xFF3A4256)),
    ('text4', cloudyLatte.text4, const Color(0xFF40485C)),
    ('textPlaceholder', cloudyLatte.textPlaceholder, const Color(0xFF636771)),
    ('textDisabled', cloudyLatte.textDisabled, const Color(0xFF565B66)),
    ('skyPeak', cloudyLatte.skyPeak, const Color(0xFFAAB8DA)),
    ('skyMid', cloudyLatte.skyMid, const Color(0xFFCBD3E7)),
    ('bandAccent', cloudyLatte.bandAccent, const Color(0xFFDDE8FE)),
    ('accent', cloudyLatte.accent, const Color(0xFF0059BF)),
    ('accentHover', cloudyLatte.accentHover, const Color(0xFF004192)),
    ('accentPress', cloudyLatte.accentPress, const Color(0xFF00387C)),
    ('accentText', cloudyLatte.accentText, const Color(0xFF004495)),
    ('accentQuiet', cloudyLatte.accentQuiet, const Color(0xFFE1E9FA)),
    ('accentLine', cloudyLatte.accentLine, const Color(0x570059BF)),
    ('onAccent', cloudyLatte.onAccent, const Color(0xFFFCFEFF)),
    ('focusRing', cloudyLatte.focusRing, const Color(0xFF004495)),
    ('eye', cloudyLatte.eye, const Color(0xFF0A85F6)),
    ('inkOnEye', cloudyLatte.inkOnEye, const Color(0xFF090D19)),
    ('ink', cloudyLatte.ink, const Color(0xFF090D19)),
    ('cel', cloudyLatte.cel, const Color(0xFF8C9DCB)),
    // Chrome #842500; see the file header.
    ('accent2', cloudyLatte.accent2, const Color(0xFF842400)),
    ('success', cloudyLatte.success, const Color(0xFF00521F)),
    ('warning', cloudyLatte.warning, const Color(0xFF603C00)),
    ('danger', cloudyLatte.danger, const Color(0xFF900020)),
    ('dangerText', cloudyLatte.dangerText, const Color(0xFF7F0018)),
    ('onDanger', cloudyLatte.onDanger, const Color(0xFFFFFDFD)),
    ('successQuiet', cloudyLatte.successQuiet, const Color(0xFFE4F8E7)),
    ('warningQuiet', cloudyLatte.warningQuiet, const Color(0xFFFEF0D9)),
    ('dangerQuiet', cloudyLatte.dangerQuiet, const Color(0xFFFDE7E6)),
    ('backdrop', cloudyLatte.backdrop, const Color(0x52505561)),
    ('litEdge', cloudyLatte.litEdge.bottom.color, const Color(0x206A7184)),
    ('litEdge2', cloudyLatte.litEdge2.bottom.color, const Color(0x256A7184)),
    ('cardLine', cloudyLatte.cardLine.color, const Color(0xFF090D19)),
    ('brandRing', cloudyLatte.brandRing, const Color(0xFF090D19)),
    ('glassBarTint', cloudyLatte.glassBarTint, const Color(0xD1FEFDF8)),
    ('glassTint', cloudyLatte.glassTint, const Color(0xC7FCFDFF)),
    ('glassText2', cloudyLatte.glassText2, const Color(0xFF363E52)),
    ('glassDim', cloudyLatte.glassDim, const Color(0xFF3A4256)),
    ('glassDanger', cloudyLatte.glassDanger, const Color(0xFF900020)),
    ('glassDangerText', cloudyLatte.glassDangerText, const Color(0xFF7F0018)),
    ('glassDisabled', cloudyLatte.glassDisabled, const Color(0xFF565B66)),
    ('glassEdge', cloudyLatte.glassEdge, const Color(0x1F4E5566)),
    (
      'glassSeries',
      cloudyLatte.glassSeries,
      const [Color(0xFF055F89), Color(0xFF9B3B08)],
    ),
    ('glassAccentText', cloudyLatte.glassAccentText, const Color(0xFF004495)),
    ('glassAccent', cloudyLatte.glassAccent, const Color(0xFF0059BF)),
    // tokens.css light block `--glass-quiet-share: 12%`, `--glass-line-share:
    // 34%`.
    ('glassQuietShare', cloudyLatte.glassQuietShare, 0.12),
    ('glassLineShare', cloudyLatte.glassLineShare, 0.34),
    ('tintGround', cloudyLatte.tintGround, const Color(0x00000000)),
    ('glassGround', cloudyLatte.glassGround, const Color(0x00000000)),
    ('iconDim', cloudyLatte.iconDim, 0.9),
  ];
  for (final (name, actual, expected) in latte) {
    test('latte $name', () => expect(actual, expected));
  }

  test('latte chartSeries', () {
    expect(cloudyLatte.chartSeries, const [
      Color(0xFF055F89),
      Color(0xFF9B3B08),
      Color(0xFF5E2C8A),
      Color(0xFF0B6A30),
    ]);
  });

  test('latte accentGlow', () {
    expect(
      cloudyLatte.accentGlow,
      const BoxShadow(color: Color(0x4D0059BF), blurRadius: 10),
    );
  });

  test('latte elevation coats', () {
    expect(cloudyLatte.elev1, const [
      BoxShadow(
        color: Color(0x426A7184),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x3B6A7184),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x366A7184),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -4,
      ),
    ]);
    expect(cloudyLatte.elev2, const [
      BoxShadow(
        color: Color(0x3D6A7184),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x366A7184),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -2,
      ),
      BoxShadow(
        color: Color(0x306A7184),
        offset: Offset(0, 10),
        blurRadius: 18,
        spreadRadius: -8,
      ),
    ]);
    expect(cloudyLatte.elevFloat, const [
      BoxShadow(
        color: Color(0x426A7184),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x3B6A7184),
        offset: Offset(0, 6),
        blurRadius: 12,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0x366A7184),
        offset: Offset(0, 14),
        blurRadius: 22,
        spreadRadius: -10,
      ),
    ]);
  });

  test('latte cardLine is the 1px drawn hairline outside the box', () {
    expect(
      cloudyLatte.cardLine,
      const BoxShadow(color: Color(0xFF090D19), spreadRadius: 1),
    );
    expect(cloudyLatte.cardLine.offset, Offset.zero);
    expect(cloudyLatte.cardLine.blurRadius, 0);
  });

  test('the pointer trail tokens are the cursor-v1.css values', () {
    expect(cloudyCursorDark.comet, const Color(0xFF68BBEF));
    expect(cloudyCursorDark.haloInk, const Color(0xFFADDFFF));
    expect(cloudyCursorDark.haloPeak, 0.08);
    expect(cloudyCursorDark.haloBlend, BlendMode.screen);
    expect(cloudyCursorLight.comet, const Color(0xFF006BA4));
    expect(cloudyCursorLight.haloInk, const Color(0xFFB0E2FF));
    expect(cloudyCursorLight.haloPeak, 0.40);
    expect(cloudyCursorLight.haloBlend, BlendMode.darken);
  });

  test('the comet clears the 3:1 graphics floor on its binding surface', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    // `node tools/contrast.mjs` on the painted hexes: #68BBEF on #262D40
    // 6.49:1, #006BA4 on #EDF0F7 5.06:1.
    final dark = contrast(cloudyCursorDark.comet, cloudyMocha.surface1);
    final light = contrast(cloudyCursorLight.comet, cloudyLatte.bg);
    expect(dark, closeTo(6.49, 0.005));
    expect(light, closeTo(5.06, 0.005));
    expect(dark, greaterThanOrEqualTo(3));
    expect(light, greaterThanOrEqualTo(3));
  });

  test('the dark line-soft reads between rows on a card and on the page', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    // WCAG on the painted hexes, #2F374A on #262D40 1.153:1 and on #1C2233
    // 1.332:1.
    expect(
      contrast(cloudyMocha.lineSoft, cloudyMocha.surface1),
      closeTo(1.153, 0.001),
    );
    expect(
      contrast(cloudyMocha.lineSoft, cloudyMocha.bg),
      closeTo(1.332, 0.001),
    );
  });

  test('lit-edge level counts are the painted deltas', () {
    // 18 / 21 sRGB levels, computed by the generator from alpha over surface1.
    expect(cloudyMocha.litEdge.top.color.a, closeTo(0.085, 0.002));
    expect(cloudyMocha.litEdge2.top.color.a, closeTo(0.100, 0.002));
    expect(cloudyLatte.litEdge.bottom.color.a, closeTo(0.125, 0.002));
    expect(cloudyLatte.litEdge2.bottom.color.a, closeTo(0.145, 0.002));
  });

  test('type ladder tops at the 64px display step', () {
    expect(CloudyType.xs.fontSize, 11);
    expect(CloudyType.sm.fontSize, 12);
    expect(CloudyType.base.fontSize, 14);
    expect(CloudyType.md.fontSize, 16);
    expect(CloudyType.lg.fontSize, 20);
    expect(CloudyType.xl.fontSize, 26);
    expect(CloudyType.x2l.fontSize, 34);
    expect(CloudyType.x3l.fontSize, 46);
    expect(CloudyType.x4l.fontSize, 64);
    // 64 x -0.045em.
    expect(CloudyType.x4l.letterSpacing, -2.88);
    // A unit line height, so the 64px step's line box is 64px, not 70.4.
    expect(CloudyType.x4l.height, 1);
  });

  test('statValue is the 34px readout with -0.03em tracking', () {
    // -0.03 x 34 = -1.02.
    expect(CloudyType.statValue.fontSize, 34);
    expect(CloudyType.statValue.letterSpacing, -1.02);
    expect(CloudyType.statValue.fontFamily, CloudyType.monoFamily);
  });

  test('icon dim is per brightness', () {
    expect(CloudyIconDim.dimDark, 0.7);
    expect(CloudyIconDim.dimLight, 0.9);
  });

  test('a tint lays its colour at the share, or mixes it onto a ground', () {
    // Off glass: the colour at that alpha, exactly as the families painted it
    // before the tint ground existed.
    expect(
      CloudyMix.tint(
        cloudyMocha.accent,
        0.24,
        const Color(0x00000000),
        cloudyMocha,
      ),
      cloudyMocha.accent.withValues(alpha: 0.24),
    );
    // On the mocha bar's tone: Chrome paints `color-mix(in srgb,
    // var(--accent) 24%, var(--bg))` #2E4760, the declared channels mixed.
    expect(
      CloudyMix.tint(
        cloudyMocha.accent,
        0.24,
        cloudyMocha.bg,
        cloudyMocha,
      ).toARGB32(),
      0xFF2E4760,
    );
  });

  test('a mix reads declared channels for a token, never for a near miss', () {
    // Light --accent itself: Chrome paints the 70/30 remix into text 0xFF00428D
    // (tag_test). A colour a thousandth of a channel off it paints the same hex
    // but is no token, so it mixes as painted, by hand: 0.7 x (0.255, 89, 191)
    // + 0.3 x text's declared (9.06, 13.39, 25.17) = (2.90, 66.32, 141.25).
    expect(
      CloudyMix.tint(
        cloudyLatte.accent,
        0.7,
        cloudyLatte.text,
        cloudyLatte,
      ).toARGB32(),
      0xFF00428D,
    );
    const near = Color.from(
      alpha: 1,
      red: 0.001,
      green: 89 / 255,
      blue: 191 / 255,
    );
    expect(near.toARGB32(), cloudyLatte.accent.toARGB32());
    expect(
      CloudyMix.tint(near, 0.7, cloudyLatte.text, cloudyLatte).toARGB32(),
      0xFF03428D,
    );
  });

  test('a glass surface dims icons at 0.9', () {
    expect(CloudyIconDim.glass, 0.9);
  });

  test('the glass quiet fill and accent line mix opaque onto the ground', () {
    // Chrome's paint of the web expressions, `color-mix(in oklch, ...)` for
    // the fill and `color-mix(in srgb, ...)` for the line, latte mixing the
    // out-of-gamut accent before the clip.
    final cases = <(String, Color, Color)>[
      (
        'mocha quiet bar',
        CloudyMix.glassQuiet(cloudyMocha, cloudyMocha.bg),
        const Color(0xFF2A374F),
      ),
      (
        'mocha quiet panel',
        CloudyMix.glassQuiet(cloudyMocha, cloudyMocha.surface1),
        const Color(0xFF33415A),
      ),
      (
        'mocha line bar',
        CloudyMix.glassLine(cloudyMocha, cloudyMocha.bg),
        const Color(0xFF395C7B),
      ),
      (
        'mocha line panel',
        CloudyMix.glassLine(cloudyMocha, cloudyMocha.surface1),
        const Color(0xFF3F6383),
      ),
      (
        'latte quiet bar',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.bg),
        const Color(0xFFD4DDF2),
      ),
      (
        'latte quiet panel',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.surface1),
        const Color(0xFFE1E9FA),
      ),
      (
        'latte line bar',
        CloudyMix.glassLine(cloudyLatte, cloudyLatte.bg),
        const Color(0xFF93BDE4),
      ),
      (
        'latte line panel',
        CloudyMix.glassLine(cloudyLatte, cloudyLatte.surface1),
        const Color(0xFF9DC6EA),
      ),
    ];
    for (final (name, actual, expected) in cases) {
      expect(
        actual.toARGB32().toRadixString(16),
        expected.toARGB32().toRadixString(16),
        reason: name,
      );
    }
  });

  test(
    'a tint of a translucent colour is the web color-mix, premultiplied',
    () {
      // `color-mix(in srgb, X share, G)` interpolates premultiplied: alpha is
      // a*s + ag*(1-s) and each colour channel is (c*a*s + cg*ag*(1-s)) over
      // that alpha. Hand-computed, never through the code under test:
      //   X red at alpha 0.5, share 0.5 over opaque white: alpha 0.75, red
      //   (0.25 + 0.5) / 0.75 = 1, green and blue 0.5 / 0.75 = 0.6667.
      //   the same X over white at alpha 0.5: alpha 0.5, red (0.25 + 0.25) /
      //   0.5 = 1, green and blue 0.25 / 0.5 = 0.5.
      //   an opaque X over an opaque ground (the callers today) is the plain
      //   50/50 mix; any X over a transparent ground is the colour at
      //   share * alpha, which the fold already gave.
      final cases = <(String, Color, double, Color, (int, int, int, int))>[
        (
          'translucent over opaque',
          const Color(0x80FF0000),
          0.5,
          const Color(0xFFFFFFFF),
          (0xBF, 0xFF, 0xAA, 0xAA),
        ),
        (
          'translucent over translucent',
          const Color(0x80FF0000),
          0.5,
          const Color(0x80FFFFFF),
          (0x80, 0xFF, 0x80, 0x80),
        ),
        (
          'opaque over opaque',
          const Color(0xFFFF0000),
          0.5,
          const Color(0xFF0000FF),
          (0xFF, 0x80, 0x00, 0x80),
        ),
        (
          'translucent over transparent',
          const Color(0x80FF0000),
          0.5,
          const Color(0x00000000),
          (0x40, 0xFF, 0x00, 0x00),
        ),
      ];
      int level(double v) => (v * 255).round();
      for (final (name, colour, share, ground, want) in cases) {
        final got = CloudyMix.tint(colour, share, ground, cloudyMocha);
        final (a, r, g, b) = want;
        expect(
          (level(got.a) - a).abs(),
          lessThanOrEqualTo(1),
          reason: '$name a',
        );
        expect(
          (level(got.r) - r).abs(),
          lessThanOrEqualTo(1),
          reason: '$name r',
        );
        expect(
          (level(got.g) - g).abs(),
          lessThanOrEqualTo(1),
          reason: '$name g',
        );
        expect(
          (level(got.b) - b).abs(),
          lessThanOrEqualTo(1),
          reason: '$name b',
        );
      }
    },
  );

  test('a tint whose weights are both zero is transparent, never NaN', () {
    // A transparent colour at its whole share: alpha 0 x 1 + 1 x 0 = 0, so
    // the premultiplied channels are 0 / 0.
    final got = CloudyMix.tint(
      const Color(0x00FF0000),
      1,
      const Color(0xFFFFFFFF),
      cloudyMocha,
    );
    expect(got.a, 0);
    expect([got.r, got.g, got.b].any((c) => c.isNaN), isFalse);
  });

  test('the page column is 1200', () {
    expect(CloudyLayout.pageW, 1200);
  });

  test('radius ladder is 12 / 20 / 24 / pill', () {
    expect(CloudyRadii.r1, 12);
    expect(CloudyRadii.r2, 20);
    expect(CloudyRadii.dock, 24);
    expect(CloudyRadii.sharp, 0);
    expect(CloudyRadii.pill, 999);
  });

  test('press duration and scales', () {
    expect(CloudyMotion.press, const Duration(milliseconds: 380));
    expect(CloudyMotion.pressScaleX, 1.05);
    expect(CloudyMotion.pressScaleY, 0.90);
    expect(CloudyMotion.hoverScale, 1.03);
  });

  test('the press spring runs through its sampled stops', () {
    const curve = CloudyMotion.pressSpring;
    expect(curve.transform(0), 0.0);
    expect(curve.transform(1), 1.0);
    // Three sampled stops, plus one between-stop value hand-interpolated:
    //   t = 0.26 sits between 0.25 -> 0.7267 and 0.270833 -> 0.7954.
    //   fraction = (0.26 - 0.25) / (0.270833 - 0.25) = 0.01 / 0.020833 ~= 0.48001
    //   y = 0.7267 + (0.7954 - 0.7267) * 0.48001 ~= 0.759676
    expect(curve.transform(0.25), closeTo(0.7267, 1e-6));
    expect(curve.transform(0.5), closeTo(1.1823, 1e-6));
    expect(curve.transform(0.75), closeTo(1.0904, 1e-6));
    expect(curve.transform(0.26), closeTo(0.759676, 1e-4));
  });

  test('no BackdropFilter / retired on-colour identifiers survive', () {
    for (final path in ['lib/src/tokens.dart', 'lib/src/theme.dart']) {
      final src = File(path).readAsStringSync().toLowerCase();
      for (final banned in [
        'onsuccess',
        'onwarning',
        'onaccent2',
        'backdropfilter',
      ]) {
        expect(src.contains(banned), isFalse, reason: '$banned found in $path');
      }
    }
  });

  test('the caps label comment points at CloudyLabel, not the caller', () {
    final lines = File('lib/src/foundations.dart').readAsLinesSync();
    final at = lines.indexWhere(
      (l) => l.contains('static const TextStyle label ='),
    );
    expect(at, greaterThan(0));
    final comment = [
      for (var i = at - 1; i >= 0 && lines[i].trim().startsWith('//'); i--)
        lines[i].trim(),
    ].reversed.join(' ').toLowerCase();
    expect(comment, contains('cloudylabel'));
    expect(comment, isNot(contains('uppercase the string')));
  });
  test('categorical and language palettes match Chrome', () {
    final dark = <String, Object>{
      'rosewater': cloudyCatDark.rosewater,
      'flamingo': cloudyCatDark.flamingo,
      'pink': cloudyCatDark.pink,
      'mauve': cloudyCatDark.mauve,
      'red': cloudyCatDark.red,
      'maroon': cloudyCatDark.maroon,
      'peach': cloudyCatDark.peach,
      'yellow': cloudyCatDark.yellow,
      'green': cloudyCatDark.green,
      'teal': cloudyCatDark.teal,
      'sky': cloudyCatDark.sky,
      'sapphire': cloudyCatDark.sapphire,
      'blue': cloudyCatDark.blue,
      'lavender': cloudyCatDark.lavender,
      'rust': cloudyCatDark.rust,
      'javascript': cloudyCatDark.javascript,
      'typescript': cloudyCatDark.typescript,
      'python': cloudyCatDark.python,
      'csharp': cloudyCatDark.csharp,
      'java': cloudyCatDark.java,
      'go': cloudyCatDark.go,
      'html': cloudyCatDark.html,
      'css': cloudyCatDark.css,
      'shell': cloudyCatDark.shell,
      'php': cloudyCatDark.php,
      'kotlin': cloudyCatDark.kotlin,
      'qml': cloudyCatDark.qml,
      'c': cloudyCatDark.c,
      'cpp': cloudyCatDark.cpp,
      'vue': cloudyCatDark.vue,
      'svelte': cloudyCatDark.svelte,
      'lua': cloudyCatDark.lua,
      'nix': cloudyCatDark.nix,
      'dockerfile': cloudyCatDark.dockerfile,
      'makefile': cloudyCatDark.makefile,
    };
    final light = <String, Object>{
      'rosewater': cloudyCatLight.rosewater,
      'flamingo': cloudyCatLight.flamingo,
      'pink': cloudyCatLight.pink,
      'mauve': cloudyCatLight.mauve,
      'red': cloudyCatLight.red,
      'maroon': cloudyCatLight.maroon,
      'peach': cloudyCatLight.peach,
      'yellow': cloudyCatLight.yellow,
      'green': cloudyCatLight.green,
      'teal': cloudyCatLight.teal,
      'sky': cloudyCatLight.sky,
      'sapphire': cloudyCatLight.sapphire,
      'blue': cloudyCatLight.blue,
      'lavender': cloudyCatLight.lavender,
      'rust': cloudyCatLight.rust,
      'javascript': cloudyCatLight.javascript,
      'typescript': cloudyCatLight.typescript,
      'python': cloudyCatLight.python,
      'csharp': cloudyCatLight.csharp,
      'java': cloudyCatLight.java,
      'go': cloudyCatLight.go,
      'html': cloudyCatLight.html,
      'css': cloudyCatLight.css,
      'shell': cloudyCatLight.shell,
      'php': cloudyCatLight.php,
      'kotlin': cloudyCatLight.kotlin,
      'qml': cloudyCatLight.qml,
      'c': cloudyCatLight.c,
      'cpp': cloudyCatLight.cpp,
      'vue': cloudyCatLight.vue,
      'svelte': cloudyCatLight.svelte,
      'lua': cloudyCatLight.lua,
      'nix': cloudyCatLight.nix,
      'dockerfile': cloudyCatLight.dockerfile,
      'makefile': cloudyCatLight.makefile,
    };
    final expected = <String, String>{
      'dark rosewater': '#F5E0DC',
      'dark flamingo': '#F2CDCD',
      'dark pink': '#F5C2E7',
      'dark mauve': '#CBA6F7',
      'dark red': '#F38BA8',
      'dark maroon': '#EBA0AC',
      'dark peach': '#FAB387',
      'dark yellow': '#F8E2AF',
      'dark green': '#A6E3A2',
      'dark teal': '#94E2D5',
      'dark sky': '#89DCEB',
      'dark sapphire': '#75C7EC',
      'dark blue': '#89B4FA',
      'dark lavender': '#B4BEFE',
      'dark rust': '#DEA585',
      'dark javascript': '#F1E059',
      'dark typescript': '#3A8297',
      'dark python': '#417DB1',
      'dark csharp': '#238C0B',
      'dark java': '#B0721A',
      'dark go': '#04ADD8',
      'dark html': '#E34C25',
      'dark css': '#856DB0',
      'dark shell': '#8AE050',
      'dark php': '#6776B0',
      'dark kotlin': '#A97BFF',
      'dark qml': '#44A51D', // Chrome paints #43A51D; see the file header.
      'dark c': '#767885',
      'dark cpp': '#F34B7D',
      'dark vue': '#43B882',
      'dark svelte': '#FF3E03',
      'dark lua': '#4072E9',
      'dark nix': '#7E7EFF',
      'dark dockerfile': '#667D84',
      'dark makefile': '#50872A',
      'light rosewater': '#A95C4B',
      'light flamingo': '#C66364',
      'light pink': '#C757AC',
      'light mauve': '#8839EF',
      'light red': '#D20E38',
      'light maroon': '#E64554',
      'light peach': '#DE5402',
      'light yellow': '#B67103',
      'light green': '#359419',
      'light teal': '#108F96',
      'light sky': '#038ABF',
      'light sapphire': '#0D798B',
      'light blue': '#1D66F5',
      'light lavender': '#6477EB',
      'light rust': '#AA7555',
      'light javascript': '#938100',
      'light typescript': '#2B7489',
      'light python': '#3672A5',
      'light csharp': '#1B8600',
      'light java': '#B0721A',
      'light go': '#008BB5',
      'light html': '#E34C25',
      'light css': '#563D7C',
      'light shell': '#409300',
      'light php': '#4F5D95',
      'light kotlin': '#9567E9',
      'light qml': '#319400',
      'light c': '#535461',
      'light cpp': '#E73F73',
      'light vue': '#049360', // Chrome paints #049460; see the file header.
      'light svelte': '#F63300',
      'light lua': '#000080',
      'light nix': '#7371F1',
      'light dockerfile': '#384D54',
      'light makefile': '#427819',
    };
    expect(dark.length, 35);
    expect(light.length, 35);
    for (final entry in expected.entries) {
      final [which, name] = entry.key.split(' ');
      final actual = which == 'dark' ? dark[name]! : light[name]!;
      expect(
        actual,
        Color(int.parse('FF${entry.value.substring(1)}', radix: 16)),
        reason: entry.key,
      );
    }
  });
}
