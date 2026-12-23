// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins and contrast for the breadcrumb. The expected colours are
// written from the palette field and the web rule (components.css "----
// Breadcrumb ----": `.breadcrumb-item` text-3, `:hover` text, `.current` text
// with no hover, `.breadcrumb-sep` text-4), never by calling the code under
// test. A trail sits on the page or on a card, so each is measured on both.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/breadcrumb.dart';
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
    test('$name breadcrumb colours pin to the web rule', () {
      expect(
        cloudyBreadcrumbItemColor(p, current: false, hovered: false),
        p.text3,
        reason: 'rest',
      );
      expect(
        cloudyBreadcrumbItemColor(p, current: false, hovered: true),
        p.text,
        reason: 'hover',
      );
      expect(
        cloudyBreadcrumbItemColor(p, current: true, hovered: false),
        p.text,
        reason: 'current',
      );
    });

    test('$name breadcrumb text and separator clear 4.5:1 on page and '
        'card', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        for (final (state, color) in [
          ('rest', p.text3),
          ('hover', p.text),
          ('separator', p.text4),
        ]) {
          expect(
            contrast(color, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name $state on $groundName',
          );
        }
      }
    });
  }
}
