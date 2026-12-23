// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins and contrast for the underline tab's label and its count chip.
// The expected colours are written from the palette field and the web rule
// (components.css "---- Tabs (underline) ----": `.tab` text-4, `.tab:hover`
// text-2, `.tab.active` accent-text; `.tab-badge` surface-2 / text-3,
// `.tab.active .tab-badge` accent-quiet / accent-text, the light label the
// shared 70/30 remix), never by calling the
// code under test. A tab row sits on the page or on a card, so every label is
// measured on both; the chip's translucent quiet fill is composited onto each
// ground first.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/tabs.dart';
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
    test('$name tab label colours pin to the web rule', () {
      expect(
        cloudyTabLabel(p, selected: false, hovered: false),
        p.text4,
        reason: 'rest',
      );
      expect(
        cloudyTabLabel(p, selected: false, hovered: true),
        p.text2,
        reason: 'hover',
      );
      expect(
        cloudyTabLabel(p, selected: true, hovered: false),
        p.accentText,
        reason: 'selected',
      );
      // `.tab.active` comes after `.tab:hover` at the same specificity.
      expect(
        cloudyTabLabel(p, selected: true, hovered: true),
        p.accentText,
        reason: 'selected under the pointer',
      );
    });

    test('$name tab badge colours pin to the web rule', () {
      expect(cloudyTabBadgeColors(p, selected: false), (
        fill: p.surface2,
        label: p.text3,
      ));
      final selected = cloudyTabBadgeColors(p, selected: true);
      expect(selected.fill, p.accentQuiet);
      if (name == 'mocha') {
        expect(selected.label, p.accentText);
      } else {
        // `[data-theme="light"] .tab.active .tab-badge` takes the shared
        // remix, which Chrome paints 0xFF006392.
        const web = Color(0xFF006392);
        expect((selected.label.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
        expect((selected.label.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
        expect((selected.label.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
      }
    });

    test('$name tab labels clear 4.5:1 on page and card', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        for (final (state, selected, hovered) in [
          ('rest', false, false),
          ('hover', false, true),
          ('selected', true, false),
        ]) {
          expect(
            contrast(
              cloudyTabLabel(p, selected: selected, hovered: hovered),
              ground,
            ),
            greaterThanOrEqualTo(4.5),
            reason: '$name $state on $groundName',
          );
        }
      }
    });

    test('$name tab badge labels clear 4.5:1 on page and card', () {
      final short = <String>[];
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        for (final selected in [false, true]) {
          final chip = cloudyTabBadgeColors(p, selected: selected);
          final ratio = contrast(
            chip.label,
            Color.alphaBlend(chip.fill, ground),
          );
          if (ratio < 4.5) {
            short.add(
              'selected=$selected on $groundName ${ratio.toStringAsFixed(2)}',
            );
          }
        }
      }
      expect(short, <String>[], reason: name);
    });
  }
}
