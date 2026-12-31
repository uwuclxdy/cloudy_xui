// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyRing: its reading inside its hole at every text size and in every
// place, what a screen reader hears, and how it moves.
import 'dart:ui' show SemanticsRole;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/ring.dart'
    show CloudyRingPainter, cloudyRingColors;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/frame_counts.dart';
import 'helpers/glide_oracle.dart';

final ThemeData _theme = buildCloudyTheme();

Widget _app(
  Widget child, {
  bool reduce = false,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: _theme,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce, textScaler: textScaler),
    child: Center(child: child),
  ),
);

CloudyRing _ring({
  double value = 0.62,
  CloudyLevel variant = CloudyLevel.normal,
}) => CloudyRing(
  value: value,
  semanticLabel: 'Object storage',
  variant: variant,
  valueText: '62%',
  label: 'used',
);

final Finder _box = find.byKey(const ValueKey('cloudyRing'));
final Finder _arc = find.byKey(const ValueKey('cloudyRingArc'));
final Finder _value = find.byKey(const ValueKey('cloudyRingValue'));
final Finder _label = find.byKey(const ValueKey('cloudyRingLabel'));
const Key _parentKey = ValueKey('parent');

CloudyRingPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_arc).painter! as CloudyRingPainter;

double _level(WidgetTester tester) => _painter(tester).run.level;

/// Every corner of the painted text lies inside the arc's inner edge.
void _expectInHole(WidgetTester tester, String value, String label) {
  final ring = tester.getRect(_box);
  final hole = ring.width * (0.5 - _painter(tester).stroke);
  for (final (finder, text) in [(_value, value), (_label, label)]) {
    final paragraph = tester.renderObject<RenderParagraph>(finder);
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    expect({for (final b in boxes) b.top}, hasLength(1), reason: text);
    for (final b in boxes) {
      for (final corner in [
        Offset(b.left, b.top),
        Offset(b.right, b.top),
        Offset(b.left, b.bottom),
        Offset(b.right, b.bottom),
      ]) {
        expect(
          (paragraph.localToGlobal(corner) - ring.center).distance,
          lessThan(hole),
          reason: '$text corner $corner',
        );
      }
    }
  }
}

void main() {
  testWidgets('it grows with the text beside or in it', (tester) async {
    for (final (size, edge) in [
      (CloudyRingSize.md, 96.0),
      (CloudyRingSize.sm, 64.0),
      (CloudyRingSize.head, 20.0),
      (CloudyRingSize.row, 14.0),
    ]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        await tester.pumpWidget(
          _app(
            CloudyRing(value: 0.4, semanticLabel: 'a', size: size),
            textScaler: TextScaler.linear(scale),
          ),
        );
        expect(tester.getSize(_arc).width, closeTo(edge * scale, 1e-9));
        expect(tester.getSize(_arc).height, closeTo(edge * scale, 1e-9));
      }
    }
  });

  for (final (name, scaler) in [
    ('linear 1.3x', const TextScaler.linear(1.3)),
    ('a scaler that grows small text more', const _Nonlinear()),
  ]) {
    testWidgets('$name: "128%" and its label hold one line each, inside the '
        'arc', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyRing(
            value: 1.28,
            semanticLabel: 'Quota',
            variant: CloudyLevel.over,
            valueText: '128%',
            label: 'of quota',
          ),
          textScaler: scaler,
        ),
      );
      _expectInHole(tester, '128%', 'of quota');
    });
  }

  // 96 x 3 = 288 overflows every 200px parent below; 96 at 1.0x fits all of
  // them, so 1.0x pins the sizes the scale-down never reaches.
  for (final (name, width, height) in [
    ('tight width 200', 200.0, null),
    ('tight height 200', null, 200.0),
    ('tight 200x400', 200.0, 400.0),
    ('tight 400x200', 400.0, 200.0),
  ]) {
    for (final (scale, side) in [(1.0, 96.0), (3.0, 200.0)]) {
      testWidgets('$name at ${scale}x: a ${side}px ring centred in its parent, '
          'the reading inside the arc', (tester) async {
        await tester.pumpWidget(
          _app(
            SizedBox(
              key: _parentKey,
              width: width,
              height: height,
              child: _ring(),
            ),
            textScaler: TextScaler.linear(scale),
          ),
        );
        final ring = tester.getRect(_box);
        expect(ring.width, closeTo(side, 1e-6));
        expect(ring.height, closeTo(side, 1e-6));
        final centre = tester.getRect(find.byKey(_parentKey)).center;
        expect((ring.center - centre).distance, lessThan(1e-6));
        _expectInHole(tester, '62%', 'used');
      });
    }
  }

  test('a ring refuses words it has no room for', () {
    expect(
      () => CloudyRing(
        value: 0.38,
        semanticLabel: 'a',
        size: CloudyRingSize.sm,
        label: 'cached',
      ),
      throwsAssertionError,
    );
    expect(
      () => CloudyRing(
        value: 0.38,
        semanticLabel: 'a',
        size: CloudyRingSize.row,
        valueText: '38%',
      ),
      throwsAssertionError,
    );
  });

  testWidgets('a reader hears the name and the reading, and of one that waits '
      'that it is busy', (tester) async {
    final handle = tester.ensureSemantics();
    Future<(String, String, SemanticsRole)> node(CloudyRing ring) async {
      await tester.pumpWidget(_app(ring));
      final data = tester.getSemantics(find.byType(CloudyRing));
      return (data.label, data.value, data.role);
    }

    expect(
      await node(
        const CloudyRing(
          value: 0.62,
          semanticLabel: 'Object storage',
          semanticValue: '62 percent used',
          valueText: '62%',
        ),
      ),
      ('Object storage', '62 percent used', SemanticsRole.none),
    );
    expect(
      await node(
        const CloudyRing(
          value: 0.62,
          semanticLabel: 'Quota',
          size: CloudyRingSize.row,
        ),
      ),
      ('Quota', '62%', SemanticsRole.none),
    );
    expect(
      await node(
        const CloudyRing(
          value: 0,
          semanticLabel: 'Sync',
          variant: CloudyLevel.loading,
          valueText: '…',
        ),
      ),
      ('Sync', '', SemanticsRole.loadingSpinner),
    );
    handle.dispose();
  });

  testWidgets('no reading never looks like nothing used, and past the end is '
      'a closed ring', (tester) async {
    await tester.pumpWidget(_app(_ring(variant: CloudyLevel.unknown)));
    expect((_level(tester), _painter(tester).run.none), (0, 1));
    await tester.pumpWidget(_app(_ring(value: 1.28)));
    await tester.pumpAndSettle();
    expect((_level(tester), _painter(tester).run.none), (1, 0));
  });

  testWidgets('a new level sweeps, turned round it goes on from its place at '
      'its speed, and no frame builds or lays out', (tester) async {
    await tester.pumpWidget(_app(_ring(value: 0.2)));
    await tester.pumpWidget(_app(_ring(value: 0.8)));
    const step = Duration(milliseconds: 64);
    await tester.pump(step);
    final turn = glideFrom(travelSpring, 0.2, 0.8, 0, step);
    expect(_level(tester), closeTo(turn.at, 1e-6));
    await tester.pumpWidget(_app(_ring(value: 0.2)));
    await tester.pump(step);
    expect(
      _level(tester),
      closeTo(glideFrom(travelSpring, turn.at, 0.2, turn.speed, step).at, 1e-3),
    );
    await tester.pumpWidget(
      _app(_ring(value: 0.9, variant: CloudyLevel.warning)),
    );
    expect(await costOf(tester), (builds: 0, layouts: 0));
  });

  testWidgets('a waiting ring turns without a build, and its reading comes up '
      'as it stops', (tester) async {
    await tester.pumpWidget(_app(_ring(variant: CloudyLevel.loading)));
    await tester.pump();
    expect(await costOf(tester), (builds: 0, layouts: 0));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_app(_ring()));
    await tester.pump(const Duration(milliseconds: 64));
    expect(_level(tester), inExclusiveRange(0, 0.62));
    await tester.pumpAndSettle();
    expect(_level(tester), 0.62);
  });

  testWidgets('under reduced motion the level stands and the colour fades', (
    tester,
  ) async {
    Color fill() => _painter(tester).run.color(cloudyMocha);
    await tester.pumpWidget(_app(_ring(value: 0.2), reduce: true));
    await tester.pumpWidget(
      _app(_ring(value: 0.8, variant: CloudyLevel.over), reduce: true),
    );
    expect(_level(tester), 0.8);
    await tester.pump(const Duration(milliseconds: 60));
    expect(fill(), isNot(cloudyMocha.accent));
    expect(fill(), isNot(cloudyMocha.danger));
    await tester.pumpAndSettle();
    expect(fill(), cloudyMocha.danger);
  });

  testWidgets('a quiet ring wears the normal look', (tester) async {
    Future<List<int>> picture(CloudyLevel variant) async {
      await tester.pumpWidget(
        _app(
          RepaintBoundary(
            key: const ValueKey('shot'),
            child: _ring(variant: variant),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      final data = (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        return await image.toByteData();
      }))!;
      return data.buffer.asUint8List();
    }

    final normal = await picture(CloudyLevel.normal);
    expect(await picture(CloudyLevel.quiet), normal);
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final size in CloudyRingSize.values) {
        expect(
          cloudyRingColors(p, variant: CloudyLevel.quiet, size: size),
          cloudyRingColors(p, variant: CloudyLevel.normal, size: size),
        );
      }
    }
  });

  test('every state reads on every block: 3:1 for the arc', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final tone in CloudyTone.values) {
        final ground = CloudyToneFills.of(tone, p, nested: false).rest;
        final free = Color.alphaBlend(cloudyGaugeFree(p), ground);
        for (final variant in CloudyLevel.values) {
          for (final size in CloudyRingSize.values) {
            final c = cloudyRingColors(p, variant: variant, size: size);
            expect(
              contrastRatio(c.fill, free),
              greaterThanOrEqualTo(3),
              reason: '$tone $variant $size',
            );
          }
        }
      }
    }
  });
}

/// The shape of Android 14's nonlinear font scaling: small text grows more
/// than large. Piecewise linear through (0, 0), (11, 22), (26, 49.7) and
/// (96, 124.8), extended past 96 at the last slope.
class _Nonlinear extends TextScaler {
  /// Constructs the scaler.
  // ignore: unnecessary_type_name_in_constructor
  const _Nonlinear();

  static const List<(double, double)> _points = [
    (0, 0),
    (11, 22),
    (26, 49.7),
    (96, 124.8),
  ];

  @override
  double scale(double fontSize) {
    for (var i = 1; i < _points.length; i++) {
      final (x0, y0) = _points[i - 1];
      final (x1, y1) = _points[i];
      if (fontSize <= x1 || i == _points.length - 1) {
        return y0 + (fontSize - x0) * (y1 - y0) / (x1 - x0);
      }
    }
    return fontSize;
  }

  @override
  double get textScaleFactor => 2;

  @override
  TextScaler clamp({double minScaleFactor = 0, double maxScaleFactor = 1e9}) =>
      this;
}
