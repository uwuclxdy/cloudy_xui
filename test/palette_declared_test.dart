// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The palette's declared-channel carrier: what every CloudyMix mix reads a
// colour's web channels from. Expected channels are an independent python of
// CSS Color 4's oklch -> extended sRGB (unrounded, unclipped), never the
// package's conversion.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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
      // Light --accent, oklch(0.48 0.18 255): red -26.5 of 255, painted 0.
      _expectChannels(CloudyChannels.oklch(0.48, 0.18, 255), [
        -0.104083218,
        0.349686049,
        0.749470967,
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
      // The generated table holds 94 keys, both themes (88 colour tokens and
      // the six coats of the two elevFloat shadows); each palette's mixes
      // read all of them. Light --accent paints #0059BF, dark --accent,
      // oklch(0.76 0.11 238), paints #68BBEF: both palettes declare both.
      expect(cloudyMocha.declared, same(cloudyLatte.declared));
      expect(cloudyMocha.declared, hasLength(94));
      expect(cloudyLatte.accent.toARGB32(), 0xFF0059BF);
      expect(cloudyMocha.accent.toARGB32(), 0xFF68BBEF);
      _expectChannels(cloudyMocha.declared[0xFF0059BF]!, [
        -0.104083218,
        0.349686049,
        0.749470967,
      ]);
      _expectChannels(cloudyLatte.declared[0xFF68BBEF]!, [
        0.408868166,
        0.73339628,
        0.936266792,
      ]);
    });

    test("a const palette mixes the other theme's token off its channels", () {
      // Mocha --glass-danger-text (#FFC8D2) 83% into latte --text: Chrome
      // paints #FFA8B2 off its declared channels (red 1.265 of 1, clipped after
      // the mix); as painted it would be #D5A8B3.
      expect(cloudyMocha.glassDangerText.toARGB32(), 0xFFFFC8D2);
      expect(
        CloudyMix.tint(
          cloudyMocha.glassDangerText,
          0.83,
          cloudyLatte.text,
          cloudyLatte,
        ).toARGB32(),
        0xFFFFA8B2,
      );
    });

    test('a mix reads the channels the palette it is given declares', () {
      // Light --accent 70/30 into --text: Chrome paints #00428D off the
      // declared channels (tag_test). With nothing declared both mix as
      // painted, by hand: 0.7 x (0, 89, 191) + 0.3 x (9, 13, 25) =
      // (2.7, 66.2, 141.2) -> #03428D.
      const p = cloudyLatte;
      expect(CloudyMix.tint(p.accent, 0.7, p.text, p).toARGB32(), 0xFF00428D);
      expect(
        CloudyMix.tint(
          p.accent,
          0.7,
          p.text,
          p.copyWith(declared: const {}),
        ).toARGB32(),
        0xFF03428D,
      );
    });
  });

  test('the hue accent declares every opaque tier at its own oklch', () {
    // Neither hue steps a tier's lightness (each clears its floor at the web's
    // own), so each tier's oklch is the tone's at that hue.
    for (final (brightness, t, hue) in [
      (Brightness.dark, cloudyAccentDark, 240.0),
      (Brightness.light, cloudyAccentLight, 257.0),
    ]) {
      final p = buildCloudyTheme(
        brightness: brightness,
        hue: hue,
      ).extension<CloudyTokens>()!.palette;
      for (final (name, colour, l, c) in [
        ('accent', p.accent, t.accentL, t.accentC),
        ('accentHover', p.accentHover, t.hoverL, t.hoverC),
        ('accentText', p.accentText, t.textL, t.textC),
      ]) {
        expect(colour, cloudyOklchToColor(l, c, hue), reason: '$name steps');
        expect(
          p.declared[colour.toARGB32()],
          CloudyChannels.oklch(l, c, hue),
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
    // from the web's 0.40 to L 0.365 (hand-derived there).
    const t = cloudyAccentLight;
    final hue = cloudyColorHue(const Color(0xFF00BCD4));
    final p = buildCloudyTheme(
      brightness: Brightness.light,
      hue: hue,
    ).extension<CloudyTokens>()!.palette;
    expect(p.accentText, cloudyOklchToColor(0.365, t.textC, hue));
    expect(p.accentText, isNot(cloudyOklchToColor(t.textL, t.textC, hue)));
    final want = CloudyChannels.oklch(0.365, t.textC, hue);
    final got = p.declared[p.accentText.toARGB32()]!;
    // The tier steps by repeated 0.005 adds, so its L sits within float
    // noise of 0.365.
    _expectChannels(got, [want.r, want.g, want.b]);
  });
}
