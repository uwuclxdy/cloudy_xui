// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The two openings: where a page comes from and goes back to, that it turns
// round and follows a finger without a jump, and that what is typed on it
// survives. Every pose is read off the screen: the card is the clip the page
// is seen through, and its way is compared with the closed form.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/os_flags.dart';

const Size _screen = Size(400, 800);
const Duration _frame = Duration(milliseconds: 16);

/// Counts how often its child is laid out.
class _Counted extends SingleChildRenderObjectWidget {
  const _Counted(this.count, {required super.child});

  final void Function() count;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCounted(count);
}

class _RenderCounted extends RenderProxyBox {
  _RenderCounted(this.count);

  final void Function() count;

  @override
  void performLayout() {
    count();
    super.performLayout();
  }
}

class _App extends StatefulWidget {
  const _App({
    this.platform = TargetPlatform.android,
    this.reduce = false,
    this.count,
  });

  final TargetPlatform platform;
  final bool reduce;
  final void Function()? count;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  final ScrollController scroll = ScrollController();
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  List<int> _rows = [for (var i = 0; i < 30; i++) i];
  List<int> get rows => _rows;
  set rows(List<int> value) => setState(() => _rows = value);
  int pushed = 0;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void open(int id) {
    pushed++;
    navigator.currentState!.push(
      CloudyPageRoute<void>(from: id, builder: (_) => _Page(id)),
    );
  }

  Widget _counted(Widget child) =>
      widget.count == null ? child : _Counted(widget.count!, child: child);

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    theme: buildCloudyTheme().copyWith(platform: widget.platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
      child: child!,
    ),
    home: StatefulBuilder(
      builder: (context, _) => CloudyScreen(
        head: Row(
          children: [
            const Spacer(),
            CloudyPressable(
              onPressed: () {
                pushed++;
                Navigator.push(
                  context,
                  CloudyPageRoute<void>(builder: (_) => const _Page(-1)),
                );
              },
              semanticLabel: 'Settings',
              child: const SizedBox.square(dimension: 48),
            ),
          ],
        ),
        body: (context, padding) => _counted(
          ListView(
            controller: scroll,
            padding: padding,
            children: [
              for (final id in rows)
                CloudyBlockRow.pressable(
                  key: ValueKey(id),
                  id: id,
                  minHeight: 80,
                  onPressed: () => open(id),
                  semanticLabel: 'Row $id',
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: CloudyHero(tag: 'name', child: Text('Row $id')),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page(this.id);

  final int id;

  static void Function()? count;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: Row(
      children: [
        CloudyPressable(
          onPressed: () => Navigator.maybePop(context),
          semanticLabel: 'Back',
          child: const SizedBox.square(dimension: 48),
        ),
        CloudyHero(tag: 'name', child: Text('Page $id')),
      ],
    ),
    body: (context, padding) {
      const body = SizedBox.expand();
      return count == null ? body : _Counted(count!, child: body);
    },
    foot: CloudyBlock(
      children: [
        CloudyBlockRow(
          child: Row(
            children: [
              CloudyPressable(
                id: 'attach',
                onPressed: () => Navigator.push(
                  context,
                  CloudyPanelRoute<void>(
                    from: 'attach',
                    semanticLabel: 'Attach',
                    builder: (context) => CloudyBlockRow.pressable(
                      onPressed: () => Navigator.pop(context),
                      semanticLabel: 'Files',
                      child: const Text('Files'),
                    ),
                  ),
                ),
                semanticLabel: 'Attach',
                child: const SizedBox.square(dimension: 40),
              ),
              const Expanded(child: TextField()),
            ],
          ),
        ),
      ],
    ),
  );
}

Future<_AppState> _pump(WidgetTester tester, [_App app = const _App()]) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _screen;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  return tester.state(find.byType(_App));
}

/// The rectangle the moving page is seen through; null when none moves.
Rect? _card(WidgetTester tester) => tester.layers
    .whereType<ClipRRectLayer>()
    .map((l) => l.clipRRect!.outerRect)
    .lastOrNull;

/// Where that lies on the screen, a page a finger holds included.
Rect _cardOnScreen(WidgetTester tester) {
  final card = tester.layers.whereType<ClipRRectLayer>().last;
  final path = <Layer>[card];
  for (var up = card.parent; up != null; up = up.parent) {
    path.add(up);
  }
  final to = Matrix4.identity();
  for (var i = path.length - 1; i > 0; i--) {
    (path[i] as ContainerLayer).applyTransform(path[i - 1], to);
  }
  return MatrixUtils.transformRect(to, card.clipRRect!.outerRect);
}

Finder _row(int id) => find.byKey(ValueKey(id));

/// The ground [row] shows under a finger, which a page grows out of.
Rect _ground(WidgetTester tester, Finder row) =>
    tester.getRect(row).deflate(CloudySpace.loose);

/// How open a page is that grows from [row], by its upper edge.
double _grown(WidgetTester tester, Rect row) =>
    1 - _card(tester)!.top / row.top;

/// How open a page is that comes from the side.
double _slid(WidgetTester tester) => 1 - _card(tester)!.left / _screen.width;

/// Pumps to where an opening is under way, [ms] in from its first frame.
Future<void> _part(WidgetTester tester, [int ms = 80]) async {
  // The framework builds a pushed page out of sight for a frame.
  await tester.pump();
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Expects [read] on the closed form from [from] at [speed] toward [to], frame
/// by frame from the turn on.
Future<void> _expectGlide(
  WidgetTester tester,
  double Function() read, {
  required double from,
  required double speed,
  required double to,
  int frames = 8,
}) async {
  await tester.pump();
  expect(read(), closeTo(from, 0.002), reason: 'the turn itself');
  for (var i = 1; i <= frames; i++) {
    await tester.pump(_frame);
    final at = glideFrom(pageSpring, from, to, speed, _frame * i).at;
    if (at <= 0 || at >= 1) return;
    expect(read(), closeTo(at, 0.002), reason: 'frame $i');
  }
}

/// Expects a page that grew out of a row to go on from [from] at [speed] when
/// it turns, a second, and then only toward [to], never behind the closed form:
/// on the way back it lands in its row before that is there.
Future<void> _expectTurn(
  WidgetTester tester,
  double Function() read, {
  required double from,
  required double speed,
  required double to,
}) async {
  await tester.pump();
  expect(read(), closeTo(from, 0.002), reason: 'the turn itself');
  var last = from;
  for (var i = 1; ; i++) {
    await tester.pump(_frame);
    final at = glideFrom(pageSpring, from, to, speed, _frame * i).at;
    if (at <= 0.02 || at >= 0.98) return;
    final now = read();
    if (i == 1) expect(now, closeTo(at, 0.02), reason: 'at its speed');
    if (to == 0) {
      expect(now, lessThanOrEqualTo(at + 0.002), reason: 'frame $i');
      if (at < 0.12) expect(now, closeTo(0, 0.002), reason: 'landed, $i');
    }
    // A finger that let go fast is still under way when it turns round.
    if (i > 3) {
      expect((now - last) * (to - from), greaterThanOrEqualTo(-1e-6));
    }
    last = now;
  }
}

/// Where an opening from rest stands [ms] in, and its speed.
({double at, double speed}) _opened(int ms) =>
    glideFrom(pageSpring, 0, 1, 0, Duration(milliseconds: ms));

Future<void> _tapBeside(WidgetTester tester) =>
    tester.tapAt(Offset(200, (_card(tester)!.bottom + _screen.height) / 2));

void main() {
  group('a page closes into its row', () {
    // What happens to the list while the page stands open; the row it must end
    // on is read off the list afterwards.
    final cases = <String, void Function(_AppState)>{
      'that stood still': (_) {},
      'that was scrolled': (s) => s.scroll.jumpTo(130),
      'that moved to another place': (s) =>
          s.rows = [9, 8, 7, 6, 2, 5, 4, for (var i = 10; i < 30; i++) i],
      'that was built anew': (s) {
        s.rows = [];
        WidgetsBinding.instance.addPostFrameCallback((_) => s.rows = [1, 2, 3]);
      },
    };
    for (final MapEntry(key: name, value: change) in cases.entries) {
      testWidgets(name, (tester) async {
        final s = await _pump(tester);
        await tester.tap(_row(2));
        await tester.pumpAndSettle();
        expect(find.text('Page 2'), findsOneWidget);
        change(s);
        await tester.pumpAndSettle();
        s.navigator.currentState!.pop();
        await tester.pump();
        late Rect last;
        while (find.text('Page 2').evaluate().isNotEmpty) {
          last = _card(tester) ?? last;
          await tester.pump(_frame);
        }
        final row = _ground(tester, _row(2));
        expect(last.top, closeTo(row.top, 2));
        expect(last.bottom, closeTo(row.bottom, 2));
        expect(_card(tester), isNull);
      });
    }

    testWidgets('that lies half under an edge: into the half in sight', (
      tester,
    ) async {
      final s = await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      // The head is 52 tall, the list starts 8 under it: row 2 stands at
      // 220 to 300, and 200 further up at 20 to 100.
      s.scroll.jumpTo(200);
      s.navigator.currentState!.pop();
      await tester.pump();
      late Rect last;
      while (find.text('Page 2').evaluate().isNotEmpty) {
        last = _card(tester) ?? last;
        await tester.pump(_frame);
      }
      expect(last.top, closeTo(52, 1));
      expect(last.bottom, closeTo(100 - CloudySpace.loose, 2));
    });

    for (final (name, change) in <(String, void Function(_AppState))>[
      ('that is gone', (s) => s.rows = [1, 3]),
      ('that was scrolled just out of sight', (s) => s.scroll.jumpTo(300)),
    ]) {
      testWidgets('$name: it leaves to the side', (tester) async {
        final s = await _pump(tester);
        await tester.tap(_row(2));
        await tester.pumpAndSettle();
        change(s);
        s.navigator.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final card = _card(tester)!;
        expect(card.left, greaterThan(50));
        expect(card.width, closeTo(_screen.width, 0.01));
        expect(card.height, _screen.height);
        await tester.pumpAndSettle();
        expect(find.text('Page 2'), findsNothing);
      });
    }

    testWidgets('that is scrolled while the page is closing', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      s.navigator.currentState!.pop();
      await _part(tester, 60);
      s.scroll.jumpTo(60);
      late Rect last;
      while (find.text('Page 2').evaluate().isNotEmpty) {
        last = _card(tester) ?? last;
        await tester.pump(_frame);
      }
      expect(last.top, closeTo(_ground(tester, _row(2)).top, 2));
    });

    testWidgets('that goes while the page is closing: no jump, no error', (
      tester,
    ) async {
      final s = await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      s.navigator.currentState!.pop();
      await _part(tester, 60);
      final before = _card(tester)!;
      s.rows = [1, 3];
      await tester.pump();
      expect(_card(tester)!.top, closeTo(before.top, 0.5));
      expect(_card(tester)!.bottom, closeTo(before.bottom, 0.5));
      await tester.pumpAndSettle();
      expect(find.text('Page 2'), findsNothing);
    });
  });

  group('while a page closes', () {
    // Every way back ends in the same closing page, one frame old.
    final ways = <String, Future<void> Function(WidgetTester, _AppState)>{
      'by its arrow': (tester, _) => tester.tap(find.bySemanticsLabel('Back')),
      'by a system back': (tester, s) async => s.navigator.currentState!.pop(),
      "by Android's gesture": (tester, _) async {
        await backGesture(tester, 'startBackGesture');
        await backGesture(tester, 'updateBackGestureProgress', progress: 0.2);
        await backGesture(tester, 'commitBackGesture');
      },
    };
    for (final MapEntry(key: way, value: close) in ways.entries) {
      testWidgets('$way, a finger on it scrolls the list below, and the card '
          'still ends on its row', (tester) async {
        final s = await _pump(tester);
        await tester.tap(_row(4));
        await tester.pumpAndSettle();
        await close(tester, s);
        await _part(tester, 60);
        final at = _card(tester)!.center;
        final finger = await tester.startGesture(at);
        await finger.moveBy(const Offset(0, -30));
        await tester.pump(_frame);
        await finger.moveBy(const Offset(0, -100));
        await tester.pump(_frame);
        expect(s.scroll.offset, greaterThan(90));
        late Rect last;
        while (find.text('Page 4').evaluate().isNotEmpty) {
          last = _card(tester) ?? last;
          await tester.pump(_frame);
        }
        await finger.up();
        expect(last.top, closeTo(_ground(tester, _row(4)).top, 2));
        expect(s.pushed, 1);
      });
    }

    testWidgets('a finger beside it presses the row it is on, one on it '
        'presses none', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_row(1));
      await tester.pumpAndSettle();
      s.navigator.currentState!.pop();
      await _part(tester, 200);
      final card = _card(tester)!;
      final beside = tester.getCenter(_row(7));
      expect(card.contains(beside), isFalse);
      final pressed = paints..rrect();
      final onRow = await tester.startGesture(beside);
      await tester.pump(_frame);
      expect(find.byType(CloudyBlockRow).at(7), pressed);
      await onRow.cancel();
      await tester.pumpAndSettle();

      await tester.tap(_row(1));
      await tester.pumpAndSettle();
      s.navigator.currentState!.pop();
      await _part(tester, 60);
      final under = tester.getCenter(_row(4));
      expect(_card(tester)!.contains(under), isTrue);
      final onCard = await tester.startGesture(under);
      await tester.pump(_frame);
      expect(find.byType(CloudyBlockRow).at(4), isNot(pressed));
      await onCard.cancel();
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
    });

    // What the app does to the rows while the card is on its way, and how far
    // that takes the page's row.
    final all = [for (var i = 0; i < 30; i++) i];
    final others = [...all.where((i) => i != 2)];
    final events = <String, List<(List<int>, double)>>{
      'its row moves to another place': [
        ([2, ...others], 160),
      ],
      'a row comes in over it': [
        ([99, ...all], 80),
      ],
      'its row goes': [(others, 0)],
      'its row goes and comes back elsewhere': [
        (others, 0),
        ([...others.take(5), 2, ...others.skip(5)], 240),
      ],
    };
    for (final MapEntry(key: name, value: steps) in events.entries) {
      for (final ms in [60, 160, 260]) {
        testWidgets('and $name after $ms ms, nothing jumps', (tester) async {
          final s = await _pump(tester);
          await tester.tap(_row(2));
          await tester.pumpAndSettle();
          s.navigator.currentState!.pop();
          await _part(tester, ms - 16);
          // Where the card's edges stand, and how much of it shows.
          (double, double, double) drawn() {
            final card = tester.layers.whereType<ClipRRectLayer>().last;
            final whole = card.parent;
            final rect = card.clipRRect!.outerRect;
            return (
              rect.top,
              rect.bottom,
              whole is OpacityLayer ? whole.alpha! / 255 : 1,
            );
          }

          var last = drawn();
          await tester.pump(_frame);
          var now = drawn();
          for (final (rows, far) in steps) {
            s.rows = rows;
            for (var i = 0; i < 4; i++) {
              final (top, bottom, _) = last;
              final (topNow, bottomNow, shown) = last = now;
              await tester.pump(_frame);
              if (_card(tester) == null) return;
              now = drawn();
              // It goes on at its pace, and takes up what the row did over
              // several frames.
              final more = 0.35 * far + 1;
              expect(
                (now.$1 - topNow).abs(),
                lessThan((topNow - top).abs() + more),
              );
              // Its foot goes ahead of its head, so it gathers pace.
              expect(
                (now.$2 - bottomNow).abs(),
                lessThan(1.25 * (bottomNow - bottom).abs() + more),
              );
              expect(now.$3, closeTo(shown, 0.5));
            }
          }
          await tester.pumpAndSettle();
          expect(find.byType(_Page), findsNothing);
        });
      }
    }
  });

  testWidgets('a screen reader finds everything where it stands, after every '
      'move', (tester) async {
    final handle = tester.ensureSemantics();
    final s = await _pump(tester);
    void expectTold(String label) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      var told = node.rect;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        final transform = n.transform;
        if (transform != null) {
          told = MatrixUtils.transformRect(transform, told);
        }
      }
      final drawn = tester.getRect(find.bySemanticsLabel(label));
      expect(
        (told.center - drawn.center).distance,
        lessThan(0.5),
        reason: '$label: told at $told, drawn at $drawn',
      );
    }

    await tester.tap(_row(4));
    await tester.pumpAndSettle();
    expectTold('Back');
    expectTold('Attach');
    await tester.tap(find.bySemanticsLabel('Attach'));
    await tester.pumpAndSettle();
    expectTold('Files');
    s.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expectTold('Attach');
    s.navigator.currentState!.pop();
    await _part(tester, 60);
    await tester.tapAt(_card(tester)!.center);
    await tester.pumpAndSettle();
    expectTold('Back');
    expectTold('Attach');
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expectTold('Back');
    s.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expectTold('Row 4');
    expectTold('Settings');
    handle.dispose();
  });

  group('turned round half way it goes on from its place at its speed:', () {
    testWidgets('a grown page, by back', (tester) async {
      final s = await _pump(tester);
      final row = _ground(tester, _row(2));
      await tester.tap(_row(2));
      await _part(tester);
      final half = _opened(80);
      expect(_grown(tester, row), closeTo(half.at, 0.002));
      s.navigator.currentState!.pop();
      await _expectTurn(
        tester,
        () => _grown(tester, row),
        from: half.at,
        speed: half.speed,
        to: 0,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('a grown page, by a tap beside it', (tester) async {
      await _pump(tester);
      final row = _ground(tester, _row(2));
      await tester.tap(_row(2));
      await _part(tester, 304);
      final half = _opened(304);
      await _tapBeside(tester);
      await _expectTurn(
        tester,
        () => _grown(tester, row),
        from: half.at,
        speed: half.speed,
        to: 0,
      );
      await tester.pumpAndSettle();
      expect(find.text('Page 2'), findsNothing);
    });

    testWidgets('a closing page, by a second tap, its text kept', (
      tester,
    ) async {
      final s = await _pump(tester);
      final row = tester.getRect(_row(2));
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a draft');
      s.navigator.currentState!.pop();
      await _part(tester, 44);
      final before = _grown(tester, row);
      await tester.pump(_frame);
      final from = _grown(tester, row);
      expect(from, inExclusiveRange(0.3, 0.7));
      await tester.tapAt(_card(tester)!.center);
      await _expectTurn(
        tester,
        () => _grown(tester, row),
        from: from,
        speed: (from - before) / 0.016,
        to: 1,
      );
      await tester.pumpAndSettle();
      expect(find.text('Page 2'), findsOneWidget);
      expect(find.text('a draft'), findsOneWidget);
      expect(s.pushed, 2);
      s.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Page 2'), findsNothing);
      expect(s.navigator.currentState!.canPop(), isFalse);
    });

    testWidgets('a page from the side, by its own back and by its opener', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.bySemanticsLabel('Settings'));
      await _part(tester, 304);
      final half = _opened(304);
      expect(_slid(tester), closeTo(half.at, 0.002));
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pump();
      expect(_slid(tester), closeTo(half.at, 0.002));
      await tester.pump(const Duration(milliseconds: 100));
      final gone = glideFrom(
        pageSpring,
        half.at,
        0,
        half.speed,
        const Duration(milliseconds: 100),
      );
      expect(_slid(tester), closeTo(gone.at, 0.002));
      await tester.tapAt(_card(tester)!.centerLeft + const Offset(20, 0));
      await _expectGlide(
        tester,
        () => _slid(tester),
        from: gone.at,
        speed: gone.speed,
        to: 1,
      );
      await tester.pumpAndSettle();
      expect(find.text('Page -1'), findsOneWidget);
    });
  });

  group("Android's back gesture", () {
    testWidgets('holds a page from the side at the finger, gives it back or '
        "lets it go at the finger's speed", (tester) async {
      await _pump(tester);
      double open() => _slid(tester);
      await tester.tap(find.bySemanticsLabel('Settings'));
      await tester.pumpAndSettle();

      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.3);
      expect(open(), closeTo(0.7, 0.002));
      await tester.pump(const Duration(milliseconds: 300));
      expect(open(), closeTo(0.7, 0.002), reason: 'a finger that rests');
      await backGesture(tester, 'cancelBackGesture');
      await _expectGlide(tester, open, from: 0.7, speed: 0, to: 1);
      await tester.pumpAndSettle();
      expect(_card(tester), isNull, reason: 'it stands open again');

      await backGesture(tester, 'startBackGesture');
      for (final progress in [0.1, 0.2, 0.3]) {
        await tester.pump(_frame);
        await backGesture(
          tester,
          'updateBackGestureProgress',
          progress: progress,
        );
      }
      // A tenth of the way in every 16 ms.
      await backGesture(tester, 'commitBackGesture');
      await _expectGlide(
        tester,
        open,
        from: 0.7,
        speed: -0.1 / 0.016,
        to: 0,
        frames: 4,
      );
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
    });

    testWidgets('a grown page only gives under the finger, whole wherever that '
        'is, and is taken hold of again on its way to its place', (
      tester,
    ) async {
      final s = await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      Future<Rect> at(double progress) async {
        await backGesture(
          tester,
          'updateBackGestureProgress',
          progress: progress,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        for (final layer in tester.layers.whereType<OpacityLayer>()) {
          expect(layer.alpha, 255, reason: 'its words stay strong');
        }
        return _cardOnScreen(tester);
      }

      await backGesture(tester, 'startBackGesture');
      final near = await at(0.3);
      final far = await at(0.95);
      // It gives a tenth, and as far aside as leaves 8 px at the far edge.
      expect(near.width, allOf(lessThan(390), greaterThan(far.width)));
      expect(far.width, closeTo(_screen.width * 0.9, 1));
      expect(far.height, closeTo(_screen.height * 0.9, 1));
      expect(far.right, closeTo(_screen.width - 8, 1));

      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(_frame);
      await tester.pump(_frame);
      await tester.pump(_frame);
      final returning = _cardOnScreen(tester);
      expect(returning.width, greaterThan(far.width));
      await backGesture(tester, 'startBackGesture');
      expect(_cardOnScreen(tester).width, closeTo(returning.width, 12));
      expect((await at(0.95)).width, closeTo(far.width, 1));
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(_card(tester), isNull, reason: 'it stands open again');
      expect(s.navigator.currentState!.userGestureInProgress, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a cancelled one leaves the field its focus and its text', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a draft');
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(field.mounted, isTrue);
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(find.text('a draft'), findsOneWidget);
    });

    testWidgets('a page the app closes under the finger goes, and the next '
        'one still opens', (tester) async {
      final s = await _pump(tester);
      await tester.tap(_row(2));
      await tester.pumpAndSettle();
      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      s.navigator.currentState!.pop();
      await tester.pump(_frame);
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
      expect(s.navigator.currentState!.userGestureInProgress, isFalse);
      await tester.tap(_row(3));
      await tester.pumpAndSettle();
      expect(find.text('Page 3'), findsOneWidget);
    });
  });

  testWidgets('the iOS edge swipe takes hold of a grown page and gives it back '
      'or lets it go', (tester) async {
    await _pump(tester, const _App(platform: TargetPlatform.iOS));
    await tester.tap(_row(2));
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(100, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      _cardOnScreen(tester).width,
      inInclusiveRange(_screen.width * 0.9, _screen.width - 10),
    );
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Page 2'), findsOneWidget, reason: 'let go early');

    await tester.flingFrom(const Offset(5, 400), const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Page 2'), findsNothing);
  });

  testWidgets("on iOS a page from the side is Apple's, its edge swipe too", (
    tester,
  ) async {
    await _pump(tester, const _App(platform: TargetPlatform.iOS));
    await tester.tap(find.bySemanticsLabel('Settings'));
    await _part(tester);
    expect(_card(tester), isNull, reason: 'no card of ours');
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(5, 400), const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(_Page), findsNothing);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('under reduced motion pages and menus fade in place on '
        '${platform.name}', (tester) async {
      osRemoveAnimations(tester);
      await _pump(tester, _App(platform: platform, reduce: true));
      double opacity() =>
          tester.layers.whereType<OpacityLayer>().last.alpha! / 255;
      // Half of its 180 ms in, the ground of a page is whole and its words have
      // come a sixth of their way: from 0.4 on, over the last 0.6.
      Future<void> expectFade(
        Rect Function() place, {
        double share = 1 / 6,
      }) async {
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        expect(opacity(), closeTo(share, 0.02), reason: 'half of 180 ms');
        final half = _card(tester);
        await tester.pump(const Duration(milliseconds: 45));
        expect(_card(tester), half, reason: 'nothing travels');
        await tester.pumpAndSettle();
        expect(half, place());
        // A tap in the first 300 ms could be a double tap's second half.
        await tester.pump(const Duration(milliseconds: 300));
      }

      for (final open in [_row(2), find.bySemanticsLabel('Settings')]) {
        await tester.tap(open);
        await expectFade(() => Offset.zero & _screen);
        await backGesture(tester, 'startBackGesture');
        await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
        expect(tester.layers.whereType<OpacityLayer>(), isEmpty);
        await backGesture(tester, 'cancelBackGesture');
        if (open == _row(2)) {
          await tester.tap(find.bySemanticsLabel('Attach'));
          await expectFade(() => _card(tester)!, share: 0.5);
          await tester.tap(find.text('Files'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.bySemanticsLabel('Back'));
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('neither page is laid out again while one grows or closes, and '
      'nothing of ours is built', (tester) async {
    var list = 0;
    var page = 0;
    _Page.count = () => page++;
    addTearDown(() => _Page.count = null);
    final s = await _pump(tester, _App(count: () => list++));
    list = 0;
    await tester.tap(_row(2));
    var frames = 0;
    await _part(tester);
    // Flutter's own one a frame, the route's wrapping.
    final built = <Element>[];
    debugOnRebuildDirtyWidget = (element, _) => built.add(element);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var i = 0; i < 10; i++) {
      await tester.pump(_frame);
    }
    debugOnRebuildDirtyWidget = null;
    expect(built, hasLength(10));
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(_frame);
      frames++;
    }
    expect(frames, greaterThan(10));
    expect((list, page), (0, 1));
    s.navigator.currentState!.pop();
    await tester.pumpAndSettle(_frame);
    expect((list, page), (0, 1));
  });

  testWidgets('a second row tapped while a page closes opens its own page', (
    tester,
  ) async {
    final s = await _pump(tester);
    await tester.tap(_row(1));
    await tester.pumpAndSettle();
    s.navigator.currentState!.pop();
    await _part(tester, 200);
    await tester.tap(_row(7));
    await tester.pumpAndSettle();
    expect(find.text('Page 7'), findsOneWidget);
    s.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.byType(_Page), findsNothing);
  });

  testWidgets('a menu grows out of its button, stays on the screen and leaves '
      'the keyboard to the field under a finger', (tester) async {
    await _pump(tester);
    await tester.tap(_row(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final field = tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode;
    expect(field.hasFocus, isTrue);
    final button = tester.getRect(
      find.ancestor(
        of: find.bySemanticsLabel('Attach'),
        matching: find.byType(CloudyPressable),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Attach'));
    await tester.pump();
    await tester.pump();
    expect(_card(tester)!.center.dx, closeTo(button.center.dx, 1));
    expect(_card(tester)!.height, closeTo(button.height, 2));
    await tester.pumpAndSettle();
    final menu = _card(tester)!;
    expect(menu.left, button.left - 3);
    expect(menu.bottom, button.bottom + 3);
    expect(menu.height, 48 + 12);
    expect(field.hasFocus, isTrue);
    await tester.tapAt(const Offset(300, 100));
    await tester.pumpAndSettle();
    expect(find.text('Files'), findsNothing);
    expect(find.text('Page 2'), findsOneWidget);

    // From the keyboard it takes focus, and Escape gives it back.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.tap(find.bySemanticsLabel('Attach'));
    await tester.pumpAndSettle();
    expect(field.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Files'), findsNothing);
    expect(field.hasFocus, isTrue);
  });

  testWidgets("a page pushed over a tab's own navigator grows out of the row "
      'in the tab', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => Material(
              child: Align(
                alignment: const Alignment(0, 0.25),
                child: CloudyBlockRow.pressable(
                  id: 5,
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).push(
                        CloudyPageRoute<void>(
                          from: 5,
                          builder: (_) => const _Page(5),
                        ),
                      ),
                  semanticLabel: 'Row',
                  child: const Text('Row'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final row = _ground(tester, find.byType(CloudyBlockRow));
    await tester.tap(find.text('Row'));
    await tester.pump();
    await tester.pump();
    expect(_card(tester)!.top, closeTo(row.top, 2));
    expect(_card(tester)!.bottom, closeTo(row.bottom, 2));
    await tester.pumpAndSettle();
  });
}
