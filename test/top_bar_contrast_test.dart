// The top bar's text on its grounds, both brightnesses. The slab: the title
// (`text`) and an icon control's glyph (`text-3`) on surface-1. Glass: a
// capsule's re-floored glyph (`--glass-dim`) and the title tier on the bar
// tint composited over white and over black (the web's worst-case plates),
// and the CTA's on-accent label on its sapphire glass (the accent at the bar's
// tint strength) over the same plates. Each translucent ground is composited
// to the 8-bit pixel a screen paints before its luminance is read.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast_test.dart' show contrast;

/// [tint] over [under] as the painted 8-bit pixel.
Color _painted(Color tint, Color under) =>
    Color(Color.alphaBlend(tint, under).toARGB32());

const _plates = {'white': Color(0xFFFFFFFF), 'black': Color(0xFF000000)};

void main() {
  for (final (name, p) in [('dark', cloudyMocha), ('light', cloudyLatte)]) {
    test('$name slab: title and glyph on surface-1 clear 4.5:1', () {
      expect(contrast(p.text, p.surface1), greaterThanOrEqualTo(4.5));
      expect(contrast(p.text3, p.surface1), greaterThanOrEqualTo(4.5));
    });

    test('$name glass capsule: every tier on the bar tint clears 4.5:1', () {
      final floored = cloudyGlassPalette(p, CloudyGlassMaterial.bar.ground(p));
      for (final MapEntry(key: plate, value: under) in _plates.entries) {
        final ground = _painted(p.glassBarTint, under);
        for (final (tier, colour) in [
          ('text', floored.text),
          ('text2', floored.text2),
          ('text3', floored.text3),
          ('text4', floored.text4),
        ]) {
          final ratio = contrast(colour, ground);
          if (name == 'light' && colour == p.glassDim && plate == 'black') {
            // The web token's own 4.4965:1 on the painted #DEDFE3, pinned and
            // reported in contrast_test.dart; it follows that pin.
            expect(ratio, closeTo(4.4965, 0.0005), reason: '$name $tier');
            continue;
          }
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '$name $tier over $plate',
          );
        }
      }
    });
  }

  // The title on the 1a fade (cloudy's pick "1a as shot", 2026-10-11): the
  // fade is the page colour solid through the OS inset, clear at the bar's
  // bottom edge, so at the title's row (the bar's middle) it is the page
  // colour at 0.5. Over matching content the title holds; over the opposite
  // plate it falls under the floor, the tradeoff she accepted: 2.32:1 dark
  // over white, 3.10:1 light over black here (the iOS 27 simulator's painted
  // pixels read 2.38:1 and 2.98:1).
  test(
    'the title on the fade: the accepted exception over opposite content',
    () {
      double title(CloudyPalette p, Color under) =>
          contrast(p.text, _painted(p.bg.withValues(alpha: 0.5), under));
      expect(title(cloudyMocha, _plates['black']!), greaterThanOrEqualTo(4.5));
      expect(title(cloudyLatte, _plates['white']!), greaterThanOrEqualTo(4.5));
      expect(title(cloudyMocha, _plates['white']!), closeTo(2.32, 0.01));
      expect(title(cloudyLatte, _plates['black']!), closeTo(3.10, 0.01));
    },
  );

  // Light over white the on-accent label reads 4.14:1 on the sapphire glass
  // (#FCFEFF on #007AB9 at 0.93 over white), under the floor: the ruling
  // holds the CTA's label to the content behind it, never a guarantee.
  test('the CTA label on its sapphire glass', () {
    double over(CloudyPalette p, Color under) => contrast(
      p.onAccent,
      _painted(
        CloudyMix.tint(p.accent, p.glassBarTint.a, const Color(0x00000000)),
        under,
      ),
    );
    expect(over(cloudyMocha, _plates['white']!), closeTo(8.87, 0.01));
    expect(over(cloudyMocha, _plates['black']!), closeTo(6.70, 0.01));
    expect(over(cloudyLatte, _plates['black']!), closeTo(5.25, 0.01));
    expect(over(cloudyLatte, _plates['white']!), closeTo(4.14, 0.01));
  });
}
