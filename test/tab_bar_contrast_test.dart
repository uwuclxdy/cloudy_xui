// The tab bar's text on its grounds, both brightnesses, on the panel material
// it wears (`--surface-1`). A resting item reads `text-3` (`.tab-box`), a
// hovered one `text-2` on surface-2, the selected one the accent label on the
// opaque `--well` pill (her shots' dark pill; the label is
// `.tab.active .tab-badge`'s), a count chip `text-3` on surface-2, the
// selected item's chip its accent label straight on the pill. Tonal: each on
// the capsule's opaque tone. Glass: the tint composited over white and over
// black to the painted 8-bit pixel, the re-floored tiers; the pill is opaque
// either way.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast_test.dart' show contrast;

Color _painted(Color tint, Color under) =>
    Color(Color.alphaBlend(tint, under).toARGB32());

void _clears(Color fg, Color ground, String reason) =>
    expect(contrast(fg, ground), greaterThanOrEqualTo(4.5), reason: reason);

void main() {
  const material = CloudyGlassMaterial.panel;
  for (final (name, p) in [('dark', cloudyMocha), ('light', cloudyLatte)]) {
    test('$name tonal', () {
      _clears(p.text3, material.ground(p), 'rest');
      _clears(p.text2, p.surface2, 'hover');
      _clears(CloudyMix.accentLabel(p), p.well, 'selected and its chip');
      _clears(p.text3, p.surface2, 'chip');
    });

    test('$name glass over white and black', () {
      final g = cloudyGlassPalette(p, material.ground(p));
      expect(g.well.a, 1, reason: 'the pill is opaque');
      _clears(CloudyMix.accentLabel(g), g.well, 'selected and its chip');
      _clears(g.text2, g.surface2, 'hover');
      _clears(g.text3, g.surface2, 'chip');
      for (final under in const [Color(0xFFFFFFFF), Color(0xFF000000)]) {
        _clears(g.text3, _painted(material.tint(p), under), 'rest on $under');
      }
    });
  }
}
