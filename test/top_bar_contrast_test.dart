// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The top bar's text on its grounds, both brightnesses. Drawn on the page: the
// title, an icon, the meta line and a notice's words. The title on
// the fade under Apple's bar, composited over white and over black (the web's
// worst-case plates) to the 8-bit pixel a screen paints before its luminance
// is read.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast_test.dart' show contrast;

/// [tint] over [under] as the painted 8-bit pixel.
Color _painted(Color tint, Color under) =>
    Color(Color.alphaBlend(tint, under).toARGB32());

const _plates = {'white': Color(0xFFFFFFFF), 'black': Color(0xFF000000)};

void main() {
  for (final (name, p) in [('dark', cloudyMocha), ('light', cloudyLatte)]) {
    test('$name: what stands on the page clears 4.5:1', () {
      for (final ink in [p.text, p.text3, p.text4, p.warning]) {
        expect(contrast(ink, p.bg), greaterThanOrEqualTo(4.5));
      }
    });
  }

  // The title on the page-colour fade: the fade is the page colour solid
  // through the OS inset, clear at the bar's bottom edge, so at the title's row
  // (the bar's middle) it is the page colour at 0.5. Over matching content the
  // title holds; over the opposite plate it falls under the floor, the accepted
  // tradeoff: 2.74:1 dark over white, 4.40:1 light over black.
  test(
    'the title on the fade: the accepted exception over opposite content',
    () {
      double title(CloudyPalette p, Color under) =>
          contrast(p.text, _painted(p.bg.withValues(alpha: 0.5), under));
      expect(title(cloudyMocha, _plates['black']!), greaterThanOrEqualTo(4.5));
      expect(title(cloudyLatte, _plates['white']!), greaterThanOrEqualTo(4.5));
      expect(title(cloudyMocha, _plates['white']!), closeTo(2.74, 0.01));
      expect(title(cloudyLatte, _plates['black']!), closeTo(4.40, 0.01));
    },
  );
}
