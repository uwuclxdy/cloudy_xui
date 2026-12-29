// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyToast and its stack: how it lies on the page, how long each one stays,
// one that turns into another where it stands, its button, a finger and the
// keys, and several that come and go at once, read off the screen frame by
// frame. What they stand over is in toast_clearance_test.dart, the surfaces
// that hold them in toast_hold_test.dart, onLeave in toast_leave_test.dart.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/toast.dart' show cloudyToastTone;
import 'package:cloudy_xui/src/toast_capsule.dart' show RenderCloudyToastSaid;
import 'package:cloudy_xui/src/toast_places.dart' show RenderCloudyToastPlaces;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

const Duration _frame = Duration(milliseconds: 16);
const ValueKey<String> _page = ValueKey('page');

Widget _app({
  Widget? home,
  bool reduceMotion = false,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  TargetPlatform platform = TargetPlatform.android,
  bool stack = true,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(scale),
    ),
    child: Directionality(
      textDirection: direction,
      child: stack ? CloudyToastStack(child: child!) : child!,
    ),
  ),
  home: home ?? const SizedBox.expand(key: _page),
);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_page));

CloudyToastAction _does([VoidCallback? run, String label = 'Undo']) =>
    CloudyToastAction(label: label, onPressed: run ?? () {});

Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

Rect _rect(WidgetTester tester, String title) => tester.getRect(_toast(title));

/// How much of [what] the last frame shows, 0 to 1.
double _shows(WidgetTester tester, Finder what) {
  var share = 1.0;
  var at = tester.renderObject(what);
  while (at.parent != null) {
    if (at case final RenderCloudyToastSaid said) share *= said.seen;
    if (at.parent case final RenderCloudyToastPlaces places) {
      return share * places.seen(at as RenderBox);
    }
    at = at.parent!;
  }
  return 0;
}

/// Checks that no two toasts in sight touch each other, and that none has
/// hopped since [last], which it brings up to date.
void _stands(WidgetTester tester, Map<String, double> last, String when) {
  final seen = [
    for (final title in ['A', 'B', 'C', 'D'])
      if (_toast(title).evaluate().isNotEmpty &&
          _shows(tester, find.text(title)) > 0)
        (title, _rect(tester, title)),
  ];
  for (final (i, (title, rect)) in seen.indexed) {
    if (i > 0) {
      final (over, above) = seen[i - 1];
      expect(
        rect.top - above.bottom,
        greaterThan(4),
        reason: '$title under $over, $when',
      );
    }
    if (last[title] case final before?) {
      // Three together share the way of three places.
      expect((rect.top - before).abs(), lessThan(32), reason: '$title, $when');
    }
  }
  last
    ..clear()
    ..addAll({for (final (title, rect) in seen) title: rect.top});
}

void _window(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('it stands in the middle, as wide as its words and never wider '
      'than the page, its button at the end', (tester) async {
    const long = 'The backup stopped at 03:12. The disk on the server is full.';
    for (final (window, scale, title, message, label, rows) in [
      (const Size(393, 852), 1.0, 'Saved', null, 'Undo', 1),
      (const Size(1280, 800), 1.0, long, null, 'Try again', 1),
      (const Size(393, 852), 1.0, long, null, 'Try again', 2),
      (const Size(393, 852), 1.0, 'Saved', 'To disk', 'Undo', 2),
      (const Size(360, 740), 2.0, long, 'To disk', 'Show all of them', 2),
      (const Size(360, 740), 1.3, 'Donaudampfschifffahrt' * 4, null, 'Undo', 2),
    ]) {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(const SizedBox());
        _window(tester, window);
        await tester.pumpWidget(_app(scale: scale, direction: direction));
        CloudyToast.show(
          _context(tester),
          title: title,
          message: message,
          action: _does(null, label),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final reason = '$title, $window, $direction';
        final toast = _rect(tester, title);
        final button = tester.getRect(find.byType(CloudyPressable));
        final words = tester.getRect(find.text(title));
        expect(toast.center.dx, window.width / 2, reason: reason);
        expect(toast.bottom, window.height - 10, reason: reason);
        // By hand: 12 to each side of a page of at most 568.
        expect(
          toast.width,
          lessThanOrEqualTo(window.width > 568 ? 544 : window.width - 24),
          reason: reason,
        );
        expect(
          direction == TextDirection.ltr
              ? toast.right - button.right
              : button.left - toast.left,
          moreOrLessEquals(6, epsilon: 0.01),
          reason: reason,
        );
        if (rows == 1) {
          expect(toast.height, 48, reason: reason);
          expect(button.center.dy, toast.center.dy, reason: reason);
        } else {
          expect(button.top, greaterThan(words.bottom), reason: reason);
        }
      }
    }
  });

  testWidgets('it stays 5 s, 8 with something to press, and one that stays '
      'until it is told to go', (tester) async {
    await tester.pumpWidget(_app());
    final context = _context(tester);
    CloudyToast.show(context, title: 'plain');
    CloudyToast.show(context, title: 'undo', action: _does());
    final done = CloudyToast.show(context, title: 'runs', stays: true);
    Future<List<String>> at(int ms) async {
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump(const Duration(milliseconds: 1));
      // The longest way out.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      return [
        for (final t in ['plain', 'undo', 'runs'])
          if (find.text(t).evaluate().isNotEmpty) t,
      ];
    }

    await tester.pump();
    expect(await at(4500), ['plain', 'undo', 'runs']);
    expect(await at(200), ['undo', 'runs']);
    expect(await at(2000), ['undo', 'runs']);
    expect(await at(200), ['runs']);
    expect(await at(60000), ['runs']);
    done();
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsNothing);
  });

  testWidgets('the same words wake the toast that is there: one toast, its '
      'time anew, every caller told once', (tester) async {
    await tester.pumpWidget(_app());
    final log = <String>[];
    void show(String who) => CloudyToast.show(
      _context(tester),
      title: 'Could not switch',
      action: _does(() => log.add('$who tries')),
      onLeave: () => log.add('$who left'),
    );
    show('first');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 7));
    final rest = _rect(tester, 'Could not switch');
    show('second');
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(_frame);
    // It nods: up a little, then back into its place.
    expect(_rect(tester, 'Could not switch').top, lessThan(rest.top));
    await tester.pumpAndSettle();
    expect(_rect(tester, 'Could not switch'), rest);
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(log, ['second tries', 'first left', 'second left']);
    // Gone, the same words bring a new one.
    show('third');
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsOneWidget);
  });

  testWidgets('one that runs turns into its result where it stands: never two '
      'texts at once, no letter cut, its time from then on', (tester) async {
    await tester.pumpWidget(_app());
    final left = <String>[];
    VoidCallback show(String title, {bool runs = false}) => CloudyToast.show(
      _context(tester),
      id: 'files',
      title: title,
      running: runs,
      stays: runs,
      action: runs ? null : _does(),
      onLeave: () => left.add(title),
    );
    final stop = show('Sending 3 files', runs: true);
    // Its mark turns for good: nothing settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final foot = _rect(tester, 'Sending 3 files').bottom;
    for (final to in [
      '3 files sent',
      'Two of the three files are still here',
    ]) {
      final from = to.startsWith('3') ? 'Sending 3 files' : '3 files sent';
      show(to);
      await tester.pump();
      final place = tester.getCenter(find.text(to)).dx;
      var width = tester.getSize(find.byType(CloudyToast)).width;
      final widths = <double>{};
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        final toast = tester.getRect(find.byType(CloudyToast));
        expect(toast.bottom, foot);
        expect((toast.width - width).abs(), lessThan(40), reason: 'frame $i');
        width = toast.width;
        widths.add(width);
        final old = find.text(from).evaluate().isEmpty
            ? 0.0
            : _shows(tester, find.text(from));
        final now = _shows(tester, find.text(to));
        expect(old * now, 0, reason: 'frame $i: $old and $now');
        // It comes up straight in its last place.
        expect(tester.getCenter(find.text(to)).dx, closeTo(place, 0.01));
        if (now > 0) {
          final words = tester.getRect(find.text(to));
          expect(words.left, greaterThan(toast.left), reason: 'frame $i');
        }
      }
      expect(widths.length, greaterThan(8), reason: 'the width glides');
      expect(_shows(tester, find.text(to)), 1);
    }
    expect(find.byType(CloudyToast), findsOneWidget);
    // What the first call can take back is over.
    stop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(left, isEmpty);
    await tester.pump(const Duration(milliseconds: 6000));
    expect(left, isEmpty);
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();
    expect(left, [
      'Sending 3 files',
      '3 files sent',
      'Two of the three files are still here',
    ]);
    // Pushed off meanwhile, its result comes as a new one.
    show('Sending 3 files', runs: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.fling(find.byType(CloudyToast), const Offset(80, 0), 1500);
    await tester.pump();
    show('3 files sent');
    await tester.pumpAndSettle();
    expect(_toast('3 files sent'), findsOneWidget);
  });

  testWidgets('its action runs once however often it is tapped, and takes the '
      'toast with it', (tester) async {
    await tester.pumpWidget(_app());
    var undone = 0;
    void show() => CloudyToast.show(
      _context(tester),
      title: 'Deleted',
      action: _does(() => undone++),
    );
    show();
    await tester.pumpAndSettle();
    final at = tester.getCenter(find.text('Undo'));
    await tester.tapAt(at);
    await tester.pump(_frame);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.byType(CloudyToast), findsNothing);

    // A screen reader's taps go past the pointer's way.
    final semantics = tester.ensureSemantics();
    show();
    await tester.pumpAndSettle();
    final undo = find.semantics.byLabel('Undo');
    tester.semantics
      ..tap(undo)
      ..tap(undo);
    await tester.pumpAndSettle();
    expect(undone, 2);
    semantics.dispose();
  });

  testWidgets('a finger holds it and pushes it off to either side: half way '
      'back or let go early it stays', (tester) async {
    _window(tester, const Size(393, 852));
    await tester.pumpWidget(_app());
    var left = 0;
    void show() =>
        CloudyToast.show(_context(tester), title: 'A', onLeave: () => left++);
    show();
    await tester.pumpAndSettle();
    final rest = _rect(tester, 'A');
    Future<TestGesture> push(double by) async {
      final finger = await tester.startGesture(rest.center);
      for (var i = 0; i < 5; i++) {
        await finger.moveBy(Offset(by / 5, 0), timeStamp: _frame * (i + 1) * 4);
        await tester.pump(_frame);
      }
      expect(_rect(tester, 'A').left, closeTo(rest.left + by, 0.01));
      return finger;
    }

    Future<void> letGo(TestGesture finger, {required bool stays}) async {
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up(timeStamp: const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), stays ? findsOneWidget : findsNothing);
      if (stays) expect(_rect(tester, 'A'), rest);
    }

    var finger = await push(60);
    expect(_shows(tester, find.text('A')), lessThan(1));
    // Held past its time it waits.
    await tester.pump(const Duration(seconds: 6));
    expect(left, 0);
    await letGo(finger, stays: true);
    // Far out, and on its way back as the finger lets go.
    finger = await push(180);
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(const Offset(-4, 0), timeStamp: _frame * (20 + i));
      await tester.pump(_frame);
    }
    await finger.up(timeStamp: _frame * 24);
    await tester.pumpAndSettle();
    expect(_rect(tester, 'A'), rest);
    expect(left, 0);
    for (final side in [-1.0, 1.0]) {
      await letGo(await push(150 * side), stays: false);
      show();
      await tester.pumpAndSettle();
      // A flick is short and quick.
      await tester.timedDrag(
        find.text('A'),
        Offset(30 * side, 0),
        const Duration(milliseconds: 40),
        frequency: 120,
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), findsNothing);
      show();
      await tester.pumpAndSettle();
    }
    expect(left, 4);
  });

  testWidgets('the keys: its button takes the focus, which holds its time, and '
      'Escape sends it away', (tester) async {
    await tester.pumpWidget(_app());
    var undone = 0;
    CloudyToast.show(
      _context(tester),
      title: 'Deleted',
      action: _does(() => undone++),
    );
    await tester.pumpAndSettle();
    Focus.of(tester.element(find.text('Undo'))).requestFocus();
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsNothing);
    expect(undone, 0);
  });

  testWidgets('it rises 56 out from behind the edge, its words once they are '
      'clear of it; sent away half way it turns round where it is', (
    tester,
  ) async {
    _window(tester, const Size(393, 852));
    await tester.pumpWidget(_app());
    final drop = CloudyToast.show(_context(tester), title: 'A');
    await tester.pump();
    // The middle, which the growing leaves alone: 48 high, 10 over the edge.
    double middle() => _rect(tester, 'A').center.dy;
    final stood = [middle()];
    expect(stood.first, 818 + 56);
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
      stood.add(middle());
      final words = tester.getRect(find.text('A'));
      if (_shows(tester, find.text('A')) > 0) {
        expect(words.bottom, lessThan(852 + 4), reason: 'frame $i');
      }
    }
    drop();
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
      if (_toast('A').evaluate().isEmpty) break;
      stood.add(middle());
    }
    expect(_toast('A'), findsNothing);
    final top = stood.reduce((a, b) => a < b ? a : b);
    expect(top, lessThan(818 + 30));
    for (var i = 1; i < stood.length; i++) {
      expect((stood[i] - stood[i - 1]).abs(), lessThan(14), reason: '$stood');
    }
  });

  testWidgets('whatever comes and goes at once, no toast in sight lies over '
      'another and none hops', (tester) async {
    _window(tester, const Size(393, 852));
    final drop = <String, VoidCallback>{};
    late BuildContext context;
    void show(String title) => drop[title] = CloudyToast.show(
      context,
      title: title,
      message: title == 'A' ? 'Two lines\nof words' : null,
      stays: true,
    );
    TestGesture? finger;
    final cases = <String, (String, Map<int, FutureOr<void> Function()>)>{
      'three together': (
        '',
        {
          0: () => ['A', 'B', 'C'].forEach(show),
        },
      ),
      'one for another': (
        'A',
        {
          0: () {
            drop['A']!();
            show('B');
          },
        },
      ),
      'one for another that is half gone': (
        'AB',
        {0: () => drop['B']!(), 5: () => show('C')},
      ),
      'one sent away again half way': (
        'A',
        {0: () => show('B'), 6: () => drop['B']!()},
      ),
      'the oldest': ('ABC', {0: () => drop['A']!()}),
      'the middle one, then the last': (
        'ABC',
        {0: () => drop['B']!(), 4: () => drop['C']!()},
      ),
      'a fourth': ('ABC', {0: () => show('D')}),
      'the same words again': ('AB', {0: () => show('B')}),
      'a finger takes the lower one': (
        'AB',
        {
          0: () async =>
              finger = await tester.startGesture(_rect(tester, 'B').center),
          for (var i = 1; i < 9; i++)
            i: () => finger!.moveBy(const Offset(20, 0)),
          9: () => finger!.up(),
        },
      ),
    };
    for (final MapEntry(key: name, value: (up, steps)) in cases.entries) {
      await tester.pumpWidget(_app());
      context = _context(tester);
      up.split('').forEach(show);
      await tester.pumpAndSettle();
      final last = <String, double>{};
      for (var i = 0; i < 50; i++) {
        await steps[i]?.call();
        await tester.pump(_frame);
        _stands(tester, last, '$name, frame $i');
      }
      await tester.pumpAndSettle();
      _stands(tester, last, '$name, at the end');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'three show at a time, and no more than leave a third of the page '
    'free: the oldest goes, every one tells',
    (tester) async {
      _window(tester, const Size(393, 852));
      await tester.pumpWidget(_app());
      final left = <String>[];
      void show(String t, {String? message}) => CloudyToast.show(
        _context(tester),
        title: t,
        message: message,
        onLeave: () => left.add(t),
      );
      List<String> up() => [
        for (final t in [
          'A',
          'B',
          'C',
          'D',
          'N0',
          'N1',
          'N2',
          'N3',
          'N4',
          'N5',
        ])
          if (_toast(t).evaluate().isNotEmpty) t,
      ];
      ['A', 'B', 'C', 'D'].forEach(show);
      await tester.pumpAndSettle();
      expect(up(), ['B', 'C', 'D']);
      for (var i = 0; i < 6; i++) {
        show('N$i');
      }
      await tester.pumpAndSettle();
      expect(up(), ['N3', 'N4', 'N5']);
      expect(left.toSet(), {'A', 'B', 'C', 'D', 'N0', 'N1', 'N2'});
      expect(left, hasLength(7));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(scale: 2));
      show('A', message: 'one two three four five six seven eight ' * 3);
      show('B', message: 'one two three four five six seven eight ' * 3);
      show('C', message: 'one two three four five six seven eight ' * 3);
      await tester.pumpAndSettle();
      expect(up(), ['B', 'C']);
    },
  );

  testWidgets('under reduced motion a toast stands in its place and only '
      'fades', (tester) async {
    _window(tester, const Size(393, 852));
    await tester.pumpWidget(_app(reduceMotion: true));
    final context = _context(tester);
    CloudyToast.show(context, title: 'A');
    await tester.pumpAndSettle();
    final drop = CloudyToast.show(context, title: 'B');
    await tester.pump();
    final a = _rect(tester, 'A');
    final b = _rect(tester, 'B');
    expect(b.bottom, 842);
    expect(a.bottom, b.top - 8);
    final shown = <double>[];
    for (var i = 0; i < 12; i++) {
      await tester.pump(_frame);
      expect((_rect(tester, 'A'), _rect(tester, 'B')), (a, b));
      shown.add(_shows(tester, find.text('B')));
      if (i == 6) drop();
    }
    expect(shown.toSet().length, greaterThan(6), reason: 'it fades: $shown');
    await tester.pumpAndSettle();
    expect(_rect(tester, 'A').bottom, 842);
  });

  testWidgets('a toast over a foreign dialog takes its own taps, and leaves '
      'the page every other', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        home: GestureDetector(
          key: _page,
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
        ),
      ),
    );
    final context = _context(tester);
    var undone = 0;
    CloudyToast.show(context, title: 'A');
    CloudyToast.show(context, title: 'B', action: _does(() => undone++));
    await tester.pumpAndSettle();
    final b = _rect(tester, 'B');
    // Between two toasts, and beside one.
    await tester.tapAt(Offset(400, b.top - 4));
    await tester.tapAt(Offset(b.left - 10, b.center.dy));
    expect(taps, 2);
    showDialog<void>(
      context: context,
      builder: (_) => const Dialog(child: SizedBox(height: 100)),
    ).ignore();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(undone, 1);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('no undecorated text over the navigator', (tester) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(
      _context(tester),
      title: 'Saved',
      message: 'To disk',
      action: _does(),
    );
    await tester.pumpAndSettle();
    for (final text in ['Saved', 'To disk', 'Undo']) {
      final style = tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text(text),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(style.decoration, isNot(TextDecoration.underline));
    }
  });

  testWidgets('show without a stack throws, naming the builder line', (
    tester,
  ) async {
    await tester.pumpWidget(_app(stack: false));
    expect(
      () => CloudyToast.show(_context(tester), title: 'Saved'),
      throwsA(
        isA<FlutterError>().having(
          (e) => e.toString(),
          'message',
          contains('CloudyToastStack(child: child!)'),
        ),
      ),
    );
  });

  testWidgets('a reader hears one status, its button by its name, and can send '
      'it away; what it turns into is heard too', (tester) async {
    final handle = tester.ensureSemantics();
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(platform: platform));
      void show(String title) => CloudyToast.show(
        _context(tester),
        id: 'one',
        title: title,
        message: 'One session',
        dismissLabel: 'Take it away',
        action: _does(),
      );
      show('Deleting');
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('cloudyToastBody'));
      final live = tester.getSemantics(body);
      expect(live.flagsCollection.isLiveRegion, isTrue);
      expect(live.label, 'Deleting\nOne session');
      show('Deleted');
      await tester.pump();
      await tester.pump(_frame);
      expect(tester.getSemantics(body).label, 'Deleted\nOne session');
      await tester.pumpAndSettle();
      final status = live.parent!.getSemanticsData();
      expect(status.role, SemanticsRole.status);
      expect(find.semantics.byLabel('Undo'), findsOne);
      // Android has a name of its own for it.
      expect(status.customSemanticsActionIds ?? [], [
        if (platform == TargetPlatform.iOS)
          CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Take it away'),
          ),
      ]);
      tester.semantics.performAction(
        find.semantics.byAction(SemanticsAction.dismiss),
        SemanticsAction.dismiss,
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), findsNothing);
    }
    handle.dispose();
  });

  test('its words clear 4.5:1 on every ground and its sign 3:1, and the ground '
      'can be told from a row of its own tone', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final variant in CloudyToastVariant.values) {
        final tone = cloudyToastTone(p, variant);
        final row = switch (variant) {
          CloudyToastVariant.info => p.surface1,
          CloudyToastVariant.success => p.successQuiet,
          CloudyToastVariant.warning => p.warningQuiet,
          CloudyToastVariant.danger => p.dangerQuiet,
        };
        expect(contrastRatio(p.text, tone.ground), greaterThan(4.5));
        expect(contrastRatio(p.text2, tone.ground), greaterThan(4.5));
        expect(contrastRatio(p.text, tone.button), greaterThan(4.5));
        expect(contrastRatio(p.text, tone.up), greaterThan(4.5));
        expect(contrastRatio(tone.sign, tone.ground), greaterThan(3));
        expect(contrastRatio(tone.ground, row), greaterThan(1.1));
        expect(contrastRatio(tone.ground, p.bg), greaterThan(1.1));
      }
    }
  });
}
