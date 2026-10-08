// Colour pins and contrast for the nav rail's rows and dots. The expected
// colours are written from the palette field and the web rule (components.css
// "---- Sidebar nav ----": `.nav-item` text-3, `:hover` text-2 on surface-2,
// `.active` text on the accent-quiet band, which follows the hover in the file
// and keeps the band under the pointer; `.nav-dot` text-4, hover text-3,
// active accent), never by calling the code under test. The rail is a
// surface-1 column: every label is measured on its own fill over it, and the
// dot as a 3:1 graphic.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/nav_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    test('$name row and dot colours pin to the web rule', () {
      const clear = Color(0x00000000);
      expect(cloudyNavRowColors(p, active: false, hovered: false), (
        band: clear,
        label: p.text3,
      ), reason: 'rest');
      expect(cloudyNavRowColors(p, active: false, hovered: true), (
        band: p.surface2,
        label: p.text2,
      ), reason: 'hover');
      expect(cloudyNavRowColors(p, active: true, hovered: false), (
        band: p.accentQuiet,
        label: p.text,
      ), reason: 'active');
      expect(cloudyNavRowColors(p, active: true, hovered: true), (
        band: p.accentQuiet,
        label: p.text,
      ), reason: 'active under the pointer');
      expect(cloudyNavDotColor(p, active: false, hovered: false), p.text4);
      expect(cloudyNavDotColor(p, active: false, hovered: true), p.text3);
      expect(cloudyNavDotColor(p, active: true, hovered: false), p.accent);
      expect(cloudyNavDotColor(p, active: true, hovered: true), p.accent);
    });

    test('$name row labels clear 4.5:1 and dots 3:1 on the rail', () {
      for (final (state, active, hovered) in [
        ('rest', false, false),
        ('hover', false, true),
        ('active', true, false),
      ]) {
        final row = cloudyNavRowColors(p, active: active, hovered: hovered);
        final ground = Color.alphaBlend(row.band, p.surface1);
        expect(
          contrast(row.label, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name $state label',
        );
        expect(
          contrast(
            cloudyNavDotColor(p, active: active, hovered: hovered),
            ground,
          ),
          greaterThanOrEqualTo(3),
          reason: '$name $state dot',
        );
      }
    });
  }
}
