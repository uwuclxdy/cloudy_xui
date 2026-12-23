// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins for every trigger state x brightness: fill, edge, seam, halo,
// value, caret and radius. Written from the palette field and the css alpha
// (the invalid halo is `color-mix(in srgb, danger 30%, transparent)` =
// `danger` at 30 percent), never by calling the code under test.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/select.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    const openRadius = BorderRadius.vertical(
      top: Radius.circular(CloudyRadii.r1),
    );
    final cases =
        <
          ({
            String label,
            bool expanded,
            bool focused,
            bool hovered,
            bool invalid,
            bool disabled,
            CloudySelectTriggerColors expected,
          })
        >[
          (
            label: 'rest',
            expanded: false,
            focused: false,
            hovered: false,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.line,
              seam: p.line,
              halo: null,
              value: p.text,
              caret: p.text4,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'hover',
            expanded: false,
            focused: false,
            hovered: true,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.surface3,
              seam: p.surface3,
              halo: null,
              value: p.text,
              caret: p.text3,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'focus',
            expanded: false,
            focused: true,
            hovered: false,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.accent,
              seam: p.accent,
              halo: p.accentLine,
              value: p.text,
              caret: p.text4,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'invalid rest',
            expanded: false,
            focused: false,
            hovered: false,
            invalid: true,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.danger,
              seam: p.danger,
              halo: null,
              value: p.text,
              caret: p.text4,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'invalid focus',
            expanded: false,
            focused: true,
            hovered: false,
            invalid: true,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.danger,
              seam: p.danger,
              halo: p.danger.withValues(alpha: 0.30),
              value: p.text,
              caret: p.text4,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'focus hover',
            expanded: false,
            focused: true,
            hovered: true,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.accent,
              seam: p.accent,
              halo: p.accentLine,
              value: p.text,
              caret: p.text3,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'invalid hover',
            expanded: false,
            focused: false,
            hovered: true,
            invalid: true,
            disabled: false,
            expected: (
              fill: p.well,
              edge: p.danger,
              seam: p.danger,
              halo: null,
              value: p.text,
              caret: p.text3,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'disabled',
            expanded: false,
            focused: false,
            hovered: false,
            invalid: false,
            disabled: true,
            expected: (
              fill: p.well,
              edge: p.line,
              seam: p.line,
              halo: null,
              value: p.textDisabled,
              caret: p.textDisabled,
              radius: CloudyRadii.all,
            ),
          ),
          (
            label: 'open',
            expanded: true,
            focused: true,
            hovered: false,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.surface1,
              edge: p.accent,
              seam: p.line,
              halo: null,
              value: p.text,
              caret: p.text4,
              radius: openRadius,
            ),
          ),
          (
            label: 'open invalid',
            expanded: true,
            focused: true,
            hovered: false,
            invalid: true,
            disabled: false,
            expected: (
              fill: p.surface1,
              edge: p.danger,
              seam: p.line,
              halo: null,
              value: p.text,
              caret: p.text4,
              radius: openRadius,
            ),
          ),
          (
            label: 'open hover',
            expanded: true,
            focused: true,
            hovered: true,
            invalid: false,
            disabled: false,
            expected: (
              fill: p.surface1,
              edge: p.accent,
              seam: p.line,
              halo: null,
              value: p.text,
              caret: p.text3,
              radius: openRadius,
            ),
          ),
        ];

    for (final c in cases) {
      test('$name ${c.label}', () {
        final actual = cloudySelectTriggerColors(
          p,
          expanded: c.expanded,
          focused: c.focused,
          hovered: c.hovered,
          invalid: c.invalid,
          disabled: c.disabled,
        );
        expect(actual.fill, c.expected.fill, reason: 'fill');
        expect(actual.edge, c.expected.edge, reason: 'edge');
        expect(actual.seam, c.expected.seam, reason: 'seam');
        expect(actual.halo, c.expected.halo, reason: 'halo');
        expect(actual.value, c.expected.value, reason: 'value');
        expect(actual.caret, c.expected.caret, reason: 'caret');
        expect(actual.radius, c.expected.radius, reason: 'radius');
      });
    }
  }
}
