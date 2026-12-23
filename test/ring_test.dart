// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyRing behaviour pins, every expected value from components.css
// "---- Ring progress ----": the 96 / 64 boxes and their scale-down into a
// smaller parent, the viewBox-100 geometry
// (r 45, stroke 8, butt caps, twelve o'clock start, closed at full), the
// state colours, the centre's type and its inscribed-square cap, the
// semantics of a reading against a busy ring, the sweep's motion, and the
// loading ring's two clocks with their reduced-motion replacement.
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/ring.dart' show CloudyRingPainter;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

// One theme per brightness, built once. A rebuilt theme compares equal, so
// only a brightness change runs MaterialApp's theme lerp.
final Map<Brightness, ThemeData> _themes = {
  for (final b in Brightness.values) b: buildCloudyTheme(brightness: b),
};

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduce = false,
  TextScaler textScaler = TextScaler.noScaling,
  TargetPlatform? platform,
}) {
  final home = MediaQuery(
    data: MediaQueryData(disableAnimations: reduce, textScaler: textScaler),
    child: Center(child: child),
  );
  return MaterialApp(
    theme: _themes[brightness],
    home: platform == null
        ? home
        : Builder(
            builder: (context) => Theme(
              data: Theme.of(context).copyWith(platform: platform),
              child: home,
            ),
          ),
  );
}

CloudyRing _ring({
  double value = 0.62,
  CloudyRingVariant variant = CloudyRingVariant.normal,
}) {
  return CloudyRing(
    value: value,
    semanticLabel: 'Object storage',
    variant: variant,
    valueText: '62%',
    label: 'used',
  );
}

final Finder _box = find.byKey(const ValueKey('cloudyRing'));
final Finder _arc = find.byKey(const ValueKey('cloudyRingArc'));
final Finder _value = find.byKey(const ValueKey('cloudyRingValue'));
final Finder _label = find.byKey(const ValueKey('cloudyRingLabel'));
final Finder _center = find.byKey(const ValueKey('cloudyRingCenter'));
const Key _parentKey = ValueKey('parent');

CloudyRingPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_arc).painter! as CloudyRingPainter;

/// The canvas calls the painter makes at [size].
List<RecordedInvocation> _calls(CloudyRingPainter painter, double size) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, Size.square(size));
  return canvas.invocations
      .where(
        (c) =>
            c.invocation.memberName == #drawCircle ||
            c.invocation.memberName == #drawArc,
      )
      .toList();
}

Paint _paintOf(RecordedInvocation c) =>
    c.invocation.positionalArguments.last as Paint;

void main() {
  testWidgets('the boxes are 96 and 64', (tester) async {
    await tester.pumpWidget(_app(_ring()));
    expect(tester.getSize(_box), const Size(96, 96));
    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0.38,
          semanticLabel: 'Disk cache',
          size: CloudyRingSize.sm,
          valueText: '38%',
        ),
      ),
    );
    expect(tester.getSize(_box), const Size(64, 64));
  });

  testWidgets('the box grows with the text: 96 and 64 at 1.0x, 124.8 and '
      '83.2 at 1.3x', (tester) async {
    for (final (scale, md, sm) in [(1.0, 96.0, 64.0), (1.3, 124.8, 83.2)]) {
      final scaler = TextScaler.linear(scale);
      await tester.pumpWidget(_app(_ring(), textScaler: scaler));
      expect(tester.getSize(_box).width, closeTo(md, 1e-9));
      expect(tester.getSize(_box).height, closeTo(md, 1e-9));
      await tester.pumpWidget(
        _app(
          const CloudyRing(
            value: 0.38,
            semanticLabel: 'Disk cache',
            size: CloudyRingSize.sm,
            valueText: '38%',
          ),
          textScaler: scaler,
        ),
      );
      expect(tester.getSize(_box).width, closeTo(sm, 1e-9));
    }
  });

  for (final (name, scaler) in [
    ('linear 1.3x', const TextScaler.linear(1.3)),
    ('nonlinear (11 -> 22, 26 -> 49.7, 96 -> 124.8)', const _Nonlinear()),
  ]) {
    testWidgets('$name: "128%" and its label hold one line each, inside the '
        'arc', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyRing(
            value: 1.28,
            semanticLabel: 'Quota',
            variant: CloudyRingVariant.over,
            valueText: '128%',
            label: 'of quota',
          ),
          textScaler: scaler,
        ),
      );
      for (final (finder, text) in [(_value, '128%'), (_label, 'of quota')]) {
        final boxes = tester
            .renderObject<RenderParagraph>(finder)
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length),
            );
        expect({for (final b in boxes) b.top}, hasLength(1), reason: text);
      }
      // every corner of the centre block clears the arc's inner edge: the
      // hole is radius 45 - 8/2 = 41 viewBox units, 0.41 of the box
      final box = tester.getRect(_box);
      final hole = box.width * 0.41;
      final center = tester.getRect(_center);
      for (final corner in [
        center.topLeft,
        center.topRight,
        center.bottomLeft,
        center.bottomRight,
      ]) {
        expect((corner - box.center).distance, lessThan(hole));
      }
    });
  }

  // 96 x 3 = 288 overflows every 200px parent below; 96 at 1.0x fits all of
  // them, so 1.0x pins the sizes the scale-down never reaches.
  for (final (name, parent) in <(String, Widget Function(Widget))>[
    ('tight width 200', (c) => SizedBox(key: _parentKey, width: 200, child: c)),
    (
      'tight height 200',
      (c) => SizedBox(key: _parentKey, height: 200, child: c),
    ),
    (
      'tight 200x400',
      (c) => SizedBox(key: _parentKey, width: 200, height: 400, child: c),
    ),
    (
      'tight 400x200',
      (c) => SizedBox(key: _parentKey, width: 400, height: 200, child: c),
    ),
    (
      'loose width 200',
      (c) => ConstrainedBox(
        key: _parentKey,
        constraints: const BoxConstraints(maxWidth: 200),
        child: c,
      ),
    ),
    (
      'loose height 200',
      (c) => ConstrainedBox(
        key: _parentKey,
        constraints: const BoxConstraints(maxHeight: 200),
        child: c,
      ),
    ),
  ]) {
    for (final (scale, side) in [(1.0, 96.0), (3.0, 200.0)]) {
      testWidgets('$name at ${scale}x: a ${side}px square centred in the '
          'parent, the reading inside the arc', (tester) async {
        await tester.pumpWidget(
          _app(parent(_ring()), textScaler: TextScaler.linear(scale)),
        );
        final ring = tester.getRect(_box);
        expect(ring.width, closeTo(side, 1e-6), reason: 'width');
        expect(ring.height, closeTo(side, 1e-6), reason: 'height');
        final centre = tester.getRect(find.byKey(_parentKey)).center;
        expect(ring.center.dx, closeTo(centre.dx, 1e-6));
        expect(ring.center.dy, closeTo(centre.dy, 1e-6));
        // the hole: radius 45 - 8/2 = 41 viewBox units, 0.41 of the side
        final hole = side * 0.41;
        for (final (finder, text) in [(_value, '62%'), (_label, 'used')]) {
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          final boxes = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          );
          expect(boxes, isNotEmpty, reason: text);
          for (final b in boxes) {
            for (final corner in [
              Offset(b.left, b.top),
              Offset(b.right, b.top),
              Offset(b.left, b.bottom),
              Offset(b.right, b.bottom),
            ]) {
              final at = paragraph.localToGlobal(corner);
              expect(
                (at - ring.center).distance,
                lessThan(hole),
                reason: '$text corner $corner',
              );
            }
          }
        }
      });
    }
  }

  testWidgets("a nonlinear scaler sizes the box by the reading's own factor: "
      'md 96 x 49.7 / 26, sm 64 x scale(16) / 16', (tester) async {
    await tester.pumpWidget(_app(_ring(), textScaler: const _Nonlinear()));
    expect(tester.getSize(_box).width, closeTo(96 * 49.7 / 26, 1e-9));
    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0.38,
          semanticLabel: 'Disk cache',
          size: CloudyRingSize.sm,
          valueText: '38%',
        ),
        textScaler: const _Nonlinear(),
      ),
    );
    // 16 sits a third of the way from 11 (-> 22) to 26 (-> 49.7)
    const sm16 = 22 + (49.7 - 22) / 3;
    expect(tester.getSize(_box).width, closeTo(64 * sm16 / 16, 1e-9));
  });

  testWidgets('the small ring refuses a label', (tester) async {
    expect(
      () => CloudyRing(
        value: 0.38,
        semanticLabel: 'Disk cache',
        size: CloudyRingSize.sm,
        valueText: '38%',
        label: 'cached',
      ),
      throwsAssertionError,
    );
  });

  test('geometry at 96: r 43.2, stroke 7.68, butt, from twelve o clock', () {
    final calls = _calls(
      CloudyRingPainter(
        track: cloudyMocha.well,
        fill: cloudyMocha.accent,
        start: 0,
        end: 0.62,
      ),
      96,
    );
    expect(calls.map((c) => c.invocation.memberName), [#drawCircle, #drawArc]);
    final track = calls[0].invocation.positionalArguments;
    expect(track[0], const Offset(48, 48));
    expect(track[1] as double, closeTo(43.2, 1e-9));
    final trackPaint = _paintOf(calls[0]);
    expect(trackPaint.color.toARGB32(), cloudyMocha.well.toARGB32());
    expect(trackPaint.strokeWidth, closeTo(7.68, 1e-5));
    expect(trackPaint.style, PaintingStyle.stroke);

    final arc = calls[1].invocation.positionalArguments;
    final rect = arc[0] as Rect;
    expect(rect.center.dx, closeTo(48, 1e-9));
    expect(rect.center.dy, closeTo(48, 1e-9));
    expect(rect.width, closeTo(86.4, 1e-9));
    expect(arc[1] as double, closeTo(-math.pi / 2, 1e-12));
    expect(arc[2] as double, closeTo(2 * math.pi * 0.62, 1e-12));
    expect(arc[3], isFalse);
    final arcPaint = _paintOf(calls[1]);
    expect(arcPaint.color.toARGB32(), cloudyMocha.accent.toARGB32());
    expect(arcPaint.strokeWidth, closeTo(7.68, 1e-5));
    expect(arcPaint.strokeCap, StrokeCap.butt);
  });

  test('geometry at 64: r 28.8, stroke 5.12', () {
    final calls = _calls(
      CloudyRingPainter(
        track: cloudyMocha.well,
        fill: cloudyMocha.accent,
        start: 0,
        end: 0.38,
      ),
      64,
    );
    expect(
      calls[0].invocation.positionalArguments[1] as double,
      closeTo(28.8, 1e-9),
    );
    expect(_paintOf(calls[0]).strokeWidth, closeTo(5.12, 1e-5));
  });

  test('zero paints no arc; full and past full paint closed', () {
    CloudyRingPainter at(double end) => CloudyRingPainter(
      track: cloudyMocha.well,
      fill: cloudyMocha.accent,
      start: 0,
      end: end,
    );
    expect(_calls(at(0), 96).map((c) => c.invocation.memberName), [
      #drawCircle,
    ]);
    for (final end in [1.0, 1.28]) {
      final calls = _calls(at(end), 96);
      expect(calls.map((c) => c.invocation.memberName), [
        #drawCircle,
        #drawCircle,
      ]);
      expect(
        _paintOf(calls[1]).color.toARGB32(),
        cloudyMocha.accent.toARGB32(),
      );
    }
  });

  testWidgets('unknown keeps the ring empty whatever the value', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_ring(variant: CloudyRingVariant.unknown)));
    expect(_painter(tester).end, 0.0);
  });

  testWidgets('a value past 1 paints the ring closed', (tester) async {
    await tester.pumpWidget(_app(_ring(value: 1.28)));
    expect(_painter(tester).end, 1.0);
  });

  for (final (name, p, brightness) in [
    ('mocha', cloudyMocha, Brightness.dark),
    ('latte', cloudyLatte, Brightness.light),
  ]) {
    testWidgets('$name state colours: arc and reading', (tester) async {
      for (final (variant, fill, value) in [
        (CloudyRingVariant.normal, p.accent, p.text),
        (CloudyRingVariant.warn, p.warning, p.warning),
        (CloudyRingVariant.over, p.danger, p.danger),
        (CloudyRingVariant.unknown, p.accent, p.text4),
      ]) {
        await tester.pumpWidget(
          _app(_ring(variant: variant), brightness: brightness),
        );
        await tester.pumpAndSettle();
        expect(_painter(tester).fill, fill, reason: variant.name);
        expect(_painter(tester).track, p.well, reason: variant.name);
        expect(
          tester.widget<Text>(_value).style!.color,
          value,
          reason: variant.name,
        );
        expect(tester.widget<Text>(_label).style!.color, p.text3);
      }
    });
  }

  testWidgets('the centre: mono tabular reading over a sans label, capped '
      'at the inscribed square', (tester) async {
    await tester.pumpWidget(_app(_ring()));
    final value = tester.widget<Text>(_value).style!;
    expect(value.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
    expect(value.fontSize, 26);
    expect(value.fontWeight, FontWeight.w600);
    expect(value.height, 1);
    expect(value.letterSpacing, 0);
    expect(value.fontFeatures, const [FontFeature.tabularFigures()]);
    final label = tester.widget<Text>(_label).style!;
    expect(label.fontFamily, 'packages/cloudy_xui/Onest');
    expect(label.fontSize, 11);
    expect(label.fontWeight, FontWeight.w500);
    expect(label.height, 1.2);
    expect(tester.getTopLeft(_label).dy - tester.getBottomLeft(_value).dy, 2);
    expect(tester.getCenter(_center), tester.getCenter(_box));

    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0.5,
          semanticLabel: 'Quota',
          valueText: '1234567890123',
        ),
      ),
    );
    expect(tester.getSize(_center).width, lessThanOrEqualTo(96 * 0.7));

    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0.38,
          semanticLabel: 'Disk cache',
          size: CloudyRingSize.sm,
          valueText: '38%',
        ),
      ),
    );
    expect(tester.widget<Text>(_value).style!.fontSize, 16);
  });

  testWidgets('semantics: a reading announces its name and value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0.62,
          semanticLabel: 'Object storage',
          semanticValue: '62 percent used',
          valueText: '62%',
        ),
      ),
    );
    var data = tester.getSemantics(find.byType(CloudyRing));
    expect(data.label, 'Object storage');
    expect(data.value, '62 percent used');
    expect(data.role, isNot(SemanticsRole.loadingSpinner));

    await tester.pumpWidget(
      _app(const CloudyRing(value: 0.62, semanticLabel: 'Quota')),
    );
    data = tester.getSemantics(find.byType(CloudyRing));
    expect(data.value, '62%');
    handle.dispose();
  });

  testWidgets('semantics: the loading ring is a busy indicator with no '
      'reading', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0,
          semanticLabel: 'Sync',
          variant: CloudyRingVariant.loading,
          valueText: '…',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyRing));
    expect(data.label, 'Sync');
    expect(data.value, '');
    expect(data.role, SemanticsRole.loadingSpinner);
    handle.dispose();
  });

  testWidgets('mount paints the value; a change sweeps over --dur-far', (
    tester,
  ) async {
    const macOS = TargetPlatform.macOS;
    await tester.pumpWidget(_app(_ring(value: 0.2), platform: macOS));
    expect(_painter(tester).end, 0.2);
    await tester.pumpWidget(_app(_ring(value: 0.8), platform: macOS));
    await tester.pump(const Duration(milliseconds: 130));
    final mid = _painter(tester).end;
    expect(mid, greaterThan(0.2));
    expect(mid, lessThan(0.8));
    await tester.pump(const Duration(milliseconds: 130));
    expect(_painter(tester).end, 0.8);
  });

  testWidgets('android: a change sweeps on the default spring', (tester) async {
    const android = TargetPlatform.android;
    await tester.pumpWidget(_app(_ring(value: 0.2), platform: android));
    await tester.pumpWidget(_app(_ring(value: 0.8), platform: android));
    var elapsed = Duration.zero;
    for (final step in const [45, 45, 90, 90, 90]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        _painter(tester).end,
        closeTo(springLerp(m3Default, 0.2, 0.8, elapsed), 1e-9),
        reason: 'at ${elapsed.inMilliseconds}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(_painter(tester).end, 0.8);
  });

  testWidgets('a state change fades the arc over --dur-tint', (tester) async {
    await tester.pumpWidget(_app(_ring()));
    await tester.pumpWidget(_app(_ring(variant: CloudyRingVariant.over)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_painter(tester).fill, isNot(cloudyMocha.accent));
    expect(_painter(tester).fill, isNot(cloudyMocha.danger));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_painter(tester).fill, cloudyMocha.danger);
  });

  testWidgets('reduced motion drops the sweep and keeps the colour fade', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_ring(value: 0.2), reduce: true));
    await tester.pumpWidget(
      _app(_ring(value: 0.8, variant: CloudyRingVariant.over), reduce: true),
    );
    await tester.pump();
    expect(_painter(tester).end, 0.8);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_painter(tester).fill, isNot(cloudyMocha.danger));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_painter(tester).fill, cloudyMocha.danger);
  });

  testWidgets('loading: a 1.4s linear turn and a 1.5s breath from 16 to 46 '
      'percent with the head held at 50', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyRing(
          value: 0,
          semanticLabel: 'Sync',
          variant: CloudyRingVariant.loading,
        ),
      ),
    );
    var p = _painter(tester);
    expect(p.start, closeTo(0.34, 1e-9));
    expect(p.end, 0.5);
    expect(p.rotation, 0);
    expect(p.opacity, 1);
    expect(p.fill, cloudyMocha.accent);

    // 350ms: a quarter turn, the breath at ease-in-out(350/1500).
    await tester.pump(const Duration(milliseconds: 350));
    p = _painter(tester);
    expect(p.rotation, closeTo(math.pi / 2, 1e-9));
    final e = Curves.easeInOut.transform(350 / 1500);
    expect(p.start, closeTo((34 - 30 * e) / 100, 1e-9));

    // 1500ms: the breath's peak, a 46 percent arc from 4 to 50.
    await tester.pump(const Duration(milliseconds: 1150));
    p = _painter(tester);
    expect(p.start, closeTo(0.04, 1e-9));
    expect(p.end, 0.5);
    expect(p.rotation, closeTo(2 * math.pi * (100 / 1400), 1e-9));

    // 3000ms: alternate, so the breath is back at 16 percent.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(_painter(tester).start, closeTo(0.34, 1e-9));
  });

  for (final (name, brightness, trough) in [
    ('mocha', Brightness.dark, 0.50),
    ('latte', Brightness.light, 0.84),
  ]) {
    testWidgets('$name loading under reduced motion: a 31 percent arc held at '
        'its anchor, opacity pulsing to $trough over 1.4s', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyRing(
            value: 0,
            semanticLabel: 'Sync',
            variant: CloudyRingVariant.loading,
          ),
          brightness: brightness,
          reduce: true,
        ),
      );
      var p = _painter(tester);
      expect(p.start, 0.19);
      expect(p.end, 0.50);
      expect(p.rotation, 0);
      expect(p.opacity, 1);
      await tester.pump(const Duration(milliseconds: 700));
      p = _painter(tester);
      expect(p.opacity, closeTo(trough, 1e-9));
      expect(p.start, 0.19);
      expect(p.rotation, 0);
      await tester.pump(const Duration(milliseconds: 350));
      final e = Curves.easeInOut.transform(0.5);
      expect(
        _painter(tester).opacity,
        closeTo(trough + (1 - trough) * e, 1e-9),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(_painter(tester).opacity, closeTo(1, 1e-9));
    });
  }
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
