// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The fold in a list: it goes on from where it stands when it is turned round,
// and while it opens or shuts the list can be dragged and flung as if nothing
// happened. Where it is measured against a place, the place is the one the
// same finger gives a list in which nothing folds.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/whole_things.dart';

const double _room = 300;
const double _row = 60;
const _frame = Duration(milliseconds: 16);

/// Rows, a fold of 300 that [open] says is open, a row, a second fold of 200,
/// which starts shut, and more rows.
class _List extends StatefulWidget {
  const new({
    required this.open,
    this.before = 3,
    this.after = 30,
    this.reduce = false,
    this.offset = 0,
    this.physics,
    super.key,
  });

  final bool open;
  final int before;
  final int after;
  final bool reduce;
  final double offset;
  final ScrollPhysics? physics;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  late bool open = widget.open;
  bool second = false;
  late final ScrollController scroll = ScrollController(
    initialScrollOffset: widget.offset,
  );

  void set({bool? open, bool? second}) => setState(() {
    this.open = open ?? this.open;
    this.second = second ?? this.second;
  });

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
      child: child!,
    ),
    home: ListView(
      controller: scroll,
      physics: widget.physics,
      children: [
        for (var i = 0; i < widget.before; i++) _Row('over $i'),
        CloudyFold(
          key: const Key('fold'),
          open: open,
          child: const _Counted(child: SizedBox(height: _room)),
        ),
        const _Row('between'),
        CloudyFold(
          key: const Key('second'),
          open: second,
          child: const SizedBox(height: 200),
        ),
        for (var i = 0; i < widget.after; i++) _Row('under $i'),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const new(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => _Counted(
    child: SizedBox(height: _row, child: Text(name)),
  );
}

int _builds = 0;
int _layouts = 0;

/// Counts what a move costs.
class _Counted extends SingleChildRenderObjectWidget {
  const new({required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _RenderCounted();

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      _builds++;
}

class _RenderCounted extends RenderProxyBox {
  @override
  void performLayout() {
    _layouts++;
    super.performLayout();
  }
}

_ListState _state(WidgetTester tester) => tester.state(find.byType(_List));

double _height(WidgetTester tester, [String fold = 'fold']) =>
    tester.getSize(find.byKey(Key(fold))).height;

double _top(WidgetTester tester, String row) =>
    tester.getTopLeft(find.text(row)).dy;

/// Pumps until nothing moves, handing every frame to [each].
Future<void> _run(WidgetTester tester, void Function() each) async {
  for (var i = 0; i < 400 && tester.hasRunningAnimations; i++) {
    await tester.pump(_frame);
    each();
  }
}

/// Scrolls to the end, whose place a list knows only once it is there.
Future<void> _toEnd(WidgetTester tester) async {
  final position = _state(tester).scroll.position;
  for (var i = 0; i < 4; i++) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }
}

void main() {
  testWidgets('it opens on the spring, and shut half way it goes on from its '
      'place at its speed', (tester) async {
    await tester.pumpWidget(const _List(open: false));
    _state(tester).set(open: true);
    await tester.pump();
    var now = (at: 0.0, speed: 0.0);
    for (var i = 1; i <= 6; i++) {
      await tester.pump(_frame);
      now = glideFrom(travelSpring, 0, 1, 0, _frame * i);
      expect(_height(tester), closeTo(_room * now.at, 0.05), reason: '$i in');
    }
    _state(tester).set(open: false);
    await tester.pump();
    for (var i = 1; i <= 12; i++) {
      await tester.pump(_frame);
      final back = glideFrom(travelSpring, now.at, 0, now.speed, _frame * i);
      expect(
        _height(tester),
        closeTo(_room * back.at.clamp(0, 1), 0.05),
        reason: '$i back',
      );
    }
    await tester.pumpAndSettle();
    expect(_height(tester), 0);
  });

  testWidgets('in every frame a thing in the room is whole or not there: as it '
      'opens, is turned round and shuts', (tester) async {
    late StateSetter set;
    var open = false;
    const picture = Key('picture');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: RepaintBoundary(
          key: picture,
          child: Column(
            children: [
              StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CloudyFold(
                    open: open,
                    child: const Column(
                      children: [
                        SizedBox(height: 12),
                        Thing(0),
                        SizedBox(height: 14),
                        Thing(1),
                        SizedBox(height: 14),
                        Thing(2),
                        SizedBox(height: 12),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
    Future<Map<int, int>> go({required bool to, required int frames}) {
      set(() => open = to);
      return expectWholeThings(tester, find.byKey(picture), frames: frames);
    }

    await go(to: true, frames: 6);
    await go(to: false, frames: 3);
    final shown = await go(to: true, frames: 30);
    // They come one after the other, and all of them stay.
    expect(shown[0], greaterThan(shown[1]!));
    expect(shown[1], greaterThan(shown[2]!));
    expect(await thingsSeen(tester, find.byKey(picture)), hasLength(3));
    await go(to: false, frames: 30);
    expect(await thingsSeen(tester, find.byKey(picture)), isEmpty);
  });

  testWidgets('one shuts while another opens, each on its own way', (
    tester,
  ) async {
    await tester.pumpWidget(const _List(open: true));
    _state(tester).set(open: false);
    await tester.pump();
    await tester.pump(_frame * 3);
    _state(tester).set(second: true);
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      await tester.pump(_frame);
      expect(
        _height(tester),
        closeTo(
          _room * glideFrom(travelSpring, 1, 0, 0, _frame * (3 + i)).at,
          0.05,
        ),
      );
      expect(
        _height(tester, 'second'),
        closeTo(200 * glideFrom(travelSpring, 0, 1, 0, _frame * i).at, 0.05),
      );
    }
    await tester.pumpAndSettle();
  });

  testWidgets('a frame of the move builds nothing and lays out no row and '
      'nothing in the room', (tester) async {
    await tester.pumpWidget(const _List(open: true, after: 4));
    _state(tester).set(open: false);
    await tester.pump();
    _builds = 0;
    _layouts = 0;
    var frames = 0;
    await _run(tester, () {
      frames++;
      expect(tester.binding.buildOwner!.debugBuilding, isFalse);
    });
    expect(frames, greaterThan(10));
    expect((builds: _builds, layouts: _layouts), (builds: 0, layouts: 0));
  });

  group('while it shuts,', () {
    // How far down the list the finger lands, so that the list has little, or
    // nothing, to give before its own start.
    for (final (name, offset) in [('its start', 0.0), ('its middle', 150.0)]) {
      for (final physics in const <ScrollPhysics>[
        ClampingScrollPhysics(),
        BouncingScrollPhysics(),
      ]) {
        testWidgets('a row a finger holds stays under it, the list at $name, '
            '${physics.runtimeType}', (tester) async {
          await tester.pumpWidget(
            _List(open: true, offset: offset, physics: physics),
          );
          _state(tester).set(open: false);
          await tester.pump();
          await tester.pump(_frame * 2);
          final finger = await tester.startGesture(
            tester.getCenter(find.text('under 0')),
          );
          // Past the slop, so that the drag has begun.
          await finger.moveBy(const Offset(0, -30));
          await tester.pump(_frame);
          final held = _top(tester, 'under 0');
          var over = _top(tester, 'over 2');
          var rises = false;
          for (var i = 1; i <= 30; i++) {
            await finger.moveBy(const Offset(0, -1));
            await tester.pump(_frame);
            expect(
              _top(tester, 'under 0'),
              closeTo(held - i, 0.5),
              reason: 'frame $i',
            );
            // What is over the room comes down to meet the finger's row, and
            // goes up with the finger once it has: never to and fro.
            final now = _top(tester, 'over 2');
            if (rises) expect(now, lessThanOrEqualTo(over + 0.01));
            rises = rises || now < over - 0.01;
            over = now;
          }
          await finger.up();
          var last = _top(tester, 'under 0');
          await _run(tester, () {
            final now = _top(tester, 'under 0');
            expect((now - last).abs(), lessThan(40), reason: 'it never jumps');
            last = now;
          });
          expect(_height(tester), 0);
          expect(
            _state(tester).scroll.offset,
            greaterThanOrEqualTo(0),
            reason: 'the list rests inside its own ends',
          );
        });
      }
    }

    testWidgets('a finger that rests over it at the end of the list keeps '
        'what it holds', (tester) async {
      await tester.pumpWidget(const _List(open: true, before: 12, after: 2));
      await _toEnd(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('over 11')),
      );
      await finger.moveBy(const Offset(0, 30));
      await tester.pump(_frame);
      final held = _top(tester, 'over 11');
      _state(tester).set(open: false);
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        expect(_top(tester, 'over 11'), closeTo(held, 0.5));
      }
      expect(
        tester.hasRunningAnimations,
        isFalse,
        reason: 'a resting finger costs no frames',
      );
      await finger.up();
      await tester.pumpAndSettle();
      expect(_height(tester), 0);
    });

    testWidgets('a fling under it runs the way it runs in a list where '
        'nothing folds', (tester) async {
      Future<List<double>> path({required bool shuts}) async {
        await tester.pumpWidget(
          _List(key: UniqueKey(), open: true, offset: 200, after: 80),
        );
        await tester.pump();
        if (shuts) _state(tester).set(open: false);
        await tester.pump();
        await tester.fling(find.text('under 1'), const Offset(0, -150), 2000);
        await tester.pump();
        final start = _top(tester, 'under 3');
        final places = <double>[];
        // As long as the row is near enough to be there.
        for (var i = 0; i < 12; i++) {
          await tester.pump(_frame);
          places.add(_top(tester, 'under 3') - start);
        }
        return places;
      }

      final free = await path(shuts: false);
      final folding = await path(shuts: true);
      expect(free.last, lessThan(-150), reason: 'it is a fling');
      for (final (i, place) in free.indexed) {
        expect(folding[i], closeTo(place, 1.5), reason: 'frame $i');
      }
    });

    testWidgets('a fling toward the start is not cut short by the end coming '
        'nearer', (tester) async {
      await tester.pumpWidget(const _List(open: true, before: 40, after: 1));
      await _toEnd(tester);
      final scroll = _state(tester).scroll;
      final start = scroll.offset;
      _state(tester).set(open: false);
      await tester.pump();
      await tester.fling(find.text('over 38'), const Offset(0, 150), 3000);
      await tester.pumpAndSettle();
      // The same fling where nothing folds takes it 1459 px.
      expect(start - scroll.offset, greaterThan(1000));
    });
  });

  testWidgets('out of sight above, it moves nothing that is in sight', (
    tester,
  ) async {
    await tester.pumpWidget(const _List(open: true, offset: 700));
    final before = _top(tester, 'under 6');
    _state(tester).set(open: false);
    await tester.pump();
    await _run(
      tester,
      () => expect(_top(tester, 'under 6'), closeTo(before, 0.5)),
    );
    _state(tester).set(open: true);
    await tester.pump();
    await _run(
      tester,
      () => expect(_top(tester, 'under 6'), closeTo(before, 0.5)),
    );
    expect(_state(tester).scroll.offset, closeTo(700, 0.5));
  });

  testWidgets('in a list that grows upward the row over it keeps its place', (
    tester,
  ) async {
    var open = false;
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return ListView(
              reverse: true,
              children: [
                for (var i = 0; i < 4; i++) _Row('under $i'),
                CloudyFold(open: open, child: const SizedBox(height: 200)),
                for (var i = 0; i < 20; i++) _Row('over $i'),
              ],
            );
          },
        ),
      ),
    );
    final heading = _top(tester, 'over 0');
    for (final next in [true, false]) {
      set(() => open = next);
      await tester.pump();
      await _run(
        tester,
        () => expect(_top(tester, 'over 0'), closeTo(heading, 0.5)),
      );
    }
  });

  testWidgets('under reduced motion the room is there at once and what is in '
      'it fades', (tester) async {
    await tester.pumpWidget(const _List(open: false, reduce: true));
    _state(tester).set(open: true);
    await tester.pump();
    await tester.pump(_frame);
    expect(_height(tester), _room);
    expect(tester.hasRunningAnimations, isTrue, reason: 'it still fades');
    await tester.pumpAndSettle();
    _state(tester).set(open: false);
    await tester.pump();
    await _run(tester, () => expect(_height(tester), isIn([0, _room])));
    expect(_height(tester), 0);
  });

  testWidgets('what is in it is built when it first opens, keeps its state '
      'while shut, and is then out of reach', (tester) async {
    final handle = tester.ensureSemantics();
    var open = false;
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: Column(
            children: [
              StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CloudyFold(open: open, child: const TextField());
                },
              ),
            ],
          ),
        ),
      ),
    );
    final field = find.byType(TextField, skipOffstage: false);
    expect(field, findsNothing);
    set(() => open = true);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'half a word');
    await tester.pump();
    set(() => open = false);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(field, findsOneWidget);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText, skipOffstage: false))
          .focusNode
          .hasFocus,
      isFalse,
    );
    expect(find.bySemanticsLabel('half a word'), findsNothing);
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.value),
      isNot(contains('half a word')),
    );
    set(() => open = true);
    await tester.pumpAndSettle();
    expect(find.text('half a word'), findsOneWidget);
    handle.dispose();
  });
}
