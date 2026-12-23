// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins and contrast for the disclosure summary. The expected colours
// are written from the palette field and the web rule (components.css
// "---- Disclosure (native details/summary) ----": `.disclosure summary`
// text-2, `[open] > summary` text; the shared neutral hover, surface-2 under
// text), never by calling the code under test. A disclosure sits on the page
// or on a card; the hovered label sits on its own surface-2 fill.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/disclosure.dart';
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
    test('$name summary colours pin to the web rule', () {
      const clear = Color(0x00000000);
      expect(cloudyDisclosureSummaryColors(p, open: false, hovered: false), (
        fill: clear,
        label: p.text2,
      ), reason: 'rest');
      expect(cloudyDisclosureSummaryColors(p, open: true, hovered: false), (
        fill: clear,
        label: p.text,
      ), reason: 'open');
      expect(cloudyDisclosureSummaryColors(p, open: false, hovered: true), (
        fill: p.surface2,
        label: p.text,
      ), reason: 'hover');
      expect(cloudyDisclosureSummaryColors(p, open: true, hovered: true), (
        fill: p.surface2,
        label: p.text,
      ), reason: 'open under the pointer');
    });

    test('$name summary labels clear 4.5:1 on their ground', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        for (final (state, open, hovered) in [
          ('rest', false, false),
          ('open', true, false),
          ('hover', false, true),
        ]) {
          final c = cloudyDisclosureSummaryColors(
            p,
            open: open,
            hovered: hovered,
          );
          expect(
            contrast(c.label, Color.alphaBlend(c.fill, ground)),
            greaterThanOrEqualTo(4.5),
            reason: '$name $state on $groundName',
          );
        }
      }
    });
  }
}
