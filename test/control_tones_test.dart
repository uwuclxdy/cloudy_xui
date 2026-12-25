// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the drawn controls are made out by: ink on a ground, live and off, and
// the mark lying on that ink. A line or a mark takes 3:1, a word 4.5:1.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/contrast.dart';

void main() {
  for (final (name, p) in [('dark', cloudyMocha), ('light', cloudyLatte)]) {
    test('$name: every switch, box, dot, line and knob can be made out', () {
      for (final ground in [
        p.bg,
        p.surface1,
        p.surface2,
        p.warningQuiet,
        p.dangerQuiet,
      ]) {
        for (final (what, line) in [
          ('live', p.ink),
          ('off', p.textDisabled),
          ('an empty box', p.text4),
        ]) {
          expect(
            contrastRatio(line, ground),
            greaterThanOrEqualTo(3),
            reason: '$what on $ground',
          );
        }
      }
      expect(contrastRatio(p.onInk, p.ink), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.onInk, p.textDisabled), greaterThanOrEqualTo(3));
      expect(contrastRatio(p.text4, p.track), greaterThanOrEqualTo(4.5));
    });
  }
}
