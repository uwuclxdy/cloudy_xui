// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins and contrast for the segmented control's three label states.
// The expected colours are written from the palette field and the web rule,
// never by calling the code under test; the contrast grounds are hand-derived
// from the web (rest on the well track, hover on the surface2 fill, selected
// on the surface1 ink pill).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/segmented.dart';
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
    test('$name segment colours pin to the web rule', () {
      expect(cloudySegmentColors(p, selected: false, hovered: false), (
        fill: Colors.transparent,
        label: p.text3,
      ), reason: 'rest');
      expect(cloudySegmentColors(p, selected: false, hovered: true), (
        fill: p.surface2,
        label: p.text2,
      ), reason: 'hover');
      expect(cloudySegmentColors(p, selected: true, hovered: false), (
        fill: Colors.transparent,
        label: p.text,
      ), reason: 'selected');
    });

    test('$name segment labels clear 4.5:1 on their ground', () {
      final cases =
          <({String label, bool selected, bool hovered, Color ground})>[
            (label: 'rest', selected: false, hovered: false, ground: p.well),
            (
              label: 'hover',
              selected: false,
              hovered: true,
              ground: p.surface2,
            ),
            (
              label: 'selected',
              selected: true,
              hovered: false,
              ground: p.surface1,
            ),
          ];
      for (final c in cases) {
        final colors = cloudySegmentColors(
          p,
          selected: c.selected,
          hovered: c.hovered,
        );
        expect(
          contrast(colors.label, c.ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name ${c.label}',
        );
      }
    });
  }
}
