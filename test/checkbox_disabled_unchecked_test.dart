// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An unchecked disabled box paints its live box (the `well` fill and `line`
// edge) at half opacity over whatever ground it sits on, both brightnesses,
// its label staying `textDisabled` at full strength; a checked or
// indeterminate disabled box keeps its quiet `accentQuiet` fill and `text4`
// mark, an enabled box is untouched, and the enabled-to-disabled flip runs on
// the box's own tint clock. Read as painted pixels: the disabled render is
// held to the enabled one composited at 50% over the ground, so both the fill
// and the 1px edge are measured.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

final Finder _box = find.byKey(const ValueKey('cloudyCheckboxBox'));

void _noop(bool value) {}

Widget _app(Brightness brightness, Color ground, Widget child) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness)
      .copyWith(platform: TargetPlatform.macOS),
  home: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: _boundary,
      child: ColoredBox(
        color: ground,
        child: Padding(padding: const EdgeInsets.all(8), child: child),
      ),
    ),
  ),
);

Widget _boxed({
  required bool? value,
  required bool enabled,
  CloudyCheckboxVariant variant = CloudyCheckboxVariant.checkbox,
  String? label,
}) => CloudyCheckbox(
  value: value,
  onChanged: enabled ? _noop : null,
  variant: variant,
  label: label,
  semanticLabel: label == null ? 'Select all' : null,
);

/// The painted RGBA of the scene, which sits at the view's origin.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, Offset at) {
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The sRGB channel distance between two colours, 0..255.
int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce((m, v) => v > m ? v : m);
}

/// Every pixel of [box] in [bytes] painted from the live box in [liveBytes]
/// composited at half over [ground], as the disabled box paints it. The veil's
/// own layer can round a partially covered edge pixel a level apart from the
/// straight blend, so two levels are allowed; the fill and edge pins above
/// hold the paint itself to one.
List<String> _halfOfLive(
  ByteData liveBytes,
  int liveWidth,
  ByteData bytes,
  int width,
  Rect box,
  Color ground,
) {
  final mismatches = <String>[];
  for (var x = box.left.floor(); x < box.right.ceil(); x++) {
    for (var y = box.top.floor(); y < box.bottom.ceil(); y++) {
      final live = _at(
        liveBytes,
        liveWidth,
        Offset(x.toDouble(), y.toDouble()),
      );
      final want = Color.alphaBlend(live.withValues(alpha: 0.5), ground);
      final got = _at(bytes, width, Offset(x.toDouble(), y.toDouble()));
      if (_distance(got, want) > 2) {
        mismatches.add('($x, $y): $got, want $want');
      }
    }
  }
  return mismatches;
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    final grounds = <(String, Color)>[
      ('page', p.bg),
      ('card', p.surface1),
      // A table header: dark paints it on well, light on surface2.
      ('table header', brightness == Brightness.dark ? p.well : p.surface2),
    ];
    for (final (groundName, ground) in grounds) {
      for (final variant in CloudyCheckboxVariant.values) {
        testWidgets(
          'a disabled unchecked ${variant.name} paints its live box at half '
          'opacity on the $groundName, ${brightness.name}',
          (tester) async {
            await tester.pumpWidget(
              _app(
                brightness,
                ground,
                _boxed(value: false, enabled: true, variant: variant),
              ),
            );
            await tester.pumpAndSettle();
            final box = tester.getRect(_box);
            final (liveBytes, liveWidth) = await _pixels(tester);
            // The live box: well fill and line edge.
            expect(
              _distance(_at(liveBytes, liveWidth, box.center), p.well),
              lessThanOrEqualTo(1),
              reason: 'the enabled fill',
            );
            if (variant == CloudyCheckboxVariant.checkbox) {
              expect(
                _distance(
                  _at(
                    liveBytes,
                    liveWidth,
                    Offset(box.center.dx, box.top + 0.5),
                  ),
                  p.line,
                ),
                lessThanOrEqualTo(1),
                reason: 'the enabled 1px edge',
              );
            }

            await tester.pumpWidget(
              _app(
                brightness,
                ground,
                _boxed(value: false, enabled: false, variant: variant),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.getRect(_box), box, reason: 'the same box');
            final (bytes, width) = await _pixels(tester);
            expect(
              _distance(
                _at(bytes, width, box.center),
                Color.alphaBlend(p.well.withValues(alpha: 0.5), ground),
              ),
              lessThanOrEqualTo(1),
              reason: 'the fill at half opacity over the ground',
            );
            if (variant == CloudyCheckboxVariant.checkbox) {
              expect(
                _distance(
                  _at(bytes, width, Offset(box.center.dx, box.top + 0.5)),
                  Color.alphaBlend(p.line.withValues(alpha: 0.5), ground),
                ),
                lessThanOrEqualTo(1),
                reason: 'the 1px edge at half opacity over the ground',
              );
            }
            // A radio's circular edge is anti-aliased even at the top centre,
            // so the whole box is compared instead, edge pixels included.
            expect(
              _halfOfLive(liveBytes, liveWidth, bytes, width, box, ground),
              isEmpty,
              reason:
                  'the disabled box is the live one at 50% over $groundName',
            );
          },
        );
      }
    }

    for (final variant in CloudyCheckboxVariant.values) {
      testWidgets(
        'a disabled unchecked ${variant.name} label keeps textDisabled at '
        'full strength, ${brightness.name}',
        (tester) async {
          final ground = p.bg;
          await tester.pumpWidget(
            _app(
              brightness,
              ground,
              _boxed(
                value: false,
                enabled: false,
                variant: variant,
                label: 'Select all',
              ),
            ),
          );
          await tester.pumpAndSettle();
          final label = tester.getRect(find.text('Select all'));
          final (bytes, width) = await _pixels(tester);
          // A veiled label tops out at its half blend; a full-strength pixel
          // can only come from a label painted whole.
          var full = 0;
          for (var x = label.left.floor(); x < label.right.ceil(); x++) {
            for (var y = label.top.floor(); y < label.bottom.ceil(); y++) {
              final pixel = _at(
                bytes,
                width,
                Offset(x.toDouble(), y.toDouble()),
              );
              if (_distance(pixel, p.textDisabled) <= 1) full++;
            }
          }
          expect(full, greaterThan(0), reason: 'a full-strength label pixel');
          expect(
            tester.widget<Text>(find.text('Select all')).style!.color,
            p.textDisabled,
          );
        },
      );
    }

    for (final (name, value, variant) in [
      ('checked checkbox', true, CloudyCheckboxVariant.checkbox),
      ('indeterminate checkbox', null, CloudyCheckboxVariant.checkbox),
      ('checked radio', true, CloudyCheckboxVariant.radio),
    ]) {
      testWidgets('a disabled $name keeps its quiet look, ${brightness.name}', (
        tester,
      ) async {
        final ground = p.bg;
        await tester.pumpWidget(
          _app(
            brightness,
            ground,
            _boxed(value: value, enabled: false, variant: variant),
          ),
        );
        await tester.pumpAndSettle();
        final box = tester.getRect(_box);
        final (bytes, width) = await _pixels(tester);
        expect(
          _distance(_at(bytes, width, box.center), p.text4),
          lessThanOrEqualTo(1),
          reason: 'the quiet mark',
        );
        if (variant == CloudyCheckboxVariant.checkbox) {
          // Inside the 6px corner's 5px inner arc by half a pixel or more.
          final fill = _at(bytes, width, Offset(box.left + 3, box.top + 3));
          expect(
            _distance(fill, Color.alphaBlend(p.accentQuiet, ground)),
            lessThanOrEqualTo(1),
            reason: 'the quiet fill, undimmed',
          );
        }
      });
    }

    testWidgets('an enabled-to-disabled flip fades the box on the tint clock, '
        '${brightness.name}', (tester) async {
      final ground = p.bg;
      Widget app({required bool enabled}) =>
          _app(brightness, ground, _boxed(value: false, enabled: enabled));
      await tester.pumpWidget(app(enabled: true));
      await tester.pumpAndSettle();
      final box = tester.getRect(_box);
      final clock = tester.widget<AnimatedContainer>(_box);
      await tester.pumpWidget(app(enabled: false));
      final veil = tester.widget<AnimatedOpacity>(
        find
            .ancestor(of: _box, matching: find.byType(AnimatedOpacityPreserved))
            .first,
      );
      // The veil rides the box's own tint clock.
      expect(veil.duration, clock.duration);
      expect(veil.curve, clock.curve);
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: _box, matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, 1.0, reason: 'the flip starts from live');

      await tester.pump(CloudyMotion.tint ~/ 2);
      final opacity = 1 - 0.5 * CloudyMotion.standard.transform(0.5);
      final mid = tester.widget<FadeTransition>(
        find.ancestor(of: _box, matching: find.byType(FadeTransition)).first,
      );
      expect(mid.opacity.value, closeTo(opacity, 0.01));
      final (bytes, width) = await _pixels(tester);
      expect(
        _distance(
          _at(bytes, width, Offset(box.center.dx, box.top + 0.5)),
          Color.alphaBlend(p.line.withValues(alpha: opacity), ground),
        ),
        lessThanOrEqualTo(1),
        reason: 'the edge halfway through the fade',
      );
    });
  }
}
