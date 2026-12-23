// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The palette's declared-channel carrier: what every CloudyMix mix reads a
// colour's web channels from. Expected channels are an independent python of
// CSS Color 4's oklch -> extended sRGB (unrounded, unclipped), never the
// package's conversion.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _expectChannels(CloudyChannels actual, List<double> expected) {
  expect(actual.r, closeTo(expected[0], 1e-6), reason: 'red');
  expect(actual.g, closeTo(expected[1], 1e-6), reason: 'green');
  expect(actual.b, closeTo(expected[2], 1e-6), reason: 'blue');
}

void main() {
  group('CloudyChannels.oklch', () {
    test('keeps an out-of-gamut channel unclipped', () {
      // Light --accent, oklch(0.55 0.14 238): red -39.6 of 255, painted 0.
      _expectChannels(CloudyChannels.oklch(0.55, 0.14, 238), [
        -0.155344578,
        0.479738004,
        0.724346943,
      ]);
    });

    test('converts an in-gamut colour unrounded', () {
      _expectChannels(CloudyChannels.oklch(0.76, 0.11, 240), [
        0.419878919,
        0.730368203,
        0.940749521,
      ]);
    });
  });

  group('CloudyPalette.declared', () {
    const one = CloudyChannels(0.1, 0.2, 0.3);
    const two = CloudyChannels(0.4, 0.5, 0.6);
    const three = CloudyChannels(0.7, 0.8, 0.9);

    test('== and hashCode follow declared alone', () {
      final a = cloudyMocha.copyWith(declared: {1: one});
      final same = cloudyMocha.copyWith(declared: {1: one});
      final other = cloudyMocha.copyWith(declared: {1: two});
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(other));
      expect(a.hashCode, isNot(other.hashCode));
      expect(a, isNot(cloudyMocha.copyWith(declared: const {})));
    });

    test('copyWith replaces declared, or keeps it when unnamed', () {
      expect(cloudyMocha.copyWith(declared: {1: one}).declared, {1: one});
      expect(
        cloudyMocha.copyWith(accent: const Color(0xFF000000)).declared,
        same(cloudyMocha.declared),
      );
    });

    test('lerp merges both maps, b winning a shared key', () {
      final a = cloudyMocha.copyWith(declared: {1: one, 2: one});
      final b = cloudyMocha.copyWith(declared: {2: two, 3: three});
      for (final t in [0.0, 0.5, 1.0]) {
        expect(CloudyPalette.lerp(a, b, t).declared, {
          1: one,
          2: two,
          3: three,
        }, reason: 't $t');
      }
    });

    test('both const palettes carry one table of every web token', () {
      // The generated table holds 173 keys, both themes; each palette's
      // mixes read all of them. Light --accent paints #007AB9, dark --accent,
      // oklch(0.76 0.11 238), paints #68BBEF: both palettes declare both.
      expect(cloudyMocha.declared, same(cloudyLatte.declared));
      expect(cloudyMocha.declared, hasLength(173));
      expect(cloudyLatte.accent.toARGB32(), 0xFF007AB9);
      expect(cloudyMocha.accent.toARGB32(), 0xFF68BBEF);
      _expectChannels(cloudyMocha.declared[0xFF007AB9]!, [
        -0.155344578,
        0.479738004,
        0.724346943,
      ]);
      _expectChannels(cloudyLatte.declared[0xFF68BBEF]!, [
        0.408868166,
        0.73339628,
        0.936266792,
      ]);
    });

    test("a const palette mixes the other theme's token off its channels", () {
      // Mocha --glass-danger-text (#FFC8D2) 83% into latte --text: Chrome
      // 156.0.8078.79 paints #FFAEB8 off its declared channels (red 1.265 of
      // 1, clipped after the mix); as painted it would be #DBAEB8.
      expect(cloudyMocha.glassDangerText.toARGB32(), 0xFFFFC8D2);
      expect(
        CloudyMix.tint(
          cloudyMocha.glassDangerText,
          0.83,
          cloudyLatte.text,
          cloudyLatte,
        ).toARGB32(),
        0xFFFFAEB8,
      );
    });

    test('a mix reads the channels the palette it is given declares', () {
      // Light --accent 70/30 into --text: Chrome paints #006392 off the
      // declared channels (tag_test). With nothing declared both mix as
      // painted, by hand: 0.7 x (0, 122, 185) + 0.3 x (43, 45, 56) =
      // (12.9, 98.9, 146.3) -> #0D6392.
      const p = cloudyLatte;
      expect(CloudyMix.tint(p.accent, 0.7, p.text, p).toARGB32(), 0xFF006392);
      expect(
        CloudyMix.tint(
          p.accent,
          0.7,
          p.text,
          p.copyWith(declared: const {}),
        ).toARGB32(),
        0xFF0D6392,
      );
    });
  });

  test('the hue accent declares every opaque tier at its own oklch', () {
    // Hue 240 steps no tier's lightness (each clears its floor at the web's
    // own), so each tier's oklch is the tone's at 240.
    for (final (brightness, t) in [
      (Brightness.dark, cloudyAccentDark),
      (Brightness.light, cloudyAccentLight),
    ]) {
      final p = buildCloudyTheme(
        brightness: brightness,
        hue: 240,
      ).extension<CloudyTokens>()!.palette;
      for (final (name, colour, l, c) in [
        ('accent', p.accent, t.accentL, t.accentC),
        ('accentHover', p.accentHover, t.hoverL, t.hoverC),
        ('accentPress', p.accentPress, t.pressL, t.pressC),
        ('accentText', p.accentText, t.textL, t.textC),
      ]) {
        expect(colour, cloudyOklchToColor(l, c, 240), reason: '$name steps');
        expect(
          p.declared[colour.toARGB32()],
          CloudyChannels.oklch(l, c, 240),
          reason: '${brightness.name} $name',
        );
      }
      // The base theme's tokens ride along.
      final base = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
      expect(
        p.declared[base.text.toARGB32()],
        base.declared[base.text.toARGB32()],
      );
    }
  });

  test('a stepped tier declares the lightness it stepped to', () {
    // theme_test's cyan case: light accentText at the hue of #00BCD4 steps
    // from the web's 0.50 to L 0.485 (contrast.mjs, hand-derived there).
    const t = cloudyAccentLight;
    final hue = cloudyColorHue(const Color(0xFF00BCD4));
    final p = buildCloudyTheme(
      brightness: Brightness.light,
      hue: hue,
    ).extension<CloudyTokens>()!.palette;
    expect(p.accentText, cloudyOklchToColor(0.485, t.textC, hue));
    expect(p.accentText, isNot(cloudyOklchToColor(t.textL, t.textC, hue)));
    final want = CloudyChannels.oklch(0.485, t.textC, hue);
    final got = p.declared[p.accentText.toARGB32()]!;
    // The tier steps by repeated 0.005 adds, so its L sits within float
    // noise of 0.485.
    _expectChannels(got, [want.r, want.g, want.b]);
  });
}
