// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The package's tints run as the web's CSS transitions do (components.css,
// each family's `transition:` line):
//  - a colour transition between two oklch tokens interpolates in Oklab with
//    premultiplied alpha (CSS Color 4 §12), never in sRGB
//  - a transition reversed mid-run starts from the value on screen and runs
//    for the reversing shortening factor's share of its duration (CSS
//    Transitions 1 §3.1: the eased progress at the reversal), not its full
//    length
//  - each element and each property runs its own transition: a target change
//    on one never restarts another that is already running
//  - reduced motion drops transforms only (components.css's reduced-motion
//    blocks): the progress width, the card shadow, the swatch border and the
//    menu, select-option and palette row tints still run their tokens
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/oklab.dart';
import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart' show webStandard;

const _tint = Duration(milliseconds: 120);

Widget _app(
  Widget child, {
  bool reduce = false,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness)
      .copyWith(platform: TargetPlatform.macOS),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: app!,
  ),
  home: Scaffold(body: Center(child: child)),
);

/// Every box decoration painted in the app, in tree order.
List<BoxDecoration> _boxes(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(find.byType(DecoratedBox, skipOffstage: false))
    .map((d) => d.decoration)
    .whereType<BoxDecoration>()
    .toList();

/// Every laid-out decorated box's size, in the same order as [_boxes].
List<Size> _sizes(WidgetTester tester) => [
  for (final e in find.byType(DecoratedBox, skipOffstage: false).evaluate())
    if ((e.widget as DecoratedBox).decoration is BoxDecoration)
      (e.renderObject! as RenderBox).size,
];

CloudyPalette _palette(WidgetTester tester) =>
    CloudyTokens.of(tester.element(find.byType(Scaffold))).palette;

/// Every fill that differs between [from] and [to] reads Chrome's Oklab
/// colour at eased progress [t] in [mid].
void _expectOklabFills(
  WidgetTester tester,
  List<BoxDecoration> from,
  List<BoxDecoration> mid,
  List<BoxDecoration> to,
  double t,
) {
  expect(mid, hasLength(from.length));
  expect(to, hasLength(from.length));
  var moved = 0;
  for (var i = 0; i < from.length; i++) {
    final (a, b, m) = (from[i].color, to[i].color, mid[i].color);
    if (a == null || b == null || m == null || a == b) continue;
    moved++;
    expectWithinLevel(
      m,
      oklabLerp(a, b, t, palette: _palette(tester)),
      reason: 'fill $i',
    );
  }
  expect(moved, greaterThan(0), reason: 'no fill moved');
}

/// Every decoration that differs between [from] and [to] is neither of them
/// in [mid]: the transition is running, not snapped.
void _expectRunning(
  List<Object> from,
  List<Object> mid,
  List<Object> to, {
  required String what,
}) {
  expect(mid, hasLength(from.length));
  var moved = 0;
  for (var i = 0; i < from.length; i++) {
    if (from[i] == to[i]) continue;
    moved++;
    expect(mid[i], isNot(from[i]), reason: '$what $i snapped at its start');
    expect(mid[i], isNot(to[i]), reason: '$what $i snapped to its end');
  }
  expect(moved, greaterThan(0), reason: 'no $what moved');
}

Widget _toggle({required bool on}) =>
    _app(CloudyToggle(value: on, onChanged: (_) {}, semanticLabel: 'Alerts'));

void main() {
  test('the oracle: Oklab L 0.5 between black and white paints #636363', () {
    final mid = oklabLerp(const Color(0xFF000000), const Color(0xFFFFFFFF), .5);
    expectWithinLevel(mid, const Color(0xFF636363));
  });

  group('Oklab, not sRGB', () {
    testWidgets('the toggle track tints in Oklab', (tester) async {
      await tester.pumpWidget(_toggle(on: false));
      await tester.pumpAndSettle();
      final from = _boxes(tester);
      await tester.pumpWidget(_toggle(on: true));
      await tester.pump(const Duration(milliseconds: 60));
      final mid = _boxes(tester);
      await tester.pumpAndSettle();
      _expectOklabFills(
        tester,
        from,
        mid,
        _boxes(tester),
        webStandard.transform(.5),
      );
    });

    testWidgets('the checkbox box tints in Oklab, both themes', (tester) async {
      for (final brightness in Brightness.values) {
        Widget box({required bool on}) => _app(
          CloudyCheckbox(
            value: on,
            onChanged: (_) {},
            semanticLabel: 'Select api-gateway',
          ),
          brightness: brightness,
        );
        await tester.pumpWidget(box(on: false));
        await tester.pumpAndSettle();
        final from = _boxes(tester);
        await tester.pumpWidget(box(on: true));
        await tester.pump(const Duration(milliseconds: 60));
        final mid = _boxes(tester);
        await tester.pumpAndSettle();
        _expectOklabFills(
          tester,
          from,
          mid,
          _boxes(tester),
          webStandard.transform(.5),
        );
      }
    });
  });

  testWidgets('a tint reversed 20ms in runs back for its eased share', (
    tester,
  ) async {
    await tester.pumpWidget(_toggle(on: false));
    await tester.pumpAndSettle();
    final rest = _boxes(tester);
    await tester.pumpWidget(_toggle(on: true));
    await tester.pump(const Duration(milliseconds: 20));
    final turned = _boxes(tester);
    // the reversing shortening factor: the eased progress at the reversal
    final factor = webStandard.transform(20 / 120);
    final back = _tint * factor; // 48.76ms
    await tester.pumpWidget(_toggle(on: false));
    await tester.pump(back ~/ 2);
    _expectOklabFills(
      tester,
      turned,
      _boxes(tester),
      rest,
      webStandard.transform(.5),
    );
    await tester.pump(back ~/ 2 + const Duration(milliseconds: 1));
    final done = _boxes(tester);
    for (var i = 0; i < rest.length; i++) {
      final (r, d) = (rest[i].color, done[i].color);
      if (r == null || d == null) continue;
      expectWithinLevel(d, r, reason: 'fill $i back at rest');
    }
  });

  testWidgets('each table row runs its own tint: a hover moving on never '
      'restarts a row already fading', (tester) async {
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 600,
          child: CloudyDataTable(
            columns: [
              CloudyTableColumn(label: 'Service'),
              CloudyTableColumn(label: 'Region'),
            ],
            rows: [
              CloudyTableRow(key: 'a', cells: [Text('a'), Text('x')]),
              CloudyTableRow(key: 'b', cells: [Text('b'), Text('x')]),
              CloudyTableRow(key: 'c', cells: [Text('c'), Text('x')]),
            ],
          ),
        ),
      ),
    );
    Color ground(int row) =>
        (tester.widget<Table>(find.byType(Table)).children[row].decoration!
                as BoxDecoration)
            .color!;
    Offset at(String row) => tester.getCenter(
      find.byKey(ValueKey<(String, Object, int)>(('cloudyTableCell', row, 0))),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(at('a'));
    await tester.pumpAndSettle();
    expect(ground(1).a, 1, reason: 'a hovered');
    await mouse.moveTo(at('b'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await mouse.moveTo(at('c'));
    await tester.pump();
    // a's fade out began 61ms ago and is due 120ms after it began
    await tester.pump(const Duration(milliseconds: 60));
    expect(ground(1).a, lessThan(1 / 255), reason: "a's fade ran on its own");
  });

  group('reduced motion keeps what the web keeps', () {
    for (final os in [false, true]) {
      final under = os ? ' (OS flag too)' : '';

      testWidgets('the progress width$under', (tester) async {
        if (os) osRemoveAnimations(tester);
        Widget bar(double v) => _app(
          SizedBox(width: 300, child: CloudyProgress(value: v)),
          reduce: true,
        );
        await tester.pumpWidget(bar(.2));
        await tester.pumpAndSettle();
        final from = _sizes(tester);
        await tester.pumpWidget(bar(.8));
        await tester.pump(const Duration(milliseconds: 130));
        final mid = _sizes(tester);
        await tester.pumpAndSettle();
        _expectRunning(from, mid, _sizes(tester), what: 'size');
      });

      for (final (name, child) in [
        (
          'the card shadow',
          CloudyCard(onTap: () {}, child: const Text('Deploys')),
        ),
        (
          'the swatch border',
          CloudySwatch(
            color: const Color(0xFF7DC4E4),
            onTap: () {},
            semanticLabel: 'Sapphire',
          ),
        ),
      ]) {
        testWidgets('$name$under', (tester) async {
          if (os) osRemoveAnimations(tester);
          await tester.pumpWidget(_app(child, reduce: true));
          await tester.pumpAndSettle();
          final from = _boxes(tester);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          addTearDown(mouse.removePointer);
          await mouse.moveTo(tester.getCenter(find.byWidget(child)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          final mid = _boxes(tester);
          await tester.pumpAndSettle();
          _expectRunning(from, mid, _boxes(tester), what: 'decoration');
        });
      }

      testWidgets('the select option row tint$under', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(
          _app(
            CloudySelect<int>(
              value: 0,
              options: const [
                CloudySelectOption(value: 0, label: 'Production'),
                CloudySelectOption(value: 1, label: 'Staging'),
              ],
              onChanged: (_) {},
              semanticLabel: 'Environment',
            ),
            reduce: true,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Production'));
        await tester.pumpAndSettle();
        final from = _boxes(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.text('Staging')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final mid = _boxes(tester);
        await tester.pumpAndSettle();
        _expectRunning(from, mid, _boxes(tester), what: 'decoration');
      });

      testWidgets('the palette row tint$under', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 600,
              height: 500,
              child: CloudyCommandPalette(
                open: true,
                onOpenChanged: (_) {},
                query: '',
                onQueryChanged: (_) {},
                groups: [
                  CloudyPaletteGroup('Navigate', [
                    CloudyPaletteItem(label: 'Go to logs', onPressed: () {}),
                    CloudyPaletteItem(label: 'Go to deploys', onPressed: () {}),
                  ]),
                ],
              ),
            ),
            reduce: true,
          ),
        );
        await tester.pumpAndSettle();
        final from = _boxes(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final mid = _boxes(tester);
        await tester.pumpAndSettle();
        _expectRunning(from, mid, _boxes(tester), what: 'decoration');
      });
    }
  });
}
