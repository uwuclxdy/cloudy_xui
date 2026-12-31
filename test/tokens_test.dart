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
// Every colour matches Chrome to the level except two one-level Skia
// color-management artifacts: accent-2 in both themes (Chrome paints
// oklch(0.855 0.086 48) as #FFBF9F and oklch(0.410 0.140 42) as #842500, the
// standard route yields blue 158.498 and green 36.497, #FFBF9E and #842400).
// The generator ships the standard route's value; the pins below carry a
// comment where they diverge.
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
    ('accentText', cloudyMocha.accentText, const Color(0xFF8DD8FF)),
    ('accentQuiet', cloudyMocha.accentQuiet, const Color(0xFF33415A)),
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
    ('brandRing', cloudyMocha.brandRing, const Color(0xFFCAD4ED)),
    ('glassBarTint', cloudyMocha.glassBarTint, const Color(0xB8090D19)),
    ('glassTint', cloudyMocha.glassTint, const Color(0xC7262D40)),
    ('glassText2', cloudyMocha.glassText2, const Color(0xFFCFD7EC)),
    ('glassDim', cloudyMocha.glassDim, const Color(0xFFCCD4E9)),
    ('glassDanger', cloudyMocha.glassDanger, const Color(0xFFFFC5CF)),
    ('glassDangerText', cloudyMocha.glassDangerText, const Color(0xFFFFC8D2)),
    ('glassDisabled', cloudyMocha.glassDisabled, const Color(0xFFA6AEC2)),
    (
      'glassSeries',
      cloudyMocha.glassSeries,
      const [Color(0xFF63B6E9), Color(0xFFF6946D)],
    ),
    ('glassAccentText', cloudyMocha.glassAccentText, const Color(0xFF88DFFF)),
    ('glassAccent', cloudyMocha.glassAccent, const Color(0xFF68BBEF)),
    // tokens.css `--glass-quiet-share: 16%`.
    ('glassQuietShare', cloudyMocha.glassQuietShare, 0.16),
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

  test('mocha elevFloat is the three coats under its lit edge', () {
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
    ('accentText', cloudyLatte.accentText, const Color(0xFF004495)),
    ('accentQuiet', cloudyLatte.accentQuiet, const Color(0xFFE1E9FA)),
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
    ('brandRing', cloudyLatte.brandRing, const Color(0xFF090D19)),
    ('glassBarTint', cloudyLatte.glassBarTint, const Color(0xD1FEFDF8)),
    ('glassTint', cloudyLatte.glassTint, const Color(0xC7FCFDFF)),
    ('glassText2', cloudyLatte.glassText2, const Color(0xFF363E52)),
    ('glassDim', cloudyLatte.glassDim, const Color(0xFF3A4256)),
    ('glassDanger', cloudyLatte.glassDanger, const Color(0xFF900020)),
    ('glassDangerText', cloudyLatte.glassDangerText, const Color(0xFF7F0018)),
    ('glassDisabled', cloudyLatte.glassDisabled, const Color(0xFF565B66)),
    (
      'glassSeries',
      cloudyLatte.glassSeries,
      const [Color(0xFF055F89), Color(0xFF9B3B08)],
    ),
    ('glassAccentText', cloudyLatte.glassAccentText, const Color(0xFF004495)),
    ('glassAccent', cloudyLatte.glassAccent, const Color(0xFF0059BF)),
    // tokens.css light block `--glass-quiet-share: 12%`.
    ('glassQuietShare', cloudyLatte.glassQuietShare, 0.12),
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

  test('latte elevFloat is the three coats under its lit edge', () {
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

  test('digits is mono 12 in a line of 18', () {
    expect(CloudyType.digits.fontSize, 12);
    expect(CloudyType.digits.height, 18 / 12);
    expect(CloudyType.digits.leadingDistribution, TextLeadingDistribution.even);
    expect(CloudyType.digits.fontFeatures, CloudyType.tnum);
    expect(CloudyType.digits.fontWeight, CloudyType.w400);
    expect(CloudyType.digits.letterSpacing, 0);
    expect(CloudyType.digits.fontFamily, CloudyType.monoFamily);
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

  test('the glass quiet fill mixes opaque onto the ground', () {
    // Chrome's paint of the web expression, `color-mix(in oklch, ...)` for
    // the fill, latte mixing the out-of-gamut accent before the clip.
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
        'latte quiet bar',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.bg),
        const Color(0xFFD4DDF2),
      ),
      (
        'latte quiet panel',
        CloudyMix.glassQuiet(cloudyLatte, cloudyLatte.surface1),
        const Color(0xFFE1E9FA),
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

  test('corners are 20 / 14 / 24 / pill', () {
    expect(CloudyRadii.block, 20);
    expect(CloudyRadii.nested, 14);
    expect(CloudyRadii.dock, 24);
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
}
