// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySegmented behaviour pins: semantics, the touch ring, keys, and the
// thumb, which stands at the finger that drags it, picks the word it is let go
// over, and never stays where the app has no pick.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/hit_ring.dart';
import 'helpers/painted.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Center(child: child),
  );
}

CloudySegmented _sample({
  int selectedIndex = 0,
  ValueChanged<int>? onSelected,
  bool autofocus = false,
}) {
  return CloudySegmented(
    segments: const ['7d', '30d', '90d'],
    selectedIndex: selectedIndex,
    onSelected: onSelected ?? (_) {},
    autofocus: autofocus,
  );
}

/// The track, its words and its thumb as one render object.
final Finder _track = find.byWidgetPredicate(
  (w) =>
      w is MultiChildRenderObjectWidget &&
      w.children.firstOrNull is CloudyPressable,
);

/// The thumb as painted: over the track, the last box of all.
Rect _thumb(WidgetTester tester) => boxesOf(tester, _track).last.box.outerRect;

/// The word [i]'s place on the track.
Rect _word(WidgetTester tester, int i) => tester
    .getRect(find.byType(CloudyPress).at(i))
    .shift(-tester.getTopLeft(_track));

void main() {
  testWidgets('each segment announces selected, its label and not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample(selectedIndex: 1)));
    final selected = tester.getSemantics(find.byType(CloudyPress).at(1));
    expect(selected.flagsCollection.isSelected, Tristate.isTrue);
    expect(selected.flagsCollection.isButton, isFalse);
    expect(selected.label, '30d');
    final rest = tester.getSemantics(find.byType(CloudyPress).at(0));
    expect(rest.flagsCollection.isSelected, Tristate.isFalse);
    expect(rest.label, '7d');
    handle.dispose();
  });

  testWidgets('the thumb stands at the finger in every frame, picks the word '
      'it is let go over, and one pick is told once', (tester) async {
    final heard = <int>[];
    var selected = 0;
    var builds = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            builds++;
            return _sample(
              selectedIndex: selected,
              onSelected: (i) {
                heard.add(i);
                setState(() => selected = i);
              },
            );
          },
        ),
      ),
    );
    final start = _thumb(tester).center.dx;
    expect(start, closeTo(_word(tester, 0).center.dx, 1e-9));
    final from = tester.getCenter(find.text('7d'));
    final finger = await tester.startGesture(from);
    for (final way in [2.0, 9.0, 30.0, 71.0, 60.0]) {
      await finger.moveTo(from + Offset(way, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_thumb(tester).center.dx, closeTo(start + way, 1e-6));
    }
    expect(builds, 1, reason: 'a drag builds nothing');
    // Past the last word the finger goes on alone; the thumb waits there.
    await finger.moveTo(from + const Offset(400, 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_thumb(tester).center.dx, closeTo(_word(tester, 2).center.dx, 1e-6));
    expect(heard, isEmpty, reason: 'nothing is picked on the way');
    await finger.up();
    await tester.pumpAndSettle();
    expect(heard, [2]);
    expect(_thumb(tester), _word(tester, 2));
  });

  testWidgets('a drag that begins beside the thumb brings it to the finger and '
      'picks the word under it', (tester) async {
    final heard = <int>[];
    var selected = 2;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => _sample(
            selectedIndex: selected,
            onSelected: (i) {
              heard.add(i);
              setState(() => selected = i);
            },
          ),
        ),
      ),
    );
    final from = tester.getCenter(find.text('7d'));
    final to = tester.getCenter(find.text('30d'));
    final finger = await tester.startGesture(from);
    await finger.moveTo(from + const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveTo(to);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_thumb(tester).center.dx, closeTo(_word(tester, 1).center.dx, 0.05));
    expect(heard, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    expect(heard, [1]);
  });

  testWidgets('a pick the app does not take sends the thumb home', (
    tester,
  ) async {
    final heard = <int>[];
    await tester.pumpWidget(_app(_sample(onSelected: heard.add)));
    await tester.dragFrom(
      tester.getCenter(find.text('7d')),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(heard, [1]);
    expect(_thumb(tester), _word(tester, 0));
  });

  testWidgets('a pick while the thumb is on its way turns it from its place '
      'at its speed', (tester) async {
    late StateSetter set;
    var selected = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _sample(selectedIndex: selected);
          },
        ),
      ),
    );
    final [first, second, _] = [
      for (var i = 0; i < 3; i++) _word(tester, i).center.dx,
    ];
    double at() => (_thumb(tester).center.dx - first) / (second - first);
    set(() => selected = 1);
    await tester.pump();
    const turn = Duration(milliseconds: 70);
    await tester.pump(turn);
    final out = glideFrom(travelSpring, 0, 1, 0, turn);
    expect(at(), closeTo(out.at, 1e-6));
    set(() => selected = 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final back = glideFrom(
      travelSpring,
      out.at,
      0,
      out.speed,
      const Duration(milliseconds: 90),
    );
    expect(at(), closeTo(back.at, 1e-6));
  });

  testWidgets('words too wide for their room move closer, then break over more '
      'lines, and the control fills a width it is made to take', (
    tester,
  ) async {
    Future<List<double>> widths(double? width, {bool tight = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: tight ? width! : 0,
                maxWidth: width ?? double.infinity,
              ),
              child: CloudySegmented(
                segments: const ['On', 'Only while charging', 'Never at night'],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return [for (var i = 0; i < 3; i++) _word(tester, i).width];
    }

    // 9px of it at each side of a word.
    const air = 18;
    bool whole(int i) => !tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(CloudyPress).at(i),
            matching: find.byType(RichText),
          ),
        )
        .didExceedMaxLines;
    final [on, charging, night] = await widths(null);
    final all = on + charging + night;
    final high = tester.getSize(_track).height;
    final close = await widths(all + 6 - 27);
    expect(close, [
      for (final wide in [on, charging, night]) closeTo(wide - 9, 1e-6),
    ]);
    expect(tester.getSize(_track).height, high);
    final short = await widths(260);
    expect(short[0], closeTo(on - air, 1e-3), reason: 'a word stays whole');
    expect(short[2], closeTo(night - air, 1e-3));
    expect(short[1], lessThan(charging - air));
    expect(tester.getSize(_track).width, closeTo(260, 1e-3));
    expect(tester.getSize(_track).height, greaterThan(high));
    expect([whole(0), whole(1), whole(2)], everyElement(isTrue));
    final wide = await widths(700, tight: true);
    expect(wide[0] - on, closeTo(wide[1] - charging, 1e-6));
    expect(tester.getSize(_track).width, 700);
  });

  testWidgets('tapping a segment reports its index', (tester) async {
    var tapped = -1;
    await tester.pumpWidget(_app(_sample(onSelected: (i) => tapped = i)));
    await tester.tap(find.byType(CloudyPress).at(2));
    expect(tapped, 2);
  });

  testWidgets('Enter and Space activate the focused segment', (tester) async {
    var selected = -1;
    await tester.pumpWidget(
      _app(_sample(autofocus: true, onSelected: (i) => selected = i)),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, 0);
  });

  test('a selectedIndex outside the segments throws', () {
    expect(
      () => CloudySegmented(
        segments: const ['a'],
        selectedIndex: 1,
        onSelected: (_) {},
      ),
      throwsAssertionError,
    );
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name}: a segment takes a tap in its touch ring '
        'under the router', (tester) async {
      final picked = <int>[];
      Widget sample() => CloudySegmented(
        segments: const ['Daily', 'Weekly', 'Monthly'],
        selectedIndex: 1,
        onSelected: picked.add,
      );
      final box = find.byType(CloudyPress).first;
      await tester.pumpWidget(_appPlatform(TargetPlatform.macOS, sample()));
      await tester.pumpAndSettle();
      final desktop = tester.getSize(box);
      await expectTouchRing(
        tester,
        platform: platform,
        build: sample,
        box: box,
        size: desktop,
        count: () => picked.length,
      );
      expect(picked, everyElement(0));
    });
  }

  testWidgets("android: a short segment's ring never takes its neighbour's "
      'box', (tester) async {
    int? picked;
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudySegmented(
          segments: const ['1d', '7d', '30d'],
          selectedIndex: 2,
          onSelected: (i) => picked = i,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = tester.getRect(find.byType(CloudyPress).at(0));
    final second = tester.getRect(find.byType(CloudyPress).at(1));
    // Both are under 48 wide and touch: each ring reaches into the other.
    expect(first.width, lessThan(androidTarget));
    expect(second.width, lessThan(androidTarget));
    expect(second.left - first.right, closeTo(0, 0.01));
    for (final (point, owner) in [
      (Offset(first.right - 1, first.center.dy), 0),
      (Offset(second.left + 1, second.center.dy), 1),
      (Offset(first.center.dx, first.top - 1), 0),
    ]) {
      picked = null;
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(picked, owner, reason: '$point');
    }
  });
}
