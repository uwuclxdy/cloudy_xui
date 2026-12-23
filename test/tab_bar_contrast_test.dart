// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tab bar's text on its grounds, both brightnesses, on the panel material
// it wears (`--surface-1`). A resting item reads `text-3` (`.tab-box`), a
// hovered one `text-2` on surface-2, the selected one the accent label on the
// opaque `--well` pill (the reference shots' dark pill; the label is
// `.tab.active .tab-badge`'s), a count chip `text-3` on surface-2, the
// selected item's chip its accent label straight on the pill, each on the
// capsule's opaque tone.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast_test.dart' show contrast;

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
  }
}
