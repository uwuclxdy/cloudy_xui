// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How the sheet, the dialog and the question move: out of the row that opened
// them or up from the foot of the screen, turned round half way, opened again
// while they still leave, held and let go by a finger, and over a page that is
// scrolled meanwhile. Every pose is read off the screen and compared with the
// closed form of the spring.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/os_flags.dart';

const Size _screen = Size(400, 800);
const Duration _frame = Duration(milliseconds: 16);

final Finder _sheet = find.byKey(const ValueKey('cloudySheetPane'));
final Finder _dialog = find.byKey(const ValueKey('cloudyModalPanel'));

/// The sheet's top on its half stop, by hand: 0.5556 of the 800 high way, 8
/// off the foot.
const double _half = 800 - 8 - 0.5556 * 800;

/// Counts its builds and its child's layouts.
class _Work {
  int builds = 0;
  int layouts = 0;

  void clear() => builds = layouts = 0;
}

class _Worker extends StatelessWidget {
  const _Worker(this.work, {required this.child});

  final _Work work;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    work.builds++;
    return _Counted(work, child: child);
  }
}

class _Counted extends SingleChildRenderObjectWidget {
  const _Counted(this.work, {required super.child});

  final _Work work;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted(work);
}

class _RenderCounted extends RenderProxyBox {
  _RenderCounted(this.work);

  final _Work work;

  @override
  void performLayout() {
    work.layouts++;
    super.performLayout();
  }
}

class _App extends StatefulWidget {
  const _App({this.reduce = false});

  final bool reduce;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  final ScrollController scroll = ScrollController();
  final List<String> log = [];
  final _Work work = _Work();
  late BuildContext page;
  bool _asks = true;
  void dropRow() => setState(() => _asks = false);
  Brightness _brightness = Brightness.dark;
  void turnLight() => setState(() => _brightness = Brightness.light);
  int entries = 2;
  final ValueNotifier<int> more = ValueNotifier(0);

  @override
  void dispose() {
    scroll.dispose();
    more.dispose();
    super.dispose();
  }

  void ask({Object? from = 'delete'}) => unawaited(
    showCloudyAlert<String>(
      context: page,
      from: from,
      title: 'Delete it?',
      message: 'It cannot come back.',
      actions: const [
        CloudyAlertAction(
          label: 'Keep',
          value: 'keep',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(
          label: 'Delete',
          value: 'delete',
          role: CloudyAlertRole.destructive,
        ),
      ],
    ).then((answer) => log.add('$answer')),
  );

  void openSheet({Object? from}) => unawaited(
    showCloudySheet<void>(
      context: page,
      from: from,
      builder: (context, scroll) => Column(
        children: [
          const CloudySheetHead('Files'),
          const TextField(),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemExtent: 48,
              itemCount: 60,
              itemBuilder: (context, i) => i == 0
                  ? _Worker(work, child: const Text('File 0'))
                  : Text('File $i'),
            ),
          ),
        ],
      ),
    ),
  );

  void openShort() => unawaited(
    showCloudySheet<void>(
      context: page,
      fits: true,
      builder: (context, scroll) => ValueListenableBuilder(
        valueListenable: more,
        builder: (context, more, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                controller: scroll,
                shrinkWrap: true,
                itemExtent: 60,
                children: [for (var i = 0; i < 2 + more; i++) Text('Entry $i')],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
      child: child!,
    ),
    // The app's own theme sits under the navigator, as a page's may.
    home: Theme(
      data: buildCloudyTheme(brightness: _brightness)
          .copyWith(platform: TargetPlatform.android),
      child: Builder(
        builder: (context) {
          page = context;
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (var i = 0; i < 30; i++)
                if (i != 6 || _asks)
                  CloudyBlock(
                    key: ValueKey(i),
                    children: [
                      CloudyBlockRow.pressable(
                        id: i == 6 ? 'delete' : i,
                        minHeight: 80,
                        onPressed: () {
                          log.add('row $i');
                          if (i == 6) ask();
                        },
                        semanticLabel: 'Row $i',
                        child: Text('Row $i'),
                      ),
                    ],
                  ),
            ],
          );
        },
      ),
    ),
  );
}

Future<_AppState> _pump(WidgetTester tester, {bool reduce = false}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _screen;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_App(reduce: reduce));
  return tester.state(find.byType(_App));
}

/// The rectangle a card that grows out of its row is seen through, wider than
/// [over].
Rect? _card(WidgetTester tester, {double over = 100}) => tester.layers
    .whereType<ClipRRectLayer>()
    .map((l) => l.clipRRect!.outerRect)
    .where((r) => r.width > over)
    .firstOrNull;

double _top(WidgetTester tester, [Finder? of]) =>
    tester.getTopLeft(of ?? _sheet).dy;

NavigatorState _navigator(WidgetTester tester) =>
    tester.state(find.byType(Navigator));

/// How much of a card that stands at [rest] is there, by its top.
double _there(double top, [double rest = _half]) => (800 - top) / (800 - rest);

/// The first frame of a pushed route is out of sight, the second starts its
/// clock.
Future<void> _begin(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _expectOn(
  WidgetTester tester,
  double Function() read, {
  required double from,
  required double speed,
  required double to,
  Spring spring = pageSpring,
  double within = 0.002,
  int frames = 10,
}) async {
  for (var i = 1; i <= frames; i++) {
    await tester.pump(_frame);
    final at = glideFrom(spring, from, to, speed, _frame * i).at;
    expect(read(), closeTo(at, within), reason: 'frame $i');
  }
}

void main() {
  group('the question', () {
    testWidgets('grows out of its row, stands over it, and closes back into '
        'the row wherever that is by then', (tester) async {
      final s = await _pump(tester);
      final row = tester.getRect(find.byKey(const ValueKey(6)));
      s.ask();
      await _begin(tester);
      double grown() => _grown(tester, row);
      await _expectOn(
        tester,
        grown,
        from: 0,
        speed: 0,
        to: 1,
        spring: travelSpring,
        within: 0.01,
      );
      await tester.pumpAndSettle();
      // Row 6 stands at 480 to 560, in the lower half: the card keeps its foot.
      final end = tester.getRect(_dialog);
      expect((end.left, end.right, end.bottom), (8, 392, row.bottom));
      expect(_card(tester), isNotNull);

      s.scroll.jumpTo(100);
      _navigator(tester).pop();
      await tester.pump();
      var last = end;
      while (_dialog.evaluate().isNotEmpty) {
        await tester.pump(_frame);
        last = _card(tester) ?? last;
      }
      final moved = row.shift(const Offset(0, -100));
      expect(last.top, closeTo(moved.top, 3));
      expect(last.bottom, closeTo(moved.bottom, 3));
    });

    testWidgets('turned round half way it goes on from its place at its '
        'speed, and asked again while it goes too', (tester) async {
      final s = await _pump(tester);
      final row = tester.getRect(find.byKey(const ValueKey(6)));
      s.ask();
      await _begin(tester);
      double grown() => _grown(tester, row);
      await tester.pump(const Duration(milliseconds: 100));
      final up = glideFrom(
        travelSpring,
        0,
        1,
        0,
        const Duration(milliseconds: 100),
      );
      expect(grown(), closeTo(up.at, 0.01));
      _navigator(tester).pop();
      await tester.pump();
      var last = grown();
      expect(last, closeTo(up.at, 0.01));
      for (var i = 1; i <= 4; i++) {
        await tester.pump(_frame);
        // On its spring, and as it gets away a little ahead of it: by what it
        // does in 42 ms.
        final run = glideFrom(travelSpring, up.at, 0, up.speed, _frame * i);
        final ahead = run.speed < 0 ? run.speed * 0.042 : 0;
        expect(
          grown(),
          inInclusiveRange(run.at + ahead - 0.01, run.at + 0.01),
          reason: 'frame $i',
        );
        last = grown();
      }
      final down = glideFrom(travelSpring, up.at, 0, up.speed, _frame * 4);
      // The page's own row asks again, as a finger does.
      await tester.tapAt(row.topCenter + const Offset(0, 4));
      await _begin(tester);
      expect(_dialog, findsOneWidget);
      await _expectOn(
        tester,
        grown,
        from: last,
        speed: down.speed,
        to: 1,
        spring: travelSpring,
        within: 0.02,
        frames: 5,
      );
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);
      expect(s.log, ['null', 'row 6']);
    });

    testWidgets('a row that goes while its question stands: the question '
        'closes without it', (tester) async {
      final s = await _pump(tester);
      s.ask();
      await tester.pumpAndSettle();
      s.dropRow();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(s.log, ['delete']);
    });

    testWidgets('a row that goes while its question is on its way back: the '
        'question goes on to where the row was', (tester) async {
      final s = await _pump(tester);
      final row = tester.getRect(find.byKey(const ValueKey(6)));
      s.ask();
      await tester.pumpAndSettle();
      _navigator(tester).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      var last = _card(tester)!;
      s.dropRow();
      while (_dialog.evaluate().isNotEmpty) {
        await tester.pump(_frame);
        final card = _card(tester) ?? last;
        expect((card.top - last.top).abs(), lessThan(24));
        last = card;
      }
      expect(last.top, closeTo(row.top, 3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('with no id given it grows out of the row that was pressed, '
        'and out of a menu it goes back to what opened that', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _screen;
      addTearDown(tester.view.reset);
      Future<void> ask(BuildContext context) => showCloudyAlert<bool>(
        context: context,
        title: 'Delete it?',
        actions: const [CloudyAlertAction(label: 'Fine', value: true)],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 300),
                CloudyButton(label: 'Remove', onPressed: () => ask(context)),
                CloudyButton(
                  label: 'More',
                  menu: [
                    for (var i = 0; i < 4; i++)
                      CloudyMenuItem(
                        label: 'Entry $i',
                        onPressed: () => ask(context),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      for (final (button, row) in [('Remove', null), ('More', 'Entry 3')]) {
        final at = tester.getRect(find.widgetWithText(CloudyButton, button));
        await tester.tap(find.text(button));
        await _begin(tester);
        if (row != null) {
          await tester.pumpAndSettle();
          await tester.tap(find.text(row));
          await _begin(tester);
        } else {
          await tester.pump(_frame);
          expect(_card(tester, over: 0)!.left, closeTo(at.left, 3));
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fine'));
        await tester.pump();
        var last = Rect.zero;
        while (_dialog.evaluate().isNotEmpty) {
          last = _card(tester, over: 0) ?? last;
          await tester.pump(_frame);
        }
        expect(last.center.dx, closeTo(at.center.dx, 3), reason: button);
        expect(last.center.dy, closeTo(at.center.dy, 3), reason: button);
      }
    });

    testWidgets('a second tap on an answer that destroys does not answer the '
        'next question in its place until that has stood there for half a '
        'second', (tester) async {
      for (final reduce in [false, true]) {
        for (final gap in [100, 320, 480]) {
          final s = await _pump(tester, reduce: reduce);
          s.log.clear();
          Future<void> ask(String title) => showCloudyAlert<String>(
            context: s.page,
            title: title,
            actions: const [
              CloudyAlertAction(
                label: 'Delete',
                value: 'delete',
                role: CloudyAlertRole.destructive,
              ),
            ],
          ).then((answer) => s.log.add('$title $answer'));
          unawaited(ask('One').then((_) => ask('Two')));
          await tester.pumpAndSettle();
          await tester.pump(CloudyMotion.steady);
          final answer = tester.getCenter(find.text('Delete'));
          await tester.tapAt(answer);
          await tester.pump();
          await tester.pump(Duration(milliseconds: gap));
          await tester.tapAt(answer);
          await tester.pumpAndSettle();
          expect(s.log, ['One delete'], reason: '$gap ms after the first');
          expect(find.text('Two'), findsOneWidget);
          await tester.pump(CloudyMotion.steady);
          await tester.tapAt(answer);
          await tester.pumpAndSettle();
          expect(s.log, ['One delete', 'Two delete']);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('with no row in sight it rises to the foot of the screen', (
      tester,
    ) async {
      final s = await _pump(tester);
      // Just over the top edge: the list still holds it.
      s.scroll.jumpTo(600);
      await tester.pump();
      s.ask();
      await _begin(tester);
      expect(_top(tester, _dialog), 800);
      await tester.pumpAndSettle();
      expect(tester.getRect(_dialog).bottom, 792);
    });

    testWidgets('a double tap on the row asks once and answers nothing; one '
        'on the answer answers once and asks no more', (tester) async {
      for (final reduce in [false, true]) {
        final s = await _pump(tester, reduce: reduce);
        s.log.clear();
        // On its left half, where an answer comes to stand.
        final row =
            tester.getCenter(find.byKey(const ValueKey(6))) -
            const Offset(100, 0);
        await tester.tapAt(row);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        // Where the row was, an answer is on its way.
        await tester.tapAt(row);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(const Offset(200, 20));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(s.log, ['row 6']);
        expect(_dialog, findsOneWidget);

        final answer = tester.getCenter(find.text('Delete'));
        await tester.tapAt(answer);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tapAt(answer);
        await tester.pumpAndSettle();
        expect(s.log, ['row 6', 'delete']);
        expect(_dialog, findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('its move builds and lays out nothing', (tester) async {
      final s = await _pump(tester);
      unawaited(
        showCloudyModal<void>(
          context: s.page,
          from: 'delete',
          builder: (_) =>
              CloudyModal(body: _Worker(s.work, child: const Text('Body'))),
        ),
      );
      await _begin(tester);
      s.work.clear();
      await tester.pumpAndSettle();
      _navigator(tester).pop();
      await tester.pumpAndSettle();
      expect((s.work.builds, s.work.layouts), (0, 0));
    });
  });

  group('the sheet', () {
    testWidgets('a second sheet without an anchor starts at the foot while '
        'the first leaves', (tester) async {
      final s = await _pump(tester)
        ..openSheet();
      await tester.pumpAndSettle();
      _navigator(tester).pop();
      await tester.pump();
      await tester.pump(_frame * 6);
      final leaving = _top(tester);
      expect(leaving, inExclusiveRange(_half, _screen.height));
      s.openSheet();
      await _begin(tester);
      expect(tester.getTopLeft(_sheet.last).dy, _screen.height);
      expect(tester.getTopLeft(_sheet.first).dy, leaving);
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(_half, 0.01));
    });

    testWidgets('a sheet with the same offscreen anchor resumes its spring '
        'when reopened mid-exit', (tester) async {
      final s = await _pump(tester)
        ..openSheet(from: 29);
      await _begin(tester);
      expect(_top(tester), 800);
      await _expectOn(
        tester,
        () => _there(_top(tester)),
        from: 0,
        speed: 0,
        to: 1,
        frames: 6,
      );
      final up = glideFrom(pageSpring, 0, 1, 0, _frame * 6);
      _navigator(tester).pop();
      await tester.pump();
      await _expectOn(
        tester,
        () => _there(_top(tester)),
        from: up.at,
        speed: up.speed,
        to: 0,
        frames: 6,
      );
      final down = glideFrom(pageSpring, up.at, 0, up.speed, _frame * 6);
      s.openSheet(from: 29);
      await _begin(tester);
      expect(_sheet, findsOneWidget);
      await _expectOn(
        tester,
        () => _there(_top(tester)),
        from: down.at,
        speed: down.speed,
        to: 1,
        frames: 6,
        within: 0.01,
      );
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(_half, 0.01));
    });

    testWidgets("a finger's speed goes on into the move, up to the full stop "
        'and down off the screen', (tester) async {
      final s = await _pump(tester)
        ..openSheet();
      await tester.pumpAndSettle();
      final handle = find.byKey(const ValueKey('cloudySheetGrabberPill'));
      Future<double> flick(double way) async {
        final finger = await tester.startGesture(tester.getCenter(handle));
        for (var i = 1; i <= 8; i++) {
          await finger.moveBy(Offset(0, way / 8), timeStamp: _frame * i);
          await tester.pump(_frame);
        }
        await finger.up(timeStamp: _frame * 8);
        await tester.pump();
        return way / 8 / (_frame.inMicroseconds / 1e6);
      }

      final from = _top(tester) - 160;
      final speed = await flick(-160);
      expect(_top(tester), closeTo(from, 0.01));
      for (var i = 1; i <= 20; i++) {
        await tester.pump(_frame);
        final want = glideFrom(landingSpring, from, 0, speed, _frame * i).at;
        expect(_top(tester), closeTo(want, 0.5), reason: 'up, frame $i');
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(_sheet), Offset.zero & _screen);

      // Pressed, it goes down to the other stop on the same spring.
      await tester.tapAt(tester.getCenter(handle));
      await tester.pump();
      for (var i = 1; i <= 20; i++) {
        await tester.pump(_frame);
        final want = glideFrom(landingSpring, 0, _half, 0, _frame * i).at;
        expect(_top(tester), closeTo(want, 0.5), reason: 'down, frame $i');
      }
      await tester.pumpAndSettle();
      final let = _top(tester) + 160;
      final down = await flick(160);
      expect(_top(tester), closeTo(let, 0.01));
      await tester.pump(_frame);
      // What was left of it goes down on its spring from the finger's speed.
      final left = 800 - let;
      final want = glideFrom(pageSpring, 1, 0, -down / left, _frame).at;
      expect(_top(tester), closeTo(800 - left * want, 1));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(s.log, isEmpty);
    });

    testWidgets('while it leaves, the list under it is dragged and flung', (
      tester,
    ) async {
      final s = await _pump(tester)
        ..openSheet();
      await tester.pumpAndSettle();
      _navigator(tester).pop();
      await tester.pump();
      await tester.pump(_frame);
      final finger = await tester.startGesture(const Offset(200, 300));
      await finger.moveBy(const Offset(0, -20));
      var last = _top(tester);
      final before = s.scroll.offset;
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(_frame);
        // Both go on: the list at the finger, the sheet on its way.
        expect(s.scroll.offset, closeTo(before + 10 * (i + 1), 0.01));
        expect(_top(tester), greaterThan(last));
        last = _top(tester);
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(s.scroll.offset, greaterThan(before + 50));
    });

    testWidgets('a finger catches it on its way up', (tester) async {
      final s = await _pump(tester)
        ..openSheet();
      await _begin(tester);
      await tester.pump(const Duration(milliseconds: 100));
      final caught = _top(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('cloudySheetGrabberPill'))),
      );
      await finger.moveBy(const Offset(0, -12));
      await tester.pump(_frame);
      expect(_top(tester), closeTo(caught - 12, 1));
      await tester.pump(const Duration(seconds: 1));
      expect(_top(tester), closeTo(caught - 12, 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(_half, 0.01));
      expect(s.log, isEmpty);
    });

    testWidgets('its way in and out builds and lays out nothing, and between '
        'the stops its rows keep their size', (tester) async {
      final s = await _pump(tester)
        ..openSheet();
      await _begin(tester);
      s.work.clear();
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getCenter(find.byKey(const ValueKey('cloudySheetGrabberPill'))),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_sheet), Offset.zero & _screen);
      // The text stands where it stood: the card ran out round it.
      expect(tester.getTopLeft(find.text('Files')).dx, 20);
      _navigator(tester).pop();
      await tester.pumpAndSettle();
      expect((s.work.builds, s.work.layouts), (0, 0));
    });

    testWidgets('one as high as its entries stands on them, follows a new one, '
        'and with too many has two stops', (tester) async {
      final s = await _pump(tester)
        ..openShort();
      await tester.pumpAndSettle();
      // Two rows of 60 under the 14 of the handle, 8 off the foot.
      expect(
        tester.getRect(_sheet),
        const Rect.fromLTRB(8, 792 - 134, 392, 792),
      );
      s.more.value = 1;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(_top(tester), inExclusiveRange(792 - 194, 792 - 134));
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(792 - 194, 0.01));
      s.more.value = 8;
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(_half, 0.01));
    });

    testWidgets('it follows the theme of the page it was opened from', (
      tester,
    ) async {
      final s = await _pump(tester)
        ..openSheet();
      await tester.pumpAndSettle();
      Color words() => tester.widget<Text>(find.text('Files')).style!.color!;
      expect(words(), cloudyMocha.text);
      s.turnLight();
      await tester.pumpAndSettle();
      expect(words(), cloudyLatte.text);
      expect(find.text('File 0'), findsOneWidget);
    });

    testWidgets('the back gesture holds it; a cancelled one brings it back '
        'with its field and its keyboard', (tester) async {
      (await _pump(tester)).openSheet();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      final field = FocusManager.instance.primaryFocus;
      await backGesture(tester, 'startBackGesture');
      for (final p in [0.2, 0.5, 0.35]) {
        await backGesture(tester, 'updateBackGestureProgress', progress: p);
        expect(_there(_top(tester)), closeTo(1 - p, 1e-6));
      }
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(_half, 0.01));
      expect(FocusManager.instance.primaryFocus, field);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    for (final os in [false, true]) {
      testWidgets('under reduced motion it stands in its place and fades'
          '${os ? ', the OS flag set too' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        final s = await _pump(tester, reduce: true)
          ..openSheet(from: 6);
        await _begin(tester);
        double? alpha() => tester.layers
            .whereType<OpacityLayer>()
            .map((l) => l.alpha! / 255)
            .where((alpha) => alpha < 1)
            .firstOrNull;
        await tester.pump(const Duration(milliseconds: 90));
        expect(_top(tester), closeTo(_half, 0.01));
        expect(alpha(), closeTo(0.5, 0.01));
        await tester.pumpAndSettle();
        _navigator(tester).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 54));
        expect(_top(tester), closeTo(_half, 0.01));
        expect(alpha(), closeTo(0.5, 0.01));
        await tester.pumpAndSettle();
        expect(_sheet, findsNothing);
        expect(s.log, isEmpty);
      });
    }
  });
}

/// The top of the question once open, its foot on [row]'s.
double _end(Rect row) => row.bottom - _tall;

/// How far the question has come out of [row], by its top: that is ahead, its
/// way left being the way left of the spring to the power of one and a half.
double _grown(WidgetTester tester, Rect row) {
  final gone = (row.top - _card(tester)!.top) / (row.top - _end(row));
  return 1 - math.pow(1 - gone, 2 / 3).toDouble();
}

/// How high the question is on the test font: 14 over the title's 22, 6, the
/// message's 22, 16, the answers' 48, 6.
const double _tall = 134;
