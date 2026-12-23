// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Hex pins for every generated token colour.
//
// Independent source: a headless Chrome canvas readback — fillStyle set to the
// css oklch value, getImageData read back — the web's own renderer, never the
// generator's converter.
//   method: google-chrome-stable --headless --disable-gpu --no-sandbox
//     --dump-dom of a local probe page
//   Chrome 154.0.8037.97
// Every colour matches Chrome to the level except four one-level Skia
// color-management artifacts: light chart series 4 (Chrome paints
// oklch(0.50 0.135 150) as #077736, the standard route yields #087736), dark
// cat qml (Chrome #43A51D vs standard #44A51D), light cat vue (Chrome #049460
// vs standard #049360), and light glass-disabled (Chrome 157.0.8103.38 paints
// oklch(0.534 0.016 275) as #6A6C77, the standard route's blue 118.4977 rounds
// to #6A6C76). The generator ships the standard route's value for each; the
// pins below carry a comment where they diverge.
// The four new fold colours (card-line and brand-ring, both themes) were read
// back the same way, Chrome 154.0.8037.97, and match the standard route:
//   method: google-chrome-stable --headless --disable-gpu --no-sandbox
//     --dump-dom of a local probe page
//   mocha card-line #5A5C70, mocha brand-ring #E095C7,
//   latte card-line #A1A4B2, latte brand-ring #A54C8B
// The four cursor-v1.css colours were read back the same way, Chrome
// 154.0.8037.97, and match the standard route:
//   mocha cursor-comet #68BBEF, mocha cursor-halo-ink #ADDFFF,
//   latte cursor-comet #006BA4, latte cursor-halo-ink #B0E2FF
// The glass colours were read back the same way, Chrome 154.0.0.0 headless
// (the alpha tokens read opaque, their alpha hand-converted: 0.90 x 255 =
// 229.5 -> 0xE6, 0.93 -> 237.15 -> 0xED, 0.10 -> 25.5 -> 0x1A, 0.12 -> 30.6
// -> 0x1F), and match the standard route:
//   mocha glass-bar-tint #20222E, glass-edge #FFFFFF; latte glass-bar-tint
//   #EFF0F4, glass-edge #505466
// The rest of the glass block was read back the same way, Chrome
// 156.0.8078.79 headless (glass-tint 0.78 x 255 = 198.9 -> 0xC7), and matches
// the standard route:
//   method: google-chrome-stable --headless --disable-gpu --no-sandbox
//     --dump-dom of a local probe page
//   mocha glass-tint #2B2D3A, glass-text-2 #D0D3E8, glass-dim #D0D3E8,
//   glass-danger #FFC5CF, glass-danger-text #FFC8D2, glass-disabled #AAACC1,
//   glass-series-1 #63B6E9, glass-series-2 #F6946D, glass-accent-text
//   #88DFFF, glass-accent (= --accent) #68BBEF; latte glass-tint #FDFDFF,
//   glass-text-2 (= --text-2) #4A4C58, glass-dim #4F525D, glass-danger-text
//   #9F002D, glass-series-1/2 (= --chart-series-1/2) #036B9A / #AC430E
// Four light glass colours were read back the same way, Chrome 157.0.8103.38:
//   glass-danger #A70034, glass-disabled #6A6C77 (the divergence above),
//   glass-accent-text #00558D, glass-accent #0072B0
// The dark line-soft, oklch(0.3379 0.024 280), was read back the same way,
// Chrome 159.0.8154.58, and matches the standard route: #353644.
import 'dart:io';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mocha = <(String, Object, Object)>[
    ('well', cloudyMocha.well, const Color(0xFF171923)),
    ('bg', cloudyMocha.bg, const Color(0xFF20222E)),
    ('surface1', cloudyMocha.surface1, const Color(0xFF2B2D3A)),
    ('surface2', cloudyMocha.surface2, const Color(0xFF363847)),
    ('surface3', cloudyMocha.surface3, const Color(0xFF434555)),
    ('line', cloudyMocha.line, const Color(0xFF363847)),
    ('lineSoft', cloudyMocha.lineSoft, const Color(0xFF353644)),
    ('text', cloudyMocha.text, const Color(0xFFDADCF2)),
    ('text2', cloudyMocha.text2, const Color(0xFFB9BCD1)),
    ('text3', cloudyMocha.text3, const Color(0xFFA0A3B8)),
    ('text4', cloudyMocha.text4, const Color(0xFF9497AB)),
    ('textPlaceholder', cloudyMocha.textPlaceholder, const Color(0xFF85889C)),
    ('textDisabled', cloudyMocha.textDisabled, const Color(0xFF85889C)),
    ('skyPeak', cloudyMocha.skyPeak, const Color(0xFF203043)),
    ('skyMid', cloudyMocha.skyMid, const Color(0xFF202838)),
    ('bandAccent', cloudyMocha.bandAccent, const Color(0xFF0B283B)),
    ('accent', cloudyMocha.accent, const Color(0xFF68BBEF)),
    ('accentHover', cloudyMocha.accentHover, const Color(0xFF77CFFF)),
    ('accentPress', cloudyMocha.accentPress, const Color(0xFF59A8D8)),
    ('accentText', cloudyMocha.accentText, const Color(0xFF77CFFF)),
    ('accentQuiet', cloudyMocha.accentQuiet, const Color(0x2968BBEF)),
    ('accentLine', cloudyMocha.accentLine, const Color(0x6168BBEF)),
    ('onAccent', cloudyMocha.onAccent, const Color(0xFF191A24)),
    ('accent2', cloudyMocha.accent2, const Color(0xFFE88761)),
    ('success', cloudyMocha.success, const Color(0xFF7CD591)),
    ('warning', cloudyMocha.warning, const Color(0xFFE6C873)),
    ('danger', cloudyMocha.danger, const Color(0xFFEF7D88)),
    ('dangerText', cloudyMocha.dangerText, const Color(0xFFFF99A4)),
    ('onDanger', cloudyMocha.onDanger, const Color(0xFF231718)),
    ('backdrop', cloudyMocha.backdrop, const Color(0xA80B0C16)),
    ('litEdge', cloudyMocha.litEdge.top.color, const Color(0x16FFFFFF)),
    ('litEdge2', cloudyMocha.litEdge2.top.color, const Color(0x1AFFFFFF)),
    ('cardLine', cloudyMocha.cardLine.color, const Color(0xFF5A5C70)),
    ('brandRing', cloudyMocha.brandRing, const Color(0xFFE095C7)),
    ('glassBarTint', cloudyMocha.glassBarTint, const Color(0xE620222E)),
    ('glassTint', cloudyMocha.glassTint, const Color(0xC72B2D3A)),
    ('glassText2', cloudyMocha.glassText2, const Color(0xFFD0D3E8)),
    ('glassDim', cloudyMocha.glassDim, const Color(0xFFD0D3E8)),
    ('glassDanger', cloudyMocha.glassDanger, const Color(0xFFFFC5CF)),
    ('glassDangerText', cloudyMocha.glassDangerText, const Color(0xFFFFC8D2)),
    ('glassDisabled', cloudyMocha.glassDisabled, const Color(0xFFAAACC1)),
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
    // `--tint-ground: transparent`; `--icon-dim: 0.7`.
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
      Color(0xFF55A8DB),
      Color(0xFFE88761),
      Color(0xFFC6A7EB),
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
        color: Color(0xB803040D),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0xA803040D),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x9903040D),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -4,
      ),
    ]);
    expect(cloudyMocha.elev2, const [
      BoxShadow(
        color: Color(0xA803040D),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x9E03040D),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -2,
      ),
      BoxShadow(
        color: Color(0x9403040D),
        offset: Offset(0, 10),
        blurRadius: 18,
        spreadRadius: -8,
      ),
    ]);
    expect(cloudyMocha.elevFloat, const [
      BoxShadow(
        color: Color(0xB8020207),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0xAD020207),
        offset: Offset(0, 6),
        blurRadius: 12,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0xA8020207),
        offset: Offset(0, 14),
        blurRadius: 22,
        spreadRadius: -10,
      ),
    ]);
  });

  test('mocha cardLine is the 1px drawn hairline outside the box', () {
    expect(
      cloudyMocha.cardLine,
      const BoxShadow(color: Color(0xFF5A5C70), spreadRadius: 1),
    );
    expect(cloudyMocha.cardLine.offset, Offset.zero);
    expect(cloudyMocha.cardLine.blurRadius, 0);
  });

  final latte = <(String, Object, Object)>[
    ('well', cloudyLatte.well, const Color(0xFFE4E6EC)),
    ('bg', cloudyLatte.bg, const Color(0xFFEFF0F4)),
    ('surface1', cloudyLatte.surface1, const Color(0xFFFDFDFF)),
    ('surface2', cloudyLatte.surface2, const Color(0xFFE8E9EF)),
    ('surface3', cloudyLatte.surface3, const Color(0xFFDDDFE6)),
    ('line', cloudyLatte.line, const Color(0xFFD8DAE3)),
    ('lineSoft', cloudyLatte.lineSoft, const Color(0xFFE2E4EB)),
    ('text', cloudyLatte.text, const Color(0xFF2B2D38)),
    ('text2', cloudyLatte.text2, const Color(0xFF4A4C58)),
    ('text3', cloudyLatte.text3, const Color(0xFF60636E)),
    ('text4', cloudyLatte.text4, const Color(0xFF656771)),
    ('textPlaceholder', cloudyLatte.textPlaceholder, const Color(0xFF656771)),
    ('textDisabled', cloudyLatte.textDisabled, const Color(0xFF777A84)),
    ('skyPeak', cloudyLatte.skyPeak, const Color(0xFFF9FEFF)),
    ('skyMid', cloudyLatte.skyMid, const Color(0xFFF4F7FC)),
    ('bandAccent', cloudyLatte.bandAccent, const Color(0xFFD6EBFA)),
    ('accent', cloudyLatte.accent, const Color(0xFF007AB9)),
    ('accentHover', cloudyLatte.accentHover, const Color(0xFF0068A3)),
    ('accentPress', cloudyLatte.accentPress, const Color(0xFF00598E)),
    ('accentText', cloudyLatte.accentText, const Color(0xFF006BA4)),
    ('accentQuiet', cloudyLatte.accentQuiet, const Color(0x1F007AB9)),
    ('accentLine', cloudyLatte.accentLine, const Color(0x57007AB9)),
    ('onAccent', cloudyLatte.onAccent, const Color(0xFFFCFEFF)),
    ('accent2', cloudyLatte.accent2, const Color(0xFFAC430E)),
    ('success', cloudyLatte.success, const Color(0xFF00792F)),
    ('warning', cloudyLatte.warning, const Color(0xFF805E00)),
    ('danger', cloudyLatte.danger, const Color(0xFFBD1F44)),
    ('dangerText', cloudyLatte.dangerText, const Color(0xFFA80034)),
    ('onDanger', cloudyLatte.onDanger, const Color(0xFFFFFDFD)),
    ('backdrop', cloudyLatte.backdrop, const Color(0x52525561)),
    ('litEdge', cloudyLatte.litEdge.bottom.color, const Color(0x206C7184)),
    ('litEdge2', cloudyLatte.litEdge2.bottom.color, const Color(0x256C7184)),
    ('cardLine', cloudyLatte.cardLine.color, const Color(0xFFA1A4B2)),
    ('brandRing', cloudyLatte.brandRing, const Color(0xFFA54C8B)),
    ('glassBarTint', cloudyLatte.glassBarTint, const Color(0xEDEFF0F4)),
    ('glassTint', cloudyLatte.glassTint, const Color(0xC7FDFDFF)),
    ('glassText2', cloudyLatte.glassText2, const Color(0xFF4A4C58)),
    ('glassDim', cloudyLatte.glassDim, const Color(0xFF4F525D)),
    ('glassDanger', cloudyLatte.glassDanger, const Color(0xFFA70034)),
    ('glassDangerText', cloudyLatte.glassDangerText, const Color(0xFF9F002D)),
    // Chrome #6A6C77, the standard route #6A6C76.
    ('glassDisabled', cloudyLatte.glassDisabled, const Color(0xFF6A6C76)),
    ('glassEdge', cloudyLatte.glassEdge, const Color(0x1F505466)),
    (
      'glassSeries',
      cloudyLatte.glassSeries,
      const [Color(0xFF036B9A), Color(0xFFAC430E)],
    ),
    ('glassAccentText', cloudyLatte.glassAccentText, const Color(0xFF00558D)),
    ('glassAccent', cloudyLatte.glassAccent, const Color(0xFF0072B0)),
    // tokens.css light block `--glass-quiet-share: 12%`, `--glass-line-share:
    // 34%`; `--tint-ground` is the :root `transparent`; `--icon-dim: 0.90`.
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
      Color(0xFF036B9A),
      Color(0xFFAC430E),
      Color(0xFF8656B7),
      Color(0xFF087736), // Chrome paints #077736; see the file header.
    ]);
  });

  test('latte accentGlow', () {
    expect(
      cloudyLatte.accentGlow,
      const BoxShadow(color: Color(0x4D007AB9), blurRadius: 10),
    );
  });

  test('latte elevation coats', () {
    expect(cloudyLatte.elev1, const [
      BoxShadow(
        color: Color(0x426C7184),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x3B6C7184),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x366C7184),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -4,
      ),
    ]);
    expect(cloudyLatte.elev2, const [
      BoxShadow(
        color: Color(0x3D6C7184),
        offset: Offset(0, 1),
        blurRadius: 2,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x366C7184),
        offset: Offset(0, 4),
        blurRadius: 8,
        spreadRadius: -2,
      ),
      BoxShadow(
        color: Color(0x306C7184),
        offset: Offset(0, 10),
        blurRadius: 18,
        spreadRadius: -8,
      ),
    ]);
    expect(cloudyLatte.elevFloat, const [
      BoxShadow(
        color: Color(0x426C7184),
        offset: Offset(0, 2),
        blurRadius: 4,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Color(0x3B6C7184),
        offset: Offset(0, 6),
        blurRadius: 12,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0x366C7184),
        offset: Offset(0, 14),
        blurRadius: 22,
        spreadRadius: -10,
      ),
    ]);
  });

  test('latte cardLine is the 1px drawn hairline outside the box', () {
    expect(
      cloudyLatte.cardLine,
      const BoxShadow(color: Color(0xFFA1A4B2), spreadRadius: 1),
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

    // `node tools/contrast.mjs` on the painted hexes: #68BBEF on #2B2D3A
    // 6.46:1, #006BA4 on #EFF0F4 5.07:1. The cursor-v1.css comments read 6.48
    // and 5.06 off the unrounded oklch values.
    final dark = contrast(cloudyCursorDark.comet, cloudyMocha.surface1);
    final light = contrast(cloudyCursorLight.comet, cloudyLatte.bg);
    expect(dark, closeTo(6.46, 0.005));
    expect(light, closeTo(5.07, 0.005));
    expect(dark, greaterThanOrEqualTo(3));
    expect(light, greaterThanOrEqualTo(3));
  });

  test('the dark line-soft reads between rows on a card and on the page', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    // WCAG on the painted hexes, #353644 on #2B2D3A 1.145:1 and on #20222E
    // 1.326:1. The tokens.css comment reads 1.15 and 1.33 off the unrounded
    // oklch value.
    expect(
      contrast(cloudyMocha.lineSoft, cloudyMocha.surface1),
      closeTo(1.145, 0.001),
    );
    expect(
      contrast(cloudyMocha.lineSoft, cloudyMocha.bg),
      closeTo(1.326, 0.001),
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
    // -0.045em from the web components.css .page-title rule.
    expect(CloudyType.x4l.letterSpacing, -2.88);
    // `.page-title { font: 600 var(--t-9)/1 }`: a unit line height, so the
    // 64px step's line box is 64px, not 70.4.
    expect(CloudyType.x4l.height, 1);
  });

  test('statValue is the t-7 readout with -0.03em tracking', () {
    // components.css `.stat-value { font-size: var(--t-7); letter-spacing:
    // -0.03em; }`; the tile steps to --t-6 under 768px, so the token holds the
    // desktop size and its precomputed -0.03 x 34 = -1.02 tracking.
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
    // On the mocha bar's tone: Chrome 155 paints `color-mix(in srgb,
    // var(--accent) 24%, var(--bg))` #32465D, the declared channels mixed
    // (the painted hexes would give #31475C).
    expect(
      CloudyMix.tint(
        cloudyMocha.accent,
        0.24,
        cloudyMocha.bg,
        cloudyMocha,
      ).toARGB32(),
      0xFF32465D,
    );
  });

  test('a mix reads declared channels for a token, never for a near miss', () {
    // Light --accent itself: Chrome paints the 70/30 remix into text 0xFF006392
    // (tag_test). A colour a thousandth of a channel off it paints the same hex
    // but is no token, so it mixes as painted, by hand: 0.7 x (0.255, 122, 185)
    // + 0.3 x text's declared (42.68, 45.17, 56.06) = (12.98, 98.95, 146.32).
    expect(
      CloudyMix.tint(
        cloudyLatte.accent,
        0.7,
        cloudyLatte.text,
        cloudyLatte,
      ).toARGB32(),
      0xFF006392,
    );
    const near = Color.from(
      alpha: 1,
      red: 0.001,
      green: 122 / 255,
      blue: 185 / 255,
    );
    expect(near.toARGB32(), cloudyLatte.accent.toARGB32());
    expect(
      CloudyMix.tint(near, 0.7, cloudyLatte.text, cloudyLatte).toARGB32(),
      0xFF0D6392,
    );
  });

  test('a glass surface dims icons at the glass block value', () {
    // components.css glass block: `--icon-dim: 0.90;`.
    expect(CloudyIconDim.glass, 0.9);
  });

  test('the glass quiet fill and accent line mix opaque onto the ground', () {
    // Chrome's readback of the web expressions on the unclipped oklch values
    // (an independent source: oklab for the fill, sRGB for the line): mocha
    // quiet on the bar #2C3749, line on the bar #3C5C77; latte, the
    // out-of-gamut accent mixed before the clip: quiet on the bar #D5E2EE,
    // on the panel #E1EEF8, line on the bar #90C8E0, on the panel #99D1E7.
    final cases = <(String, Color, Color)>[
      (
        'mocha quiet bar',
        CloudyMix.glassQuiet(cloudyMocha, cloudyMocha.bg),
        const Color(0xFF2C3749),
      ),
      (
        'mocha quiet panel',
        CloudyMix.glassQuiet(cloudyMocha, cloudyMocha.surface1),
        const Color(0xFF364154),
      ),
      (
        'mocha line bar',
        CloudyMix.glassLine(cloudyMocha, cloudyMocha.bg),
        const Color(0xFF3C5C77),
      ),
      (
        'mocha line panel',
        CloudyMix.glassLine(cloudyMocha, cloudyMocha.surface1),
        const Color(0xFF42637F),
      ),
      (
        'latte quiet bar',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.bg),
        const Color(0xFFD5E2EE),
      ),
      (
        'latte quiet panel',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.surface1),
        const Color(0xFFE1EEF8),
      ),
      (
        'latte line bar',
        CloudyMix.glassLine(cloudyLatte, cloudyLatte.bg),
        const Color(0xFF90C8E0),
      ),
      (
        'latte line panel',
        CloudyMix.glassLine(cloudyLatte, cloudyLatte.surface1),
        const Color(0xFF99D1E7),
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

  test('the page column is the web --page-w', () {
    // tokens.css `--page-w: 1200px`.
    expect(CloudyLayout.pageW, 1200);
  });

  test('radius ladder is 12 / 20 / 24 / pill', () {
    // tokens.css `--r-1: 12px`, `--r-2: 20px`, `--r-dock: 24px`,
    // `--r-pill: 999px`.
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

  test('press spring matches the css linear() stops', () {
    const curve = CloudyMotion.pressSpring;
    expect(curve.transform(0), 0.0);
    expect(curve.transform(1), 1.0);
    // Three stops hand-copied from the css linear() list (an independent
    // source), plus one between-stop value hand-interpolated:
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
    final lines = File('lib/src/tokens.dart').readAsLinesSync();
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
      'light rosewater': '#DC8A78',
      'light flamingo': '#DD7878',
      'light pink': '#EA76CC',
      'light mauve': '#8839EF',
      'light red': '#D20E38',
      'light maroon': '#E64554',
      'light peach': '#FE6410',
      'light yellow': '#DF8E1E',
      'light green': '#42A029',
      'light teal': '#179299',
      'light sky': '#00A5E5',
      'light sapphire': '#209FB5',
      'light blue': '#1D66F5',
      'light lavender': '#7287FD',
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
