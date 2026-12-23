// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins for the toggle: track and knob for off / on / disabled, both
// brightnesses. The expected values are written from the palette field and the
// css rule (`.toggle`, `.toggle.on`, `.toggle:disabled`,
// `.toggle:disabled.on`), never by calling the code under test.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    final cases =
        <({String label, bool on, bool disabled, CloudyToggleColors expected})>[
          (
            label: 'off rest',
            on: false,
            disabled: false,
            expected: (track: p.surface3, knob: p.text),
          ),
          (
            label: 'on rest',
            on: true,
            disabled: false,
            expected: (track: p.accent, knob: p.text),
          ),
          (
            label: 'off disabled',
            on: false,
            disabled: true,
            expected: (track: p.surface2, knob: p.text4),
          ),
          (
            label: 'on disabled',
            on: true,
            disabled: true,
            expected: (track: p.accentQuiet, knob: p.text4),
          ),
        ];

    for (final c in cases) {
      test('$name ${c.label}', () {
        final actual = cloudyToggleColors(p, on: c.on, disabled: c.disabled);
        expect(actual.track, c.expected.track, reason: 'track');
        expect(actual.knob, c.expected.knob, reason: 'knob');
      });
    }
  }
}
