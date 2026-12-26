// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The part a page grows out of: what it may hold, which of several it is, whose
// state the page wears, and what a double tap does to it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyCover, CloudyOpener;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';

const Size _screen = Size(400, 800);
const Duration _frame = Duration(milliseconds: 16);

Rect? _card(WidgetTester tester) => tester.layers
    .whereType<ClipRRectLayer>()
    .map((l) => l.clipRRect!.outerRect)
    .lastOrNull;

Future<void> _run(WidgetTester tester, [int frames = 60]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(_frame);
  }
}

/// A chat that remembers which thing it was made for.
class _Chat extends StatefulWidget {
  const _Chat(this.id);

  final Object id;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  late final Object _madeFor = widget.id;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: Row(
      children: [
        CloudyPressable(
          onPressed: () => Navigator.maybePop(context),
          semanticLabel: 'Back',
          child: const SizedBox.square(dimension: 48),
        ),
        Text('Chat ${widget.id} made for $_madeFor'),
      ],
    ),
    body: (context, padding) => const SizedBox.expand(),
    foot: const TextField(),
  );
}

Widget _row(BuildContext context, Object id, Widget child, {Object? from}) =>
    CloudyBlockRow.pressable(
      key: ValueKey<Object>(id),
      id: id,
      minHeight: 80,
      onPressed: () => Navigator.push(
        context,
        CloudyPageRoute<void>(from: from ?? id, builder: (_) => _Chat(id)),
      ),
      semanticLabel: 'Row $id',
      child: child,
    );

Finder _rowOf(Object id) => find.byKey(ValueKey<Object>(id));

Future<void> _pump(
  WidgetTester tester,
  WidgetBuilder home, {
  TargetPlatform platform = TargetPlatform.android,
  bool reduce = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _screen;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Builder(builder: home),
    ),
  );
}

Widget _empty(BuildContext context, EdgeInsets padding) =>
    const SizedBox.expand();

NavigatorState _navigator(WidgetTester tester) =>
    tester.state(find.byType(Navigator).first);

/// What a row provides for itself, above the row and under the navigator.
class _Shared extends InheritedWidget {
  const _Shared({required super.child});

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Shared>()!.toStringShort();

  @override
  bool updateShouldNotify(_Shared oldWidget) => false;
}

/// Counts its lives, and notes where it is painted.
class _Living extends StatefulWidget {
  const _Living({super.key});

  static int lives = 0;
  static final List<Offset> painted = [];

  @override
  State<_Living> createState() => _LivingState();
}

class _LivingState extends State<_Living> {
  @override
  void initState() {
    super.initState();
    _Living.lives++;
  }

  void again() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      _Spy(key: UniqueKey(), child: Text(_Shared.of(context)));
}

class _Spy extends SingleChildRenderObjectWidget {
  const _Spy({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSpy();
}

class _RenderSpy extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {
    _Living.painted.add(offset);
    super.paint(context, offset);
  }
}

class _Tabs extends StatefulWidget {
  const _Tabs({required this.second});

  final Object second;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  int _at = 0;

  void go(int tab) => setState(() => _at = tab);

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => IndexedStack(
      index: _at,
      children: [
        for (final (i, id) in [5, widget.second].indexed)
          Padding(
            padding: EdgeInsets.only(top: 100.0 + 400 * i),
            child: Align(
              alignment: Alignment.topCenter,
              child: KeyedSubtree(
                key: ValueKey('tab $i'),
                child: _row(context, id, const Text('row')),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Something that draws [part], but for [left] of it.
class _Cover implements CloudyCover {
  _Cover(this.part);

  final CloudyOpener part;
  double left = 1;

  @override
  double leaves(CloudyOpener part) => identical(part, this.part) ? left : 1;

  @override
  bool get takesGround => false;

  @override
  void contentChanged(CloudyOpener part) {}
}

void main() {
  testWidgets('whatever a row holds lives once, and is drawn in the card while '
      'the page goes', (tester) async {
    _Living.lives = 0;
    _Living.painted.clear();
    final key = GlobalKey<_LivingState>();
    final node = FocusNode();
    addTearDown(node.dispose);
    await _pump(
      tester,
      (_) => _Shared(
        child: CloudyScreen(
          body: (context, padding) => ListView(
            padding: padding,
            children: [
              const SizedBox(height: 200),
              _row(
                context,
                2,
                Row(
                  children: [
                    _Living(key: key),
                    InkWell(onTap: () {}, child: const Text('ink')),
                    Expanded(child: TextField(focusNode: node)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final top = tester.getRect(_rowOf(2)).top + CloudySpace.loose;
    final rest = _Living.painted.last.dy;
    final inRow = tester.getTopLeft(find.byType(_Spy)).dy - top;
    await tester.tapAt(tester.getRect(_rowOf(2)).topLeft + const Offset(9, 9));
    await tester.pump();
    await tester.pump();
    await tester.pump(_frame);
    final card = _card(tester)!;
    expect(card.top, lessThan(top - 1));
    expect(_Living.painted.last.dy, closeTo(card.top + inRow, 1));
    await _run(tester);
    expect(find.text('Chat 2 made for 2'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _run(tester);
    expect(key.currentState, isNotNull);
    expect(_Living.lives, 1);
    expect(_Living.painted.last.dy, rest);
    node.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(node.hasFocus, isTrue);
  });

  testWidgets('what something else draws of a row is gone from the row, a '
      'turning mark on its own layer too, and comes back', (tester) async {
    const mark = Key('mark');
    await _pump(
      tester,
      (context) => CloudyScreen(
        body: (context, padding) => Column(
          children: [
            CloudyBlock(
              children: [
                _row(
                  context,
                  1,
                  const RepaintBoundary(
                    key: mark,
                    child: ColoredBox(
                      color: Color(0xFFFF8800),
                      child: SizedBox.square(dimension: 20),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final part = CloudyOpener.byId(1).single;
    bool drawn() => tester.renderObject(find.byKey(mark)).debugLayer!.attached;
    expect(drawn(), isTrue);
    final cover = _Cover(part);
    CloudyOpener.cover(cover);
    addTearDown(() => CloudyOpener.uncover(cover));
    for (final (left, shown) in [(0.0, false), (0.5, true), (1.0, true)]) {
      cover.left = left;
      part.awayChanged();
      await tester.pump();
      expect(drawn(), shown, reason: '$left is left');
      expect(
        find.byType(CloudyBlockRow),
        paints..rrect(color: cloudyMocha.surface1),
        reason: 'the ground stays',
      );
    }
  });

  group('of two parts with one id the page takes the one in sight:', () {
    // The tab the page closes over, and where its card ends.
    for (final (name, second, tab, end) in <(String, Object, int, double?)>[
      ('the tab that is shown', 5, 0, 100),
      ('the other tab, once it is shown', 5, 1, 500),
      ('the side, when the shown tab has none', 6, 1, null),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, (_) => _Tabs(second: second));
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('tab 0')),
            matching: find.text('row'),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(_card(tester)!.top, closeTo(104, 6));
        await _run(tester);
        tester
            .state<_TabsState>(find.byType(_Tabs, skipOffstage: false))
            .go(tab);
        await tester.pump();
        _navigator(tester).pop();
        await tester.pump();
        late Rect last;
        while (find.byType(_Chat).evaluate().isNotEmpty) {
          last = _card(tester) ?? last;
          await tester.pump(_frame);
        }
        if (end == null) {
          expect(last.left, greaterThan(390));
        } else {
          expect(last.top, closeTo(end + 4, 6));
          expect(last.height, closeTo(80 - 2 * CloudySpace.loose, 3));
        }
      });
    }
  });

  group('a button pressed again while its page closes', () {
    Future<String> again(WidgetTester tester, Widget Function(int) page) async {
      var made = 0;
      await _pump(
        tester,
        (context) => CloudyScreen(
          body: (_, _) => const SizedBox.expand(),
          foot: CloudyPressable(
            onPressed: () {
              final id = ++made;
              Navigator.push(
                context,
                CloudyPageRoute<void>(builder: (_) => page(id)),
              );
            },
            semanticLabel: 'New',
            child: const SizedBox(height: 48, width: 200),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('New'));
      await _run(tester);
      await tester.enterText(find.byType(TextField), 'first');
      _navigator(tester).pop();
      await _run(tester, 12);
      final left = _card(tester)!.left;
      await tester.tapAt(const Offset(40, 770));
      await tester.pump();
      expect(_card(tester)!.left, closeTo(left, 1), reason: 'no jump');
      await _run(tester);
      final text = tester.widget<EditableText>(find.byType(EditableText));
      final name = tester.widget<Text>(find.textContaining('Chat')).data;
      return '$name, "${text.controller.text}"';
    }

    testWidgets('opens a new thing clean', (tester) async {
      expect(
        await again(tester, (id) => _Chat('new $id')),
        'Chat new 2 made for new 2, ""',
      );
    });

    testWidgets('brings the same page back as it was', (tester) async {
      expect(
        await again(tester, (_) => const _Chat('settings')),
        'Chat settings made for settings, "first"',
      );
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('the field and its keyboard come back with the page on '
        '${platform.name}', (tester) async {
      await _pump(
        tester,
        (_) => CloudyScreen(
          body: (context, padding) => ListView(
            children: [
              _row(context, 1, const Text('row')),
              CloudyBlockRow.pressable(
                onPressed: () => Navigator.push(
                  context,
                  CloudyPageRoute<void>(builder: (_) => const _Chat('side')),
                ),
                semanticLabel: 'Side',
                child: const Text('side'),
              ),
            ],
          ),
        ),
        platform: platform,
      );
      Future<void> type() async {
        await tester.tap(find.byType(TextField));
        await _run(tester, 3);
        expect(tester.testTextInput.isVisible, isTrue);
      }

      void expectTyping() {
        final field = tester.widget<EditableText>(find.byType(EditableText));
        expect(field.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
      }

      await tester.tap(_rowOf(1));
      await _run(tester);
      await type();
      // The arrow closes it; a tap on the closing card brings it back.
      await tester.tap(find.bySemanticsLabel('Back'));
      await _run(tester, 8);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tapAt(_card(tester)!.center);
      await _run(tester);
      expectTyping();
      _navigator(tester).pop();
      await _run(tester);

      // A swipe that lets a page from the side go back to its place.
      await tester.tap(find.bySemanticsLabel('Side'));
      await _run(tester);
      await type();
      if (platform == TargetPlatform.iOS) {
        final finger = await tester.startGesture(const Offset(5, 400));
        await finger.moveBy(const Offset(30, 0));
        await finger.moveBy(const Offset(60, 0));
        await _run(tester, 20);
        await finger.up();
      } else {
        await backGesture(tester, 'startBackGesture');
        await backGesture(tester, 'updateBackGestureProgress', progress: 0.2);
        await backGesture(tester, 'cancelBackGesture');
      }
      await _run(tester);
      expectTyping();
    });
  }

  group('a double tap', () {
    Widget home(BuildContext context) => CloudyScreen(
      body: (context, padding) => ListView(
        children: [
          const SizedBox(height: 200),
          CloudyBlockRow.pressable(
            onPressed: () => Navigator.push(
              context,
              CloudyPageRoute<void>(builder: (_) => const _Chat('side')),
            ),
            semanticLabel: 'Side',
            child: const Text('side'),
          ),
          _row(context, 1, const Text('row')),
          CloudyBlockRow.pressable(
            id: 'menu',
            onPressed: () => Navigator.push(
              context,
              CloudyPanelRoute<void>(
                from: 'menu',
                semanticLabel: 'Menu',
                builder: (context) => Column(
                  children: [
                    for (final entry in ['one', 'two'])
                      CloudyBlockRow.pressable(
                        onPressed: () => Navigator.pop(context, entry),
                        semanticLabel: entry,
                        child: Text(entry),
                      ),
                  ],
                ),
              ),
            ),
            semanticLabel: 'Menu',
            child: const Text('menu'),
          ),
        ],
      ),
    );

    for (final (name, platform, reduce) in [
      ('android', TargetPlatform.android, false),
      ('iOS', TargetPlatform.iOS, false),
      // A page stands after 180 ms and is gone after 108.
      ('android with reduced motion', TargetPlatform.android, true),
    ]) {
      testWidgets('on whatever opens something opens it, on $name', (
        tester,
      ) async {
        await _pump(tester, home, platform: platform, reduce: reduce);
        for (final (what, opened) in [
          ('side', find.byType(_Chat)),
          ('row', find.byType(_Chat)),
          ('menu', find.text('two')),
        ]) {
          for (final gap in [3, 6, 10, 14, 18]) {
            final at = tester.getTopLeft(find.text(what)) + const Offset(9, 9);
            await tester.tapAt(at);
            await _run(tester, gap);
            await tester.tapAt(at);
            await _run(tester);
            expect(opened, findsOneWidget, reason: '$what, $gap frames');
            _navigator(tester).pop();
            await _run(tester);
          }
        }
      });

      testWidgets('on the back arrow goes back one page, on $name', (
        tester,
      ) async {
        await _pump(tester, home, platform: platform, reduce: reduce);
        for (final gap in [4, 10, 14, 18]) {
          await tester.tap(_rowOf(1));
          await _run(tester);
          _navigator(tester)
              .push(CloudyPageRoute<void>(builder: (_) => const _Chat('over')));
          await _run(tester);
          final arrow = tester.getCenter(find.bySemanticsLabel('Back'));
          await tester.tapAt(arrow);
          await _run(tester, gap);
          await tester.tapAt(arrow + const Offset(6, 6));
          await _run(tester);
          expect(
            find.text('Chat 1 made for 1'),
            findsOneWidget,
            reason: '$gap frames',
          );
          expect(find.textContaining('over'), findsNothing);
          _navigator(tester).pop();
          await _run(tester);
        }
      });
    }

    testWidgets('is no reason to lose a tap beside the arrow', (tester) async {
      for (final reduce in [false, true]) {
        var heard = 0;
        await _pump(
          tester,
          reduce: reduce,
          (context) => CloudyScreen(
            body: (_, _) => ListView(
              children: [
                CloudyBlockRow.pressable(
                  key: UniqueKey(),
                  minHeight: 90,
                  onPressed: () => heard++,
                  semanticLabel: 'Top',
                  child: const Text('top'),
                ),
              ],
            ),
          ),
        );
        _navigator(tester).push(
          CloudyPageRoute<void>(
            builder: (context) => CloudyScreen(
              // As wide as the page, as a bare control in a head is.
              head: CloudyPressable(
                onPressed: () => Navigator.maybePop(context),
                semanticLabel: 'Back',
                child: const SizedBox(height: 48),
              ),
              body: _empty,
            ),
          ),
        );
        await _run(tester);
        const arrow = Offset(28, 28);
        await tester.tapAt(arrow);
        await _run(tester, 10);
        await tester.tapAt(arrow + const Offset(56, 0));
        await _run(tester);
        expect(heard, 1, reason: 'reduced $reduce');
      }
    });
  });

  testWidgets('a menu outlives the button it came from', (tester) async {
    var button = 0;
    late StateSetter replace;
    await _pump(
      tester,
      reduce: true,
      (context) => StatefulBuilder(
        builder: (context, setState) {
          replace = setState;
          return CloudyScreen(
            body: (_, _) => Center(
              child: CloudyPressable(
                key: ValueKey(button),
                id: 'menu',
                onPressed: () => Navigator.push(
                  context,
                  CloudyPanelRoute<void>(
                    from: 'menu',
                    semanticLabel: 'Menu',
                    builder: (_) => const Text('entry'),
                  ),
                ),
                semanticLabel: 'Open',
                child: const SizedBox.square(dimension: 48),
              ),
            ),
          );
        },
      ),
    );
    await tester.tap(find.bySemanticsLabel('Open'));
    await _run(tester);
    _navigator(tester).pop();
    await _run(tester, 2);
    replace(() => button++);
    await tester.pump(_frame);
    await tester.tapAt(const Offset(200, 400));
    await _run(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finger may lift off a page that has closed under it', (
    tester,
  ) async {
    await _pump(tester, (_) => const CloudyScreen(body: _empty));
    _navigator(tester)
        .push(CloudyPageRoute<void>(builder: (_) => const _Chat(1)));
    await _run(tester);
    _navigator(tester).pop();
    await _run(tester, 6);
    final finger = await tester.startGesture(const Offset(390, 300));
    await _run(tester);
    expect(find.byType(_Chat), findsNothing);
    await finger.up();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a from that names no part says so, with both ids', (
    tester,
  ) async {
    final said = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => said.add(message);
    addTearDown(() => debugPrint = print);
    await _pump(
      tester,
      (_) => CloudyScreen(
        body: (context, padding) => ListView(
          children: [
            _row(context, 7, const Text('wrong'), from: '7'),
            _row(context, 8, const Text('right')),
          ],
        ),
      ),
    );
    await tester.tap(find.text('right'));
    await _run(tester);
    _navigator(tester).pop();
    await _run(tester);
    expect(said, isEmpty);
    await tester.tap(find.text('wrong'));
    await _run(tester);
    debugPrint = print;
    expect(said, hasLength(1));
    expect(said.single, contains('the id 7 (String)'));
    expect(said.single, contains('the id 7 (int)'));
  });
}
