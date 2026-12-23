// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins for every input state x brightness: border, halo, value and
// hint. The expected values are written from the palette field and the css
// alpha (color-mix semantics: `A p%` over transparent is
// `A.withValues(alpha: p/100)`), never by calling the code under test, so a
// drift in `cloudyInputColors` reds here.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    final cases =
        <
          ({
            String label,
            bool focused,
            bool hovered,
            bool invalid,
            bool disabled,
            CloudyInputColors expected,
          })
        >[
          (
            label: 'rest',
            focused: false,
            hovered: false,
            invalid: false,
            disabled: false,
            expected: (
              border: p.line,
              halo: null,
              value: p.text,
              hint: p.textPlaceholder,
            ),
          ),
          (
            label: 'hover',
            focused: false,
            hovered: true,
            invalid: false,
            disabled: false,
            expected: (
              border: p.surface3,
              halo: null,
              value: p.text,
              hint: p.textPlaceholder,
            ),
          ),
          (
            label: 'focus',
            focused: true,
            hovered: false,
            invalid: false,
            disabled: false,
            expected: (
              border: p.accent,
              halo: p.accentLine,
              value: p.text,
              hint: p.textPlaceholder,
            ),
          ),
          (
            label: 'invalid rest',
            focused: false,
            hovered: false,
            invalid: true,
            disabled: false,
            expected: (
              border: p.danger,
              halo: null,
              value: p.text,
              hint: p.textPlaceholder,
            ),
          ),
          (
            label: 'invalid focus',
            focused: true,
            hovered: false,
            invalid: true,
            disabled: false,
            expected: (
              border: p.danger,
              halo: p.danger.withValues(alpha: 0.30),
              value: p.text,
              hint: p.textPlaceholder,
            ),
          ),
          (
            label: 'disabled',
            focused: false,
            hovered: false,
            invalid: false,
            disabled: true,
            expected: (
              border: p.line,
              halo: null,
              value: p.textDisabled,
              hint: p.textDisabled,
            ),
          ),
        ];

    for (final c in cases) {
      test('$name ${c.label}', () {
        final actual = cloudyInputColors(
          p,
          focused: c.focused,
          hovered: c.hovered,
          invalid: c.invalid,
          disabled: c.disabled,
        );
        expect(actual.border, c.expected.border, reason: 'border');
        expect(actual.halo, c.expected.halo, reason: 'halo');
        expect(actual.value, c.expected.value, reason: 'value');
        expect(actual.hint, c.expected.hint, reason: 'hint');
      });
    }
  }
}
