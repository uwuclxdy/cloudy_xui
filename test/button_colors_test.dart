// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins for every variant x state x brightness: fill, border and label.
// The expected values are written from the palette field and the css alpha
// (color-mix semantics: `A p%` over transparent is `A.withValues(alpha: p/100)`)
// or Chrome's paint of the opaque `A 50% / B 50%` label, never by calling the
// code under test, so a drift in `cloudyButtonColors` reds here.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, p, brightness) in [
    ('mocha', cloudyMocha, Brightness.dark),
    ('latte', cloudyLatte, Brightness.light),
  ]) {
    // Light: Chrome 155's paint of `color-mix(in srgb, var(--accent) 50%,
    // var(--text) 50%)` (a screenshot pixel), the out-of-gamut accent's red
    // mixed before the clip.
    final primaryLabel = brightness == Brightness.dark
        ? p.accentText
        : const Color(0xFF025478);

    final cases =
        <
          ({
            String label,
            CloudyButtonAppearance appearance,
            bool hovered,
            bool pressed,
            bool disabled,
            CloudyButtonColors expected,
          })
        >[
          // primary: outlined, accent-quiet fill, accent-line border, the dark
          // accent-text label or the light 50/50 mix; hover/press tint the fill.
          (
            label: 'primary rest',
            appearance: CloudyButtonAppearance.primary,
            hovered: false,
            pressed: false,
            disabled: false,
            expected: (
              fill: p.accentQuiet,
              label: primaryLabel,
              border: p.accentLine,
            ),
          ),
          (
            label: 'primary hover',
            appearance: CloudyButtonAppearance.primary,
            hovered: true,
            pressed: false,
            disabled: false,
            expected: (
              fill: p.accent.withValues(alpha: 0.24),
              label: primaryLabel,
              border: p.accent.withValues(alpha: 0.60),
            ),
          ),
          (
            label: 'primary pressed',
            appearance: CloudyButtonAppearance.primary,
            hovered: true,
            pressed: true,
            disabled: false,
            expected: (
              fill: p.accent.withValues(alpha: 0.27),
              label: primaryLabel,
              border: p.accent.withValues(alpha: 0.60),
            ),
          ),
          (
            label: 'primary disabled',
            appearance: CloudyButtonAppearance.primary,
            hovered: false,
            pressed: false,
            disabled: true,
            expected: (
              fill: p.surface2,
              label: p.textDisabled,
              border: p.surface3,
            ),
          ),
          // fill: the one filled CTA; the fill and border read accent/accentHover/
          // accentPress, the label is always onAccent.
          (
            label: 'fill rest',
            appearance: CloudyButtonAppearance.fill,
            hovered: false,
            pressed: false,
            disabled: false,
            expected: (fill: p.accent, label: p.onAccent, border: p.accent),
          ),
          (
            label: 'fill hover',
            appearance: CloudyButtonAppearance.fill,
            hovered: true,
            pressed: false,
            disabled: false,
            expected: (
              fill: p.accentHover,
              label: p.onAccent,
              border: p.accentHover,
            ),
          ),
          (
            label: 'fill pressed',
            appearance: CloudyButtonAppearance.fill,
            hovered: true,
            pressed: true,
            disabled: false,
            expected: (
              fill: p.accentPress,
              label: p.onAccent,
              border: p.accentPress,
            ),
          ),
          (
            label: 'fill disabled',
            appearance: CloudyButtonAppearance.fill,
            hovered: false,
            pressed: false,
            disabled: true,
            expected: (
              fill: p.surface2,
              label: p.textDisabled,
              border: p.surface2,
            ),
          ),
          // secondary: transparent, text2, surface3 edge; hover to surface2/text,
          // press to surface3 (label follows hover, the web's :active only sets
          // the background).
          (
            label: 'secondary rest',
            appearance: CloudyButtonAppearance.secondary,
            hovered: false,
            pressed: false,
            disabled: false,
            expected: (
              fill: Colors.transparent,
              label: p.text2,
              border: p.surface3,
            ),
          ),
          (
            label: 'secondary hover',
            appearance: CloudyButtonAppearance.secondary,
            hovered: true,
            pressed: false,
            disabled: false,
            expected: (fill: p.surface2, label: p.text, border: p.surface3),
          ),
          (
            label: 'secondary pressed while hovered',
            appearance: CloudyButtonAppearance.secondary,
            hovered: true,
            pressed: true,
            disabled: false,
            expected: (fill: p.surface3, label: p.text, border: p.surface3),
          ),
          (
            label: 'secondary pressed not hovered',
            appearance: CloudyButtonAppearance.secondary,
            hovered: false,
            pressed: true,
            disabled: false,
            expected: (fill: p.surface3, label: p.text2, border: p.surface3),
          ),
          (
            label: 'secondary disabled',
            appearance: CloudyButtonAppearance.secondary,
            hovered: false,
            pressed: false,
            disabled: true,
            expected: (
              fill: Colors.transparent,
              label: p.textDisabled,
              border: p.line,
            ),
          ),
          // danger: transparent, danger label, danger 40% border; hover
          // 16% fill + 60% border, press 24% fill (border follows hover); the
          // hover and press label steps to dangerText.
          (
            label: 'danger rest',
            appearance: CloudyButtonAppearance.danger,
            hovered: false,
            pressed: false,
            disabled: false,
            expected: (
              fill: Colors.transparent,
              label: p.danger,
              border: p.danger.withValues(alpha: 0.40),
            ),
          ),
          (
            label: 'danger hover',
            appearance: CloudyButtonAppearance.danger,
            hovered: true,
            pressed: false,
            disabled: false,
            expected: (
              fill: p.danger.withValues(alpha: 0.16),
              label: p.dangerText,
              border: p.danger.withValues(alpha: 0.60),
            ),
          ),
          (
            label: 'danger pressed while hovered',
            appearance: CloudyButtonAppearance.danger,
            hovered: true,
            pressed: true,
            disabled: false,
            expected: (
              fill: p.danger.withValues(alpha: 0.24),
              label: p.dangerText,
              border: p.danger.withValues(alpha: 0.60),
            ),
          ),
          (
            label: 'danger pressed not hovered',
            appearance: CloudyButtonAppearance.danger,
            hovered: false,
            pressed: true,
            disabled: false,
            expected: (
              fill: p.danger.withValues(alpha: 0.24),
              label: p.dangerText,
              border: p.danger.withValues(alpha: 0.40),
            ),
          ),
          (
            label: 'danger disabled',
            appearance: CloudyButtonAppearance.danger,
            hovered: false,
            pressed: false,
            disabled: true,
            expected: (
              fill: Colors.transparent,
              label: p.textDisabled,
              border: p.line,
            ),
          ),
          // icon: transparent, text3, line edge; hover surface2/text/surface3; no
          // :active rule, so a press keeps hover (if hovered) else rest.
          (
            label: 'icon rest',
            appearance: CloudyButtonAppearance.icon,
            hovered: false,
            pressed: false,
            disabled: false,
            expected: (
              fill: Colors.transparent,
              label: p.text3,
              border: p.line,
            ),
          ),
          (
            label: 'icon hover',
            appearance: CloudyButtonAppearance.icon,
            hovered: true,
            pressed: false,
            disabled: false,
            expected: (fill: p.surface2, label: p.text, border: p.surface3),
          ),
          (
            label: 'icon pressed while hovered',
            appearance: CloudyButtonAppearance.icon,
            hovered: true,
            pressed: true,
            disabled: false,
            expected: (fill: p.surface2, label: p.text, border: p.surface3),
          ),
          (
            label: 'icon pressed not hovered',
            appearance: CloudyButtonAppearance.icon,
            hovered: false,
            pressed: true,
            disabled: false,
            expected: (
              fill: Colors.transparent,
              label: p.text3,
              border: p.line,
            ),
          ),
          (
            label: 'icon disabled',
            appearance: CloudyButtonAppearance.icon,
            hovered: false,
            pressed: false,
            disabled: true,
            expected: (
              fill: Colors.transparent,
              label: p.textDisabled,
              border: p.line,
            ),
          ),
        ];

    for (final c in cases) {
      test('$name ${c.label}', () {
        final actual = cloudyButtonColors(
          p,
          c.appearance,
          brightness: brightness,
          hovered: c.hovered,
          pressed: c.pressed,
          disabled: c.disabled,
        );
        expect(actual.fill, c.expected.fill, reason: 'fill');
        expect(
          Color(actual.label.toARGB32()),
          Color(c.expected.label.toARGB32()),
          reason: 'label, painted',
        );
        expect(actual.border, c.expected.border, reason: 'border');
      });
    }
  }
}
