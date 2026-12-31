// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMeter: what its line shows for each reading, what a screen reader
// hears, the room its reading holds, and how it moves.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/meter.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart'
    show DebugSemanticsDumpOrder, SemanticsData, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/frame_counts.dart';
import 'helpers/glide_oracle.dart';

final ThemeData _theme = buildCloudyTheme();

Widget _app(Widget child, {bool reduce = false, double scale = 1}) =>
    MaterialApp(
      theme: _theme,
      home: MediaQuery(
        data: MediaQueryData(
          disableAnimations: reduce,
          textScaler: TextScaler.linear(scale),
        ),
        child: Center(child: SizedBox(width: 300, child: child)),
      ),
    );

CloudyMeter _meter({
  double value = 0.62,
  CloudyLevel variant = CloudyLevel.normal,
  bool enabled = true,
  String? hint = 'Soft limit at 12 GB.',
}) => CloudyMeter(
  label: 'Object storage',
  value: value,
  valueText: '9.2 / 15 GB',
  semanticValue: '9.2 GB of 15 GB used',
  variant: variant,
  limit: 0.8,
  hint: hint,
  enabled: enabled,
);

const ValueKey<String> _host = ValueKey('host');

Widget _hosted(Widget meter) => Semantics(
  key: _host,
  container: true,
  explicitChildNodes: true,
  child: meter,
);

List<SemanticsNode> _children(WidgetTester tester) => tester
    .getSemantics(find.byKey(_host))
    .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder);

SemanticsData _meterNode(WidgetTester tester) =>
    _children(tester).first.getSemanticsData();

final Finder _line = find.byKey(const ValueKey('cloudyMeterLine'));
final Finder _value = find.byKey(const ValueKey('cloudyMeterValue'));
final Finder _label = find.byKey(const ValueKey('cloudyMeterLabel'));

CloudyLinePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_line).painter! as CloudyLinePainter;

double _level(WidgetTester tester) => _painter(tester).run.level;

Color _fill(WidgetTester tester) => _painter(tester).run.color(cloudyMocha);

void main() {
  testWidgets('the line: a reading past what there is stays whole, no reading '
      'is dots, an old one stripes', (tester) async {
    await tester.pumpWidget(_app(_meter(value: 1.05)));
    expect(_level(tester), 1);
    expect(_painter(tester).run.limit, 0.8);
    expect(_painter(tester).reading, CloudyReading.fresh);
    await tester.pumpWidget(_app(_meter(variant: CloudyLevel.unknown)));
    expect(_painter(tester).reading, CloudyReading.none);
    await tester.pumpWidget(
      _app(const CloudyMeter.bar(label: 'a', value: 0.4, stale: true)),
    );
    expect(_painter(tester).reading, CloudyReading.stale);
  });

  testWidgets('a long label ends in dots and the reading stays whole', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyMeter(
          label: 'Object storage across every region and every bucket we own',
          note: 'Resets in 3 days',
          value: 0.5,
          valueText: '9.2 / 15 GB',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getTopRight(_value).dx, tester.getTopRight(_line).dx);
    expect(
      tester.getTopRight(_label).dx,
      lessThanOrEqualTo(tester.getTopLeft(_value).dx - 12),
    );
  });

  testWidgets('waiting holds the room of the reading in every shape', (
    tester,
  ) async {
    for (final meter in [
      (CloudyLevel v) => _meter(variant: v),
      (CloudyLevel v) => CloudyMeter.line(
        label: '5h',
        value: 0.4,
        valueText: '40%',
        hint: 'Resets in 1 h',
        variant: v,
      ),
    ]) {
      await tester.pumpWidget(_app(meter(CloudyLevel.normal)));
      await tester.pumpAndSettle();
      final meterBox = tester.getRect(find.byType(CloudyMeter));
      final value = tester.getRect(_value);
      final line = tester.getRect(_line);
      await tester.pumpWidget(_app(meter(CloudyLevel.loading)));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(find.byType(CloudyMeter)), meterBox);
      expect(
        tester.getRect(find.byKey(const ValueKey('cloudyMeterSkeleton'))),
        value,
      );
      expect(tester.getRect(_line), line);
      expect(_level(tester), 0);
    }
  });

  testWidgets('a hint that comes or goes glides, and a loading meter keeps '
      'its line with a bar for a missing word', (tester) async {
    Widget meter(CloudyLevel variant, String? hint) => _app(
      CloudyMeter(
        label: 'Plan',
        value: 0.5,
        valueText: '50%',
        variant: variant,
        hint: hint,
      ),
    );
    await tester.pumpWidget(meter(CloudyLevel.loading, null));
    await tester.pumpAndSettle();
    final short = tester.getSize(find.byType(CloudyMeter)).height;
    await tester.pumpWidget(meter(CloudyLevel.loading, ''));
    await tester.pumpAndSettle();
    final withLine = tester.getSize(find.byType(CloudyMeter)).height;
    expect(withLine, greaterThan(short));
    expect(find.byType(CloudySkeleton), findsNWidgets(2));
    await tester.pumpWidget(meter(CloudyLevel.loading, 'Resets in 1 h'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudyMeter)).height, withLine);
    await tester.pumpWidget(meter(CloudyLevel.normal, 'Resets in 1 h'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudyMeter)).height, withLine);
    await tester.pumpWidget(meter(CloudyLevel.normal, null));
    await tester.pump(const Duration(milliseconds: 64));
    final going = tester.getSize(find.byType(CloudyMeter)).height;
    expect(going, greaterThan(short));
    expect(going, lessThan(withLine));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudyMeter)).height, short);
    await tester.pumpWidget(meter(CloudyLevel.normal, 'Resets in 1 h'));
    await tester.pump(const Duration(milliseconds: 64));
    final coming = tester.getSize(find.byType(CloudyMeter)).height;
    expect(coming, greaterThan(short));
    expect(coming, lessThan(withLine));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudyMeter)).height, withLine);
  });

  testWidgets('a loading meter keeps the room its movable limit takes', (
    tester,
  ) async {
    Widget meter(CloudyLevel variant) => _app(
      CloudyMeter(
        label: 'Plan',
        value: 0.4,
        valueText: '40%',
        limit: 0.8,
        limitLabel: 'Switch',
        onLimitChanged: (_) {},
        variant: variant,
        hint: 'Resets in 1 h',
      ),
    );
    await tester.pumpWidget(meter(CloudyLevel.normal));
    await tester.pumpAndSettle();
    final loaded = tester.getSize(find.byType(CloudyMeter)).height;
    await tester.pumpWidget(meter(CloudyLevel.loading));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudyMeter)).height, loaded);
  });

  testWidgets('a line meter starts its hint under the track, whatever its '
      'label takes', (tester) async {
    for (final label in ['5h', 'A much longer label']) {
      await tester.pumpWidget(
        _app(
          CloudyMeter.line(
            label: label,
            value: 0.4,
            valueText: '40%',
            hint: 'Resets in 1 h',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('cloudyMeterHint'))).dx,
        tester.getTopLeft(_line).dx,
        reason: label,
      );
    }
  });

  testWidgets('lines under each other start and end together', (tester) async {
    await tester.pumpWidget(
      _app(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyMeter.line(label: '5h', value: 1, valueText: '100%'),
            CloudyMeter.line(label: '30d', value: 0, valueText: '0%'),
          ],
        ),
      ),
    );
    final (a, b) = (tester.getRect(_line.at(0)), tester.getRect(_line.at(1)));
    expect((a.left, a.right), (b.left, b.right));
  });

  testWidgets('large text overflows no shape', (tester) async {
    await tester.pumpWidget(
      _app(
        scale: 2,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _meter(),
            const CloudyMeter.line(
              label: 'Every model together',
              value: 0.4,
              valueText: '100%',
              hint: 'Resets in 1 h 40 min',
            ),
            const SizedBox(
              width: 120,
              child: CloudyMeter.small(label: 'Sonnet', value: 0.4),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a reader hears the label and the reading, then the hint', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_hosted(_meter())));
    expect(
      [for (final n in _children(tester)) (n.label, n.value)],
      [
        ('Object storage', '9.2 GB of 15 GB used'),
        ('Soft limit at 12 GB.', ''),
      ],
    );
    expect(_meterNode(tester).flagsCollection.isEnabled, Tristate.none);
    await tester.pumpWidget(_app(_hosted(_meter(enabled: false))));
    expect(_meterNode(tester).flagsCollection.isEnabled, Tristate.isFalse);
    await tester.pumpWidget(
      _app(_hosted(_meter(variant: CloudyLevel.loading))),
    );
    expect(_meterNode(tester).value, '');
    // With nothing named, what is shown, and a bare line its percent.
    await tester.pumpWidget(
      _app(
        _hosted(
          const CloudyMeter(label: 'Seats', value: 0.4, valueText: '4 / 10'),
        ),
      ),
    );
    expect(_meterNode(tester).value, '4 / 10');
    await tester.pumpWidget(
      _app(_hosted(const CloudyMeter.small(label: '5h', value: 0.4))),
    );
    expect(_meterNode(tester).value, '40%');
    handle.dispose();
  });

  testWidgets('a new level glides, turned round it goes on from its place at '
      'its speed, and no frame builds or lays out', (tester) async {
    await tester.pumpWidget(_app(_meter(value: 0.2)));
    expect(_level(tester), 0.2);
    await tester.pumpWidget(_app(_meter(value: 0.8)));
    const step = Duration(milliseconds: 64);
    await tester.pump(step);
    final turn = glideFrom(travelSpring, 0.2, 0.8, 0, step);
    expect(_level(tester), closeTo(turn.at, 1e-6));
    await tester.pumpWidget(_app(_meter(value: 0.2)));
    for (var i = 1; i <= 4; i++) {
      await tester.pump(step);
      expect(
        _level(tester),
        closeTo(
          glideFrom(travelSpring, turn.at, 0.2, turn.speed, step * i).at,
          1e-3,
        ),
        reason: '$i',
      );
    }
    await tester.pumpWidget(_app(_meter(value: 0.9)));
    expect(await costOf(tester), (builds: 0, layouts: 0));
    await tester.pumpAndSettle();
    expect(_level(tester), 0.9);
  });

  testWidgets('under reduced motion the level stands and the colour fades', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_meter(value: 0.2), reduce: true));
    await tester.pumpWidget(
      _app(_meter(value: 0.8, variant: CloudyLevel.warning), reduce: true),
    );
    expect(_level(tester), 0.8);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_fill(tester), isNot(cloudyMocha.accent));
    expect(_fill(tester), isNot(cloudyMocha.warning));
    await tester.pumpAndSettle();
    expect(_fill(tester), cloudyMocha.warning);
  });

  testWidgets('a bar stands out on nested blocks, even during a press', (
    tester,
  ) async {
    for (final tone in CloudyTone.values) {
      final ground = CloudyGround(tone: tone, nested: true, child: _meter());
      await tester.pumpWidget(_app(ground));
      final fills = ground.fills(cloudyMocha);
      for (final surface in [fills.rest, fills.up]) {
        final bed = Color.alphaBlend(cloudyGaugeFree(cloudyMocha), surface);
        expect(contrastRatio(_fill(tester), bed), greaterThanOrEqualTo(3));
      }
    }
  });

  test('every state reads on every block: 3:1 for the line, 4.5:1 for its '
      'words', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final tone in CloudyTone.values) {
        final ground = CloudyToneFills.of(tone, p, nested: false).rest;
        final free = Color.alphaBlend(cloudyGaugeFree(p), ground);
        for (final variant in CloudyLevel.values) {
          final c = cloudyMeterColors(p, variant: variant, enabled: true);
          final why = '$tone $variant ${p == cloudyMocha}';
          expect(
            contrastRatio(c.fill, free),
            greaterThanOrEqualTo(3),
            reason: why,
          );
          for (final text in [c.value, c.label]) {
            expect(
              contrastRatio(text, ground),
              greaterThanOrEqualTo(4.5),
              reason: why,
            );
          }
        }
      }
    }
  });
}
