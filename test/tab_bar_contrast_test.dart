// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tab bar's text on its grounds, both brightnesses: a word at rest on the
// block, the open one on its tile, and the number of a tab with something
// waiting in it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast_test.dart' show contrast;

void _clears(Color fg, Color ground, String reason) =>
    expect(contrast(fg, ground), greaterThanOrEqualTo(4.5), reason: reason);

void main() {
  for (final (name, p) in [('dark', cloudyMocha), ('light', cloudyLatte)]) {
    test(name, () {
      _clears(p.text4, p.surface1, 'rest');
      _clears(p.text4, p.surface2, 'rest, the light over it');
      _clears(CloudyMix.accentLabel(p), p.surface2, 'open');
      _clears(CloudyMix.accentLabel(p), p.surface3, 'open, pressed');
      _clears(p.warning, p.warningQuiet, 'number');
    });
  }
}
