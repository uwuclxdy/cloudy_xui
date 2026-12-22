// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMeter behaviour pins, every expected value from components.css
// "---- Meter ----": the 8px well track, the fill on scaleX in the state
// colour, the 2x6 text-3 limit tick standing in its own 8px strip above the
// track, the head's type, the state table (warn, over, unknown, loading,
// disabled), the semantics, and the motion with its reduced-motion rule.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart'
    show DebugSemanticsDumpOrder, SemanticsData, SemanticsNode;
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
  TargetPlatform? platform,
}) {
  final home = MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Center(child: SizedBox(width: 300, child: child)),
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

CloudyMeter _meter({
  double value = 0.62,
  CloudyMeterVariant variant = CloudyMeterVariant.normal,
  double? limit = 0.8,
  bool enabled = true,
  String? hint = 'Soft limit at 12 GB.',
}) {
  return CloudyMeter(
    label: 'Object storage',
    value: value,
    valueText: '9.2 / 15 GB',
    semanticValue: '9.2 GB of 15 GB used',
    variant: variant,
    limit: limit,
    hint: hint,
    enabled: enabled,
  );
}

const ValueKey<String> _host = ValueKey('host');

/// The meter under a host node, so its own nodes read as the host's
/// children.
Widget _hosted(Widget meter) => Semantics(
  key: _host,
  container: true,
  explicitChildNodes: true,
  child: meter,
);

/// The host's child nodes in traversal order.
List<SemanticsNode> _children(WidgetTester tester) => tester
    .getSemantics(find.byKey(_host))
    .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder);

/// The host's child nodes in traversal order: (label, value).
List<({String label, String value})> _nodes(WidgetTester tester) => [
  for (final node in _children(tester)) (label: node.label, value: node.value),
];

/// The meter's own node: the host's first child.
SemanticsData _meterNode(WidgetTester tester) =>
    _children(tester).first.getSemanticsData();

final Finder _track = find.byKey(const ValueKey('cloudyMeterTrack'));
final Finder _fill = find.byKey(const ValueKey('cloudyMeterFill'));
final Finder _mark = find.byKey(const ValueKey('cloudyMeterMark'));
final Finder _value = find.byKey(const ValueKey('cloudyMeterValue'));
final Finder _label = find.byKey(const ValueKey('cloudyMeterLabel'));
final Finder _hint = find.byKey(const ValueKey('cloudyMeterHint'));

double _scaleX(WidgetTester tester) =>
    tester.widget<Transform>(_fill).transform.storage[0];

Color _fillColor(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find.descendant(of: _fill, matching: find.byType(ColoredBox)),
    )
    .color;

Color _trackColor(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find.descendant(of: _track, matching: find.byType(ColoredBox)).first,
    )
    .color;

TextStyle _style(WidgetTester tester, Finder f) =>
    tester.widget<Text>(f).style!;

void main() {
  testWidgets('the track is 8px of well, clipped to a pill', (tester) async {
    await tester.pumpWidget(_app(_meter()));
    expect(tester.getSize(_track), const Size(300, 8));
    expect(_trackColor(tester), cloudyMocha.well);
    final clip = tester.widget<ClipRRect>(_track);
    expect(clip.borderRadius, const BorderRadius.all(Radius.circular(999)));
  });

  testWidgets('the fill rides scaleX from the left at the value', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_meter()));
    expect(_scaleX(tester), 0.62);
    expect(tester.widget<Transform>(_fill).alignment, Alignment.centerLeft);
    expect(_fillColor(tester), cloudyMocha.accent);
    // the fill spans the whole track; only the scale carries the value
    expect(tester.getSize(_fill), const Size(300, 8));
  });

  testWidgets('a value past the capacity paints the full track', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_meter(value: 1.05, variant: CloudyMeterVariant.over)),
    );
    expect(_scaleX(tester), 1.0);
  });

  testWidgets('the head: label text-2 sans, reading text mono tabular', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_meter()));
    final label = _style(tester, _label);
    expect(label.fontFamily, 'packages/cloudy_xui/Onest');
    expect(label.fontSize, 12);
    expect(label.fontWeight, FontWeight.w500);
    expect(label.height, 1.3);
    expect(label.color, cloudyMocha.text2);
    expect(tester.widget<Text>(_label).maxLines, 1);
    expect(tester.widget<Text>(_label).overflow, TextOverflow.ellipsis);

    final value = _style(tester, _value);
    expect(value.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
    expect(value.fontSize, 12);
    expect(value.fontWeight, FontWeight.w500);
    expect(value.height, 1.3);
    expect(value.fontFeatures, const [FontFeature.tabularFigures()]);
    expect(value.color, cloudyMocha.text);
    expect(tester.widget<Text>(_value).softWrap, isFalse);

    // label left, reading pinned to the right edge
    expect(tester.getTopLeft(_label).dx, tester.getTopLeft(_track).dx);
    expect(tester.getTopRight(_value).dx, tester.getTopRight(_track).dx);

    final hint = _style(tester, _hint);
    expect(hint.fontFamily, 'packages/cloudy_xui/Onest');
    expect(hint.fontSize, 11);
    expect(hint.fontWeight, FontWeight.w400);
    expect(hint.height, 1.4);
    expect(hint.color, cloudyMocha.text4);
  });

  testWidgets('a long label truncates and the reading keeps its width', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyMeter(
          label: 'Object storage across every region and every bucket we own',
          value: 0.5,
          valueText: '9.2 / 15 GB',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getTopRight(_value).dx, tester.getTopRight(_track).dx);
    expect(
      tester.getTopRight(_label).dx,
      lessThanOrEqualTo(tester.getTopLeft(_value).dx - 12),
    );
  });

  testWidgets('the block stacks head, body, hint 8px apart', (tester) async {
    await tester.pumpWidget(_app(_meter()));
    final headBottom = tester.getBottomLeft(_label).dy;
    final markTop = tester.getTopLeft(_mark).dy;
    expect(markTop - headBottom, 8);
    final trackBottom = tester.getBottomLeft(_track).dy;
    expect(tester.getTopLeft(_hint).dy - trackBottom, 8);
  });

  testWidgets('the limit tick: 2x6 text-3, centred on the limit, above the '
      'track with 2px of air', (tester) async {
    await tester.pumpWidget(_app(_meter()));
    expect(tester.getSize(_mark), const Size(2, 6));
    final trackLeft = tester.getTopLeft(_track).dx;
    expect(tester.getCenter(_mark).dx - trackLeft, 300 * 0.8);
    expect(tester.getTopLeft(_track).dy - tester.getBottomLeft(_mark).dy, 2);
    final deco = tester.widget<DecoratedBox>(_mark).decoration as BoxDecoration;
    expect(deco.color, cloudyMocha.text3);
  });

  testWidgets('no limit, no tick and no reserved strip', (tester) async {
    await tester.pumpWidget(_app(_meter(limit: null)));
    expect(_mark, findsNothing);
    expect(tester.getTopLeft(_track).dy - tester.getBottomLeft(_label).dy, 8);
  });

  for (final (name, p, brightness) in [
    ('mocha', cloudyMocha, Brightness.dark),
    ('latte', cloudyLatte, Brightness.light),
  ]) {
    testWidgets('$name state table: warn, over, unknown', (tester) async {
      await tester.pumpWidget(
        _app(_meter(variant: CloudyMeterVariant.warn), brightness: brightness),
      );
      expect(_fillColor(tester), p.warning);
      expect(_style(tester, _value).color, p.warning);
      expect(_style(tester, _label).color, p.text2);

      await tester.pumpWidget(
        _app(_meter(variant: CloudyMeterVariant.over), brightness: brightness),
      );
      await tester.pumpAndSettle();
      expect(_fillColor(tester), p.danger);
      expect(_style(tester, _value).color, p.danger);

      await tester.pumpWidget(
        _app(
          _meter(variant: CloudyMeterVariant.unknown),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_style(tester, _value).color, p.text4);
      expect(_scaleX(tester), 0.0);
    });

    // The web's shares (components.css "---- Meter ----"), each the
    // `color-mix(in srgb, <state> <share>, var(--well))` it writes.
    testWidgets('$name disabled: both lines text-disabled, the fill mixed '
        'into the well at the measured share', (tester) async {
      for (final (variant, state, share) in [
        (
          CloudyMeterVariant.normal,
          p.accent,
          brightness == Brightness.dark ? 0.50 : 0.67,
        ),
        (
          CloudyMeterVariant.warn,
          p.warning,
          brightness == Brightness.dark ? 0.44 : 0.60,
        ),
        (
          CloudyMeterVariant.over,
          p.danger,
          brightness == Brightness.dark ? 0.43 : 0.51,
        ),
      ]) {
        await tester.pumpWidget(
          _app(
            _meter(variant: variant, enabled: false),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          _fillColor(tester),
          CloudyMix.tint(state, share, p.well, p),
          reason: variant.name,
        );
        expect(_style(tester, _label).color, p.textDisabled);
        expect(_style(tester, _value).color, p.textDisabled);
      }
    });
  }

  testWidgets('loading: a skeleton in the reading slot, the track empty', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_meter(variant: CloudyMeterVariant.loading)));
    final skeleton = find.byKey(const ValueKey('cloudyMeterSkeleton'));
    expect(skeleton, findsOneWidget);
    expect(tester.getSize(skeleton), tester.getSize(_value));
    expect(
      find.descendant(of: skeleton, matching: find.byType(CloudySkeleton)),
      findsOneWidget,
    );
    expect(_scaleX(tester), 0.0);
  });

  testWidgets('semantics: the meter node carries the label and the reading, '
      'disabled flagged', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_hosted(_meter())));
    var data = _meterNode(tester);
    expect(data.label, 'Object storage');
    expect(data.value, '9.2 GB of 15 GB used');
    expect(data.flagsCollection.isEnabled, Tristate.none);

    await tester.pumpWidget(_app(_hosted(_meter(enabled: false))));
    data = _meterNode(tester);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);

    await tester.pumpWidget(
      _app(_hosted(_meter(variant: CloudyMeterVariant.loading))),
    );
    data = _meterNode(tester);
    expect(data.value, '');
    handle.dispose();
  });

  testWidgets('semantics: the meter node, then the hint as its own node', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_hosted(_meter())));
    expect(_nodes(tester), [
      (label: 'Object storage', value: '9.2 GB of 15 GB used'),
      (label: 'Soft limit at 12 GB.', value: ''),
    ]);

    await tester.pumpWidget(_app(_hosted(_meter(hint: null))));
    expect(_nodes(tester), [
      (label: 'Object storage', value: '9.2 GB of 15 GB used'),
    ]);
    handle.dispose();
  });

  testWidgets('the reading defaults to the announced value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _hosted(
          const CloudyMeter(label: 'Seats', value: 0.4, valueText: '4 / 10'),
        ),
      ),
    );
    expect(_meterNode(tester).value, '4 / 10');
    handle.dispose();
  });

  testWidgets('mount paints the value; a change travels over --dur-far', (
    tester,
  ) async {
    const macOS = TargetPlatform.macOS;
    await tester.pumpWidget(_app(_meter(value: 0.2), platform: macOS));
    expect(_scaleX(tester), 0.2);
    await tester.pumpWidget(_app(_meter(value: 0.8), platform: macOS));
    await tester.pump(const Duration(milliseconds: 130));
    final mid = _scaleX(tester);
    expect(mid, greaterThan(0.2));
    expect(mid, lessThan(0.8));
    await tester.pump(const Duration(milliseconds: 130));
    expect(_scaleX(tester), 0.8);
  });

  testWidgets('android: a change travels on the default spring', (
    tester,
  ) async {
    const android = TargetPlatform.android;
    await tester.pumpWidget(_app(_meter(value: 0.2), platform: android));
    await tester.pumpWidget(_app(_meter(value: 0.8), platform: android));
    var elapsed = Duration.zero;
    for (final step in const [45, 45, 90, 90, 90]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        _scaleX(tester),
        closeTo(springLerp(m3Default, 0.2, 0.8, elapsed), 1e-9),
        reason: 'at ${elapsed.inMilliseconds}ms',
      );
    }
    await tester.pumpAndSettle();
    expect(_scaleX(tester), 0.8);
  });

  testWidgets('a state change fades the fill over --dur-tint', (tester) async {
    await tester.pumpWidget(_app(_meter()));
    await tester.pumpWidget(_app(_meter(variant: CloudyMeterVariant.warn)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_fillColor(tester), isNot(cloudyMocha.accent));
    expect(_fillColor(tester), isNot(cloudyMocha.warning));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_fillColor(tester), cloudyMocha.warning);
  });

  testWidgets('reduced motion drops the travel and keeps the colour fade', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_meter(value: 0.2), reduce: true));
    await tester.pumpWidget(
      _app(_meter(value: 0.8, variant: CloudyMeterVariant.warn), reduce: true),
    );
    await tester.pump();
    expect(_scaleX(tester), 0.8);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_fillColor(tester), isNot(cloudyMocha.warning));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_fillColor(tester), cloudyMocha.warning);
  });
}
