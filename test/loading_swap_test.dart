// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyLoadingSwap and the placeholders it crosses over: nothing jumps when
// the content comes, the list round it keeps its place under a finger, a change
// of mind half way goes on from where it stands, and a screen reader hears the
// wait once.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
        child: child,
      ),
    );

const Key _content = ValueKey('content');
const Key _swap = ValueKey('swap');

/// A swap that waits in [from] and brings [to].
Widget _comes({required bool there, double from = 100, double to = 160}) =>
    CloudyLoadingSwap(
      key: _swap,
      waiting: SizedBox(height: from, child: const CloudySkeleton.line()),
      semanticLabel: 'Loading the list',
      child: there
          ? SizedBox(key: _content, height: to, child: const Text('here'))
          : null,
    );

double _height(WidgetTester tester) => tester.getSize(find.byKey(_swap)).height;

/// A list of 40 rows of 50 with a swap in the place of row [at].
Widget _list({
  required ScrollController scroll,
  required bool there,
  int at = 3,
  double to = 160,
  bool reduce = false,
}) => _app(
  reduce: reduce,
  Material(
    child: ListView(
      controller: scroll,
      children: [
        for (var i = 0; i < 40; i++)
          if (i == at)
            _comes(there: there, to: to)
          else
            SizedBox(key: ValueKey(i), height: 50, child: Text('row $i')),
      ],
    ),
  ),
);

void main() {
  testWidgets('a placeholder line is as tall as the text it stands for, at '
      'every size', (tester) async {
    for (final scale in [1.0, 1.15, 1.3, 2.0]) {
      for (final style in [
        CloudyType.note,
        CloudyType.name,
        CloudyType.figure,
        CloudyType.codeLines,
      ]) {
        await tester.pumpWidget(
          _app(
            scale: scale,
            Column(
              children: [
                Text('Resets', style: style),
                CloudySkeleton.line(style: style, width: 80),
                CloudySkeleton.over(child: Text('Resets', style: style)),
              ],
            ),
          ),
        );
        final text = tester.getSize(find.byType(Text).first);
        final bars = find.byType(CloudySkeleton);
        expect(
          tester.getSize(bars.first).height,
          text.height,
          reason: '$style',
        );
        expect(tester.getSize(bars.last), text);
      }
    }
  });

  testWidgets('the room goes with the content on one spring, and turns round '
      'at its place', (tester) async {
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    expect(_height(tester), 100);
    await tester.pumpWidget(_app(Center(child: _comes(there: true))));
    const step = Duration(milliseconds: 64);
    await tester.pump(step);
    final turn = glideFrom(travelSpring, 0, 1, 0, step);
    expect(_height(tester), closeTo(100 + 60 * turn.at, 0.1));
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    for (var i = 1; i <= 3; i++) {
      await tester.pump(step);
      final at = glideFrom(travelSpring, turn.at, 0, turn.speed, step * i).at;
      expect(_height(tester), closeTo(100 + 60 * at, 0.2), reason: '$i');
    }
    await tester.pumpAndSettle();
    expect(find.byKey(_content), findsNothing);
    await tester.pumpWidget(_app(Center(child: _comes(there: true))));
    await tester.pumpAndSettle();
    expect(find.byType(CloudySkeleton), findsNothing);
    expect(_height(tester), 160);
  });

  testWidgets('content that goes keeps its room for the wait, and what '
      'arrives glides to its own', (tester) async {
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    await tester.pumpWidget(_app(Center(child: _comes(there: true))));
    await tester.pumpAndSettle();
    expect(_height(tester), 160);
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    await tester.pump(const Duration(milliseconds: 64));
    expect(_height(tester), 160);
    await tester.pumpAndSettle();
    expect(_height(tester), 160);
    expect(find.byKey(_content), findsNothing);
    await tester.pumpWidget(_app(Center(child: _comes(there: true, to: 220))));
    const step = Duration(milliseconds: 64);
    await tester.pump(step);
    final at = glideFrom(travelSpring, 0, 1, 0, step).at;
    expect(_height(tester), closeTo(160 + 60 * at, 0.1));
    await tester.pumpAndSettle();
    expect(_height(tester), 220);
  });

  testWidgets('content as tall as its wait lays out nothing on its way', (
    tester,
  ) async {
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    await tester.pumpWidget(_app(Center(child: _comes(there: true, to: 100))));
    expect(await costOf(tester), (builds: 0, layouts: 0));
  });

  testWidgets('a row under a dragging finger stays under it while the content '
      'over it comes', (tester) async {
    final scroll = ScrollController(initialScrollOffset: 20);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_list(scroll: scroll, there: false));
    final row = find.byKey(const ValueKey(8));
    final finger = await tester.startGesture(tester.getCenter(row));
    await finger.moveBy(const Offset(0, -30));
    await finger.moveBy(const Offset(0, -10));
    await tester.pump();
    final held = tester.getCenter(row).dy;
    await tester.pumpWidget(_list(scroll: scroll, there: true));
    var moved = 0.0;
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(const Offset(0, -2));
      moved -= 2;
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        tester.getCenter(row).dy,
        closeTo(held + moved, 0.01),
        reason: 'frame $i',
      );
    }
    expect(_height(tester), 160);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a fling over it goes on at its own speed', (tester) async {
    Future<List<double>> way({required bool comes}) async {
      final scroll = ScrollController(initialScrollOffset: 190);
      await tester.pumpWidget(_list(scroll: scroll, there: false));
      final row = find.byKey(const ValueKey(12));
      await tester.fling(row, const Offset(0, -60), 900);
      await tester.pumpWidget(_list(scroll: scroll, there: comes));
      final places = <double>[];
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        places.add(tester.getCenter(row).dy);
      }
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      scroll.dispose();
      return places;
    }

    final alone = await way(comes: false);
    final together = await way(comes: true);
    for (final (i, place) in together.indexed) {
      expect(place, closeTo(alone[i], 1), reason: 'frame $i');
    }
  });

  testWidgets('with nobody at the list, content over its top edge moves '
      'nothing in sight, under reduced motion too', (tester) async {
    for (final reduce in [false, true]) {
      final scroll = ScrollController(initialScrollOffset: 260);
      await tester.pumpWidget(
        _list(scroll: scroll, there: false, reduce: reduce),
      );
      final row = find.byKey(const ValueKey(10));
      final stands = tester.getCenter(row).dy;
      await tester.pumpWidget(
        _list(scroll: scroll, there: true, reduce: reduce),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getCenter(row).dy, closeTo(stands, 0.01), reason: '$i');
      }
      await tester.pumpWidget(const SizedBox());
      scroll.dispose();
    }
  });

  testWidgets('under reduced motion the room is there at once and the content '
      'fades', (tester) async {
    await tester.pumpWidget(
      _app(Center(child: _comes(there: false)), reduce: true),
    );
    await tester.pumpWidget(
      _app(Center(child: _comes(there: true)), reduce: true),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(_height(tester), 160);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('a reader hears the wait as one status, then the content alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(Center(child: _comes(there: false))));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Loading the list')),
      isSemantics(isLiveRegion: true, label: 'Loading the list'),
    );
    await tester.pumpWidget(_app(Center(child: _comes(there: true))));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.bySemanticsLabel('Loading the list'), findsNothing);
    expect(find.bySemanticsLabel('here'), findsOneWidget);
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('content on its way out takes no tap', (tester) async {
    var taps = 0;
    Widget app({required bool there}) => _app(
      Center(
        child: CloudyLoadingSwap(
          waiting: const SizedBox(height: 100),
          child: there
              ? GestureDetector(
                  onTap: () => taps++,
                  child: const ColoredBox(
                    color: Color(0xFF000000),
                    child: SizedBox(key: _content, width: 200, height: 100),
                  ),
                )
              : null,
        ),
      ),
    );
    await tester.pumpWidget(app(there: true));
    await tester.tap(find.byKey(_content));
    await tester.pumpWidget(app(there: false));
    await tester.pump(const Duration(milliseconds: 32));
    await tester.tapAt(const Offset(400, 300));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });
}
