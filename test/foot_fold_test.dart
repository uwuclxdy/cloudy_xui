// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The foot that floats and folds: whose scroll folds it and what holds it open,
// that nothing in it or under it is lost, and what a press on it does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/composer_keyboard.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Duration _frame = Duration(milliseconds: 16);

/// A list over a foot of a typing box and the tabs, or of the tabs alone.
class _Page extends StatefulWidget {
  const _Page({
    super.key,
    this.hasBox = true,
    this.head,
    this.takes,
    this.box = const _Box(),
    this.round,
    this.body,
  });

  final bool hasBox;
  final Widget? head;

  /// What the list takes of the padding; null for all of it.
  final EdgeInsets Function(EdgeInsets)? takes;
  final _Box box;

  /// What the app puts round the box.
  final Widget Function(Widget box)? round;

  /// The body in place of the list, given the padding.
  final Widget Function(EdgeInsets padding)? body;

  @override
  State<_Page> createState() => _PageState();
}

/// What an app hands its box.
class _Box {
  const _Box({
    this.files = const [],
    this.line,
    this.locked,
    this.sending = false,
    this.stops = false,
  });

  final List<Widget> files;
  final Widget? line;
  final String? locked;
  final bool sending;
  final bool stops;
}

class _PageState extends State<_Page> {
  final CloudyComposerController draft = CloudyComposerController();
  final List<int> tabs = [];
  int? row;
  int rows = 40;
  int built = 0;

  void arrive() => setState(() => rows++);

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Box(:files, :line, :locked, :sending, :stops) = widget.box;
    final bar = CloudyTabBar(
      items: const [
        CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
        CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
      ],
      selectedIndex: 0,
      onSelected: tabs.add,
    );
    final box = CloudyComposer(
      controller: draft,
      hint: 'Start',
      tools: [CloudyComposerTool(label: 'Folder', onPressed: () {})],
      onSend: () {},
      attachments: files,
      line: line,
      locked: locked,
      sending: sending,
      onStop: stops ? () {} : null,
    );
    return CloudyScreen(
      head: widget.head,
      body: (context, padding) =>
          widget.body?.call(padding) ??
          ListView.builder(
            primary: true,
            padding: widget.takes?.call(padding) ?? padding,
            itemCount: rows,
            itemBuilder: (context, i) {
              built++;
              return GestureDetector(
                onTap: () => row = i,
                child: Focus(
                  skipTraversal: true,
                  child: Container(
                    height: 58,
                    color: const Color(0xFF204060),
                    child: Text('row $i'),
                  ),
                ),
              );
            },
          ),
      foot: !widget.hasBox
          ? bar
          : CloudyFoot(children: [widget.round?.call(box) ?? box, bar]),
    );
  }
}

Future<void> _mount(
  WidgetTester tester, [
  Widget page = const _Page(),
  TargetPlatform? platform,
]) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  addTearDown(CloudyKeyboardWatch.debugForget);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}

Future<_PageState> _pump(
  WidgetTester tester, [
  Widget page = const _Page(),
  TargetPlatform? platform,
]) async {
  await _mount(tester, page, platform);
  return tester.state<_PageState>(find.byType(_Page));
}

ScrollPosition _list(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

/// A finger that moves the list by [by], and rests; how wide the box is while
/// it does.
Future<double?> _scroll(
  WidgetTester tester,
  double by, {
  Offset at = const Offset(200, 300),
}) async {
  final finger = await tester.startGesture(at);
  // What a finger moves before the list takes it is none of the list's.
  await finger.moveBy(Offset(0, by.isNegative ? 20 : -20));
  await finger.moveBy(Offset(0, -by));
  await tester.pump(const Duration(milliseconds: 200));
  final wide = _box.evaluate().isEmpty ? null : tester.getSize(_box).width;
  await finger.up();
  await tester.pumpAndSettle();
  return wide;
}

/// What the library reports of [page] once it stands and a finger has scrolled
/// it by [scroll].
Future<List<String>> _reports(
  WidgetTester tester,
  _Page page,
  double scroll,
) async {
  final heard = <String>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) => heard.add('${details.exception}');
  await tester.pumpWidget(const SizedBox());
  await _pump(tester, page);
  if (scroll != 0) {
    await _scroll(tester, scroll, at: const Offset(300, 300));
  }
  FlutterError.onError = before;
  return heard;
}

/// One report, of the last row of a list under the foot.
final Matcher _lastRow = equals([
  allOf(contains('foot'), contains('last row')),
]);

final Finder _box = find.byType(CloudyComposer);

/// Folded the box stands beside the round button.
bool _isFolded(WidgetTester tester) =>
    tester.getTopLeft(_box).dx > 8 && tester.getBottomLeft(_box).dy == 786;

const Offset _button = Offset(38, 756);

void main() {
  testWidgets('it folds as a person scrolls 96 px on and unfolds 96 back, by '
      'whatever they scroll; an app that moves the list does neither', (
    tester,
  ) async {
    final page = await _pump(tester);
    final list = _list(tester);
    final wheel = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(200, 300));
    Future<void> turn(double by) =>
        tester.sendEventToBinding(wheel.scroll(Offset(0, by)));
    Future<void> glide(double to) => list.animateTo(
      to,
      duration: const Duration(milliseconds: 100),
      curve: Curves.linear,
    );
    final steps = <(String, Future<void> Function(), bool)>[
      ('an app glides', () async => glide(300).ignore(), false),
      (
        'and as a mouse clicks a row',
        () async {
          await tester.tapAt(
            const Offset(200, 300),
            kind: PointerDeviceKind.mouse,
          );
          glide(500).ignore();
        },
        false,
      ),
      ('a finger, 90 on', () => _scroll(tester, 90), false),
      ('90 again', () => _scroll(tester, 90), false),
      ('100 on', () => _scroll(tester, 100), true),
      ('90 back', () => _scroll(tester, -90), true),
      ('an app jumps back', () async => list.jumpTo(400), true),
      ('an app glides back', () async => glide(250).ignore(), true),
      ('a row arrives', () async => page.arrive(), true),
      ('100 back', () => _scroll(tester, -100), false),
      ('a step of a wheel', () => turn(50), false),
      ('another', () => turn(50), true),
      ('a step back', () => turn(-50), true),
      ('another back', () => turn(-50), false),
      (
        'a key on',
        () => tester.sendKeyEvent(LogicalKeyboardKey.pageDown),
        true,
      ),
      (
        'a key back',
        () => tester.sendKeyEvent(LogicalKeyboardKey.pageUp),
        false,
      ),
      ('100 on again', () => _scroll(tester, 100), true),
      ('an app goes to the start', () async => list.jumpTo(0), false),
    ];
    for (final (name, act, folded) in steps) {
      await act();
      await tester.pumpAndSettle();
      expect(_isFolded(tester), folded, reason: name);
    }
  });

  testWidgets('before it folds it gives under the scroll: it stands and turns '
      'back with that, and goes home as a finger lifts or a wheel rests', (
    tester,
  ) async {
    await _pump(tester);
    double wide() => tester.getSize(_box).width;
    final finger = await tester.startGesture(const Offset(200, 500));
    await finger.moveBy(const Offset(0, -20));
    for (final (by, now) in [(48.0, 378.0), (-24.0, 381.0), (32.0, 377.0)]) {
      await finger.moveBy(Offset(0, -by));
      await tester.pump();
      expect(wide(), moreOrLessEquals(now), reason: 'moved by $by');
      await tester.pump(const Duration(seconds: 2));
      expect(wide(), moreOrLessEquals(now), reason: 'at rest after $by');
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(wide(), 384);

    final wheel = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(200, 300));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 48)));
    await tester.pump(const Duration(milliseconds: 390));
    expect(wide(), moreOrLessEquals(378));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    expect(wide(), 384);
  });

  testWidgets('a phone on vibrate is asked for one tick as a scroll folds it '
      'and one as a scroll unfolds it, and an iPhone for none', (tester) async {
    const channel = MethodChannel('cloudy_xui');
    final messenger = tester.binding.defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (final (platform, ticks) in [
      (TargetPlatform.android, 1),
      (TargetPlatform.iOS, 0),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _Page(key: ValueKey(platform)), platform);
      final finger = await tester.startGesture(const Offset(200, 500));
      Future<int> askedAfter(double by) async {
        asked.clear();
        await finger.moveBy(Offset(0, -by));
        await tester.pump();
        return asked.where((call) => call == 'impactOnVibrate').length;
      }

      await finger.moveBy(const Offset(0, -20));
      expect(await askedAfter(90), 0, reason: '$platform gives');
      expect(await askedAfter(10), ticks, reason: '$platform folds');
      await tester.pumpAndSettle();
      expect(await askedAfter(-100), ticks, reason: '$platform unfolds');
      await tester.pumpAndSettle();
      expect(await askedAfter(100), ticks);
      await finger.up();
      await tester.pumpAndSettle();
      asked.clear();
      await tester.tapAt(_button);
      await tester.pumpAndSettle();
      expect(_isFolded(tester), isFalse);
      expect(asked, isNot(contains('impactOnVibrate')), reason: 'a press');
    }
  });

  testWidgets(
    'what a person has begun in the box, and what the box has to say, '
    'keeps it open and whole',
    (tester) async {
      for (final (name, box) in [
        ('a file', const _Box(files: [SizedBox(width: 64, height: 64)])),
        ('a line', const _Box(line: CloudyComposerLine('Not sent.'))),
        ('locked', const _Box(locked: 'This phone can only read.')),
        ('sending', const _Box(sending: true)),
        ('an answer runs', const _Box(stops: true)),
      ]) {
        final page = await _pump(tester, _Page(key: ValueKey(name), box: box));
        // A closed box has its files in a pile, in its one row.
        page.draft.close();
        await tester.pumpAndSettle();
        expect(await _scroll(tester, 90), 384, reason: '$name, nothing gives');
        await _scroll(tester, 120);
        expect(_isFolded(tester), isFalse, reason: name);
      }

      final page = await _pump(tester, const _Page(key: ValueKey('words')));
      await _scroll(tester, 120);
      expect(_isFolded(tester), isTrue);
      page.draft.text.text = 'Half a thought';
      await tester.pumpAndSettle();
      expect(_isFolded(tester), isFalse, reason: 'words that come unfold it');
      expect(await _scroll(tester, 90), 384, reason: 'no line breaks anew');
      await _scroll(tester, 120);
      expect(_isFolded(tester), isFalse);
      expect(find.text('Half a thought'), findsOneWidget);
    },
  );

  testWidgets('a box that an app has made narrower keeps every line of its '
      'words, and the button of its own line', (tester) async {
    for (final (name, round) in <(String, Widget Function(Widget))>[
      (
        'beside a button',
        (box) => Row(
          children: [
            Expanded(child: box),
            const SizedBox.square(dimension: 48),
          ],
        ),
      ),
      (
        'at most 300 wide',
        (box) =>
            Center(heightFactor: 1, child: SizedBox(width: 300, child: box)),
      ),
    ]) {
      var again = 0;
      final page = await _pump(
        tester,
        _Page(
          key: ValueKey(name),
          round: round,
          box: _Box(
            line: CloudyComposerLine(
              'Not sent.',
              action: 'Again',
              onAction: () => again++,
            ),
          ),
        ),
      );
      await tester.tap(_box);
      await tester.pumpAndSettle();
      page.draft.text.text = 'Look at the failing build and mend it. ' * 4;
      await tester.pumpAndSettle();
      final words = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      // A space at a line's end may lie outside.
      final end = [
        for (final word in RegExp(r'\S+').allMatches(page.draft.text.text))
          for (final part in words.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          ))
            words.localToGlobal(Offset(part.right, 0)).dx,
      ].reduce(math.max);
      expect(end, lessThan(tester.getRect(_box).right - 8), reason: name);
      await tester.tap(find.text('Again'));
      expect(again, 1, reason: name);
    }
  });

  testWidgets('from folded, one press on the box brings the keyboard, the box '
      'goes only up with it, and the first letters arrive', (tester) async {
    final page = await _pump(tester);
    await _scroll(tester, 120);
    await tester.tapAt(const Offset(200, 756));
    var last = tester.getBottomLeft(_box).dy;
    for (var i = 1; i <= 30; i++) {
      final up = (i * 24.0).clamp(0.0, 300.0);
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      if (i == 2) tester.testTextInput.enterText('Fix');
      await tester.pump(_frame);
      final now = tester.getBottomLeft(_box).dy;
      expect(now, lessThanOrEqualTo(last + 0.01), reason: 'picture $i');
      expect(now, lessThanOrEqualTo(800 - up), reason: 'picture $i');
      last = now;
    }
    expect(last, 800 - 300 - 8);
    expect(tester.getTopLeft(_box).dx, 8);
    expect(page.draft.text.text, 'Fix');
  });

  testWidgets('the last row can be brought clear of the open foot, and of the '
      'keyboard and the box on it', (tester) async {
    for (final (hasBox, keyboard, clear) in [
      (true, 0.0, 800.0 - 14 - 60 - 8 - 52),
      (false, 0.0, 800.0 - 14 - 60),
      (true, 300.0, 800.0 - 300 - 8 - 52),
      (false, 300.0, 800.0 - 300),
    ]) {
      await _pump(
        tester,
        _Page(key: ValueKey((hasBox, keyboard)), hasBox: hasBox),
      );
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      _list(tester).jumpTo(_list(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('row 39')).top + 58,
        clear - 8,
        reason: 'box $hasBox, keyboard $keyboard',
      );
    }
  });

  testWidgets('neither the fold nor a keyboard builds a row', (tester) async {
    final page = await _pump(tester);
    final finger = await tester.startGesture(const Offset(200, 300));
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();
    page.built = 0;
    await tester.pump(_frame * 2);
    expect(tester.getTopLeft(_box).dx, inExclusiveRange(8, 68));
    await tester.pumpAndSettle();
    expect(_isFolded(tester), isTrue);
    await finger.up();
    await tester.tapAt(_button);
    for (var up = 0.0; up <= 300; up += 20) {
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      await tester.pump(_frame);
    }
    await tester.pumpAndSettle();
    expect(page.built, 0);
  });

  testWidgets('the round button shows the tabs and does nothing else; beside '
      'it, in its corner too, a finger has the row', (tester) async {
    final page = await _pump(tester);
    await _scroll(tester, 120);
    for (final beside in const [Offset(11, 737), Offset(64, 760)]) {
      page.row = null;
      await tester.tapAt(beside);
      await tester.pumpAndSettle();
      expect(page.row, isNotNull, reason: '$beside');
      expect(_isFolded(tester), isTrue);
    }
    page.row = null;
    await tester.tapAt(_button);
    await tester.pumpAndSettle();
    expect(_isFolded(tester), isFalse);
    expect((page.row, page.tabs.length, _list(tester).pixels), (null, 0, 120));
  });

  testWidgets('a screen reader finds it open, one that is switched on too', (
    tester,
  ) async {
    await _pump(tester);
    await _scroll(tester, 120);
    expect(_isFolded(tester), isTrue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    expect(_isFolded(tester), isFalse);
    await _scroll(tester, 120);
    expect(_isFolded(tester), isFalse);
  });

  testWidgets('the Tab key that comes to the folded foot opens it on the open '
      'tab, and it stays open while a key is at work in it', (tester) async {
    final page = await _pump(tester);
    await _scroll(tester, 120);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_isFolded(tester), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(page.tabs, [0]);
    await _scroll(tester, 120);
    expect(_isFolded(tester), isFalse);
  });

  testWidgets('a row that a key goes to comes out from under the foot', (
    tester,
  ) async {
    await _pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.shift);
    final row = find.text('row 12');
    expect(tester.getRect(row).top + 58, greaterThan(666));
    Focus.of(tester.element(row)).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(row).top + 58, 666);
  });

  testWidgets('a list that leaves no room for the foot is reported once, by '
      'its last row; one that leaves it in any way is not', (tester) async {
    const bar = CloudyTopBar(title: 'Library');
    for (final (i, (page, found)) in [
      (_Page(takes: (_) => EdgeInsets.zero), _lastRow),
      (_Page(head: bar, takes: (_) => EdgeInsets.zero), _lastRow),
      (_Page(takes: (all) => all.copyWith(bottom: 0)), _lastRow),
      (_Page(takes: (all) => EdgeInsets.only(bottom: all.bottom)), isEmpty),
      (const _Page(), isEmpty),
    ].indexed) {
      expect(await _reports(tester, page, 60), found, reason: 'page $i');
    }
  });

  // Over 1 s, as the next one: every row of the table is a page of its own.
  testWidgets('a list that ignores its padding and hides a row under the foot '
      'is reported once whenever it scrolls and wherever it lies, beside one '
      'that takes it too; one clear of the foot is not', (tester) async {
    ListView rows(int count, {EdgeInsets? padding, bool reverse = false}) =>
        ListView.builder(
          padding: padding ?? EdgeInsets.zero,
          reverse: reverse,
          itemExtent: 58,
          itemCount: count,
          itemBuilder: (context, i) => Text('row $i'),
        );
    Widget nested(EdgeInsets? padding) => NestedScrollView(
      headerSliverBuilder: (context, _) => const [
        SliverToBoxAdapter(child: SizedBox(height: 200)),
      ],
      body: rows(20, padding: padding),
    );
    Widget beside(Widget one, Widget other) => Row(
      children: [
        Expanded(child: other),
        Expanded(child: one),
      ],
    );
    Widget tabs(EdgeInsets all, Widget open) => IndexedStack(
      index: 1,
      children: [
        rows(20, padding: all),
        open,
      ],
    );
    for (final (name, body, scroll, found)
        in <(String, Widget Function(EdgeInsets), double, Matcher)>[
          ('it cannot scroll', (_) => rows(12), 0, _lastRow),
          ('it is short', (_) => rows(5), 0, isEmpty),
          (
            'in a PageView',
            (_) => PageView(children: [rows(40), rows(40)]),
            60,
            _lastRow,
          ),
          ('from its end', (_) => rows(20, reverse: true), 0, _lastRow),
          ('nested', (_) => nested(null), 60, _lastRow),
          ('nested, taken', nested, 3000, isEmpty),
          (
            'with a height',
            (_) => LayoutBuilder(
              builder: (context, room) =>
                  SizedBox(height: room.maxHeight, child: rows(20)),
            ),
            0,
            _lastRow,
          ),
          (
            'beside one that takes it',
            (all) => beside(rows(20), rows(20, padding: all)),
            3000,
            _lastRow,
          ),
          (
            'both take it',
            (all) => beside(rows(20, padding: all), rows(20, padding: all)),
            3000,
            isEmpty,
          ),
          ('the open tab', (all) => tabs(all, rows(20)), 3000, _lastRow),
          (
            'a tab that takes it',
            (all) => tabs(all, rows(20, padding: all)),
            3000,
            isEmpty,
          ),
          (
            'a block that scrolls in a row over the foot',
            (all) => NestedScrollView(
              headerSliverBuilder: (context, _) => const [],
              body: ListView(
                padding: all,
                children: [
                  const SizedBox(height: 560),
                  SizedBox(height: 300, child: rows(5)),
                  const SizedBox(height: 900),
                ],
              ),
            ),
            0,
            isEmpty,
          ),
        ]) {
      expect(
        await _reports(tester, _Page(body: body), scroll),
        found,
        reason: name,
      );
    }
  });

  testWidgets('words or a field in no list that lie under the open foot are '
      'reported once, by what they say or are called', (tester) async {
    Widget foot(Widget last) => Column(children: [const Spacer(), last]);
    final button = CloudyButton(label: 'Sign out', onPressed: () {});
    for (final (name, body, found)
        in <(String, Widget Function(EdgeInsets), String?)>[
          ('a button', (_) => foot(button), 'Sign out'),
          (
            'a page that takes the padding',
            (all) => Padding(padding: all, child: foot(button)),
            null,
          ),
          (
            'under a list that takes it',
            (all) => Column(
              children: [
                Expanded(
                  child: ListView(padding: all, children: const [Text('row')]),
                ),
                button,
              ],
            ),
            'Sign out',
          ),
          (
            'in a page of a PageView',
            (_) => PageView(children: [foot(button)]),
            'Sign out',
          ),
          (
            'a field with a hint',
            (_) => foot(const CloudyInput(placeholder: 'Search')),
            'Search',
          ),
          (
            'a field with a name for a screen reader',
            (_) => foot(const CloudyInput(semanticLabel: 'Address')),
            'Address',
          ),
          (
            'a field whose label is clear of the foot',
            (_) => const Column(
              children: [
                SizedBox(height: 630),
                CloudyField(label: 'Notes', child: CloudyInput()),
              ],
            ),
            'Notes',
          ),
          ('a field nobody named', (_) => foot(const CloudyInput()), null),
          (
            'words behind the page',
            (all) => Stack(
              children: [
                foot(const Text('Library')),
                ListView(padding: all, children: const [Text('row')]),
              ],
            ),
            null,
          ),
          (
            'words under a drawing without any',
            (_) => Stack(
              children: [
                foot(button),
                const Positioned.fill(child: IgnorePointer(child: SizedBox())),
              ],
            ),
            'Sign out',
          ),
          (
            'words that come in from below',
            (_) => TweenAnimationBuilder(
              tween: AlignmentTween(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
              duration: const Duration(milliseconds: 200),
              builder: (context, at, child) =>
                  Align(alignment: at, child: child),
              child: const Text('Library'),
            ),
            null,
          ),
        ]) {
      // A field without a name reports that as well.
      final heard = await _reports(tester, _Page(body: body), 0)
        ..removeWhere((report) => report.contains('has no name'));
      expect(
        heard,
        found == null
            ? isEmpty
            : [allOf(contains('foot'), contains('"$found"'))],
        reason: name,
      );
    }

    // Something in this page always moves: it never comes to rest.
    final heard = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => heard.add('${details.exception}');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: _Page(
          key: const ValueKey('busy'),
          body: (_) => Column(
            children: [
              const CircularProgressIndicator(),
              Expanded(child: foot(button)),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 200; i++) {
      await tester.pump(_frame);
    }
    FlutterError.onError = before;
    expect(heard, [contains('"Sign out"')], reason: 'a busy page');
  });

  testWidgets('a list with a height of its own that fills the page is the '
      "page's list: it folds the foot, and the clock takes it to its start", (
    tester,
  ) async {
    await _pump(
      tester,
      _Page(
        body: (all) => LayoutBuilder(
          builder: (context, room) => SizedBox(
            height: room.maxHeight,
            child: ListView.builder(
              padding: all,
              itemExtent: 58,
              itemCount: 40,
              itemBuilder: (context, i) => Text('row $i'),
            ),
          ),
        ),
      ),
    );
    await _scroll(tester, 120);
    expect(_isFolded(tester), isTrue);
    await _tapClock(tester);
    expect(_list(tester).pixels, 0);
    expect(_isFolded(tester), isFalse);
  });

  testWidgets("a list in a page of an app's own PageView is the page's list: "
      'it folds and unfolds, the clock and the open tab take it to its start, '
      'and a row a key goes to comes out over the foot', (tester) async {
    for (final implicit in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await _mount(tester, _Paged(implicit: implicit));
      final page = tester.state<_PagedState>(find.byType(_Paged));
      await _scroll(tester, 120);
      expect(_isFolded(tester), isTrue, reason: 'fold, implicit $implicit');
      expect(page.first.offset, greaterThan(0));
      await _scroll(tester, -120);
      expect(_isFolded(tester), isFalse, reason: 'unfold, implicit $implicit');
      await _scroll(tester, 120);
      expect(_isFolded(tester), isTrue, reason: 'fold 2, implicit $implicit');
      await _tapClock(tester);
      expect(page.first.offset, 0, reason: 'clock, implicit $implicit');
      expect(_isFolded(tester), isFalse, reason: 'clock, implicit $implicit');
      await _scroll(tester, 120);
      expect(_isFolded(tester), isTrue, reason: 'fold 3, implicit $implicit');
      page.first.animateTo(
        0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.linear,
      );
      await tester.pumpAndSettle();
      expect(page.first.offset, 0, reason: 'first, implicit $implicit');
      expect(_isFolded(tester), isFalse, reason: 'first, implicit $implicit');
      await _scroll(tester, 120);
      expect(_isFolded(tester), isTrue, reason: 'fold 4, implicit $implicit');
      await tester.tapAt(_button);
      await tester.pumpAndSettle();
      expect(_isFolded(tester), isFalse, reason: 'circle, implicit $implicit');
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(page.first.offset, 0, reason: 'tab, implicit $implicit');
      page.first.jumpTo(200);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      final row = find.text('a 14');
      expect(
        tester.getRect(row).bottom,
        greaterThan(666),
        reason: 'focus, implicit $implicit',
      );
      Focus.of(tester.element(row)).requestFocus();
      await tester.pumpAndSettle();
      expect(
        tester.getRect(row).bottom,
        666,
        reason: 'focus, implicit $implicit',
      );
    }
  });

  testWidgets('another tab opens the foot however the app builds the bar or '
      'the foot, and wherever the tab changes from', (tester) async {
    double capsule(WidgetTester tester) =>
        ((tester.renderObject(find.byType(CloudyTabBar)) as dynamic).outline
                as RRect)
            .width;
    for (final kind in [
      'keyed bar',
      'keyed foot',
      'bare bar',
      'swapped foot',
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _mount(tester, _Tabs(kind));
      final page = tester.state<_TabsState>(find.byType(_Tabs));
      await _scroll(tester, 120);
      expect(capsule(tester), 52, reason: 'folded, $kind');
      if (kind != 'bare bar') {
        expect(_isFolded(tester), isTrue, reason: 'folded, $kind');
      }
      page.show(1);
      await tester.pumpAndSettle();
      expect(capsule(tester), greaterThan(60), reason: 'opened, $kind');
      if (kind != 'bare bar' && kind != 'swapped foot') {
        expect(_isFolded(tester), isFalse, reason: 'opened, $kind');
      }
      expect(page.tab, 1, reason: kind);
    }
  });

  testWidgets('tabs the app pads round float and stay open, and the padding '
      'fits what is drawn', (tester) async {
    await _mount(tester, const _Padded());
    final bar = tester.getRect(find.byType(CloudyTabBar));
    final box = tester.getRect(_box);
    expect(box.bottom, lessThan(bar.top));
    await _scroll(tester, 120);
    expect(_list(tester).pixels, greaterThan(0));
    expect(tester.getRect(find.byType(CloudyTabBar)), bar);
    expect(tester.getRect(_box), box);
    _list(tester).jumpTo(_list(tester).maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('row 39')).bottom, box.top - 8);
  });

  testWidgets('a block that scrolls in itself neither folds the foot nor is '
      'reported', (tester) async {
    for (final (i, kind) in ['a log', 'a list of its own height'].indexed) {
      final heard = <String>[];
      final before = FlutterError.onError;
      FlutterError.onError = (details) => heard.add('${details.exception}');
      await tester.pumpWidget(const SizedBox());
      await _mount(tester, _Blocks(kind));
      await _scroll(tester, 120, at: const Offset(200, 250));
      FlutterError.onError = before;
      expect(_isFolded(tester), isFalse, reason: 'block $kind');
      expect(heard, isEmpty, reason: 'block $kind reported $i');
    }
  });

  testWidgets("a block over the page's list neither folds nor unfolds the "
      'foot', (tester) async {
    final heard = <String>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => heard.add('${details.exception}');
    await _mount(tester, const _Blocks('over a list'));
    await _scroll(tester, 120, at: const Offset(200, 650));
    expect(_isFolded(tester), isTrue, reason: 'the page list folds it');
    await _scroll(tester, -120, at: const Offset(200, 250));
    await tester.pumpAndSettle();
    FlutterError.onError = before;
    expect(_isFolded(tester), isTrue, reason: 'the block leaves it folded');
    expect(heard, isEmpty);
    await tester.tapAt(_button);
    await tester.pumpAndSettle();
    expect(_isFolded(tester), isFalse);
    await _scroll(tester, 120, at: const Offset(200, 250));
    expect(_isFolded(tester), isFalse, reason: 'the block does not fold it');
  });
}

Future<void> _tapClock(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.statusBar.name,
    SystemChannels.statusBar.codec.encodeMethodCall(
      const MethodCall('handleScrollToTop'),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

/// Two pages of lists in an app's own PageView.
class _Paged extends StatefulWidget {
  const _Paged({required this.implicit});
  final bool implicit;

  @override
  State<_Paged> createState() => _PagedState();
}

class _PagedState extends State<_Paged> {
  final CloudyComposerController draft = CloudyComposerController();
  final PageController pages = PageController();
  final ScrollController first = ScrollController();
  final ScrollController second = ScrollController();

  @override
  void dispose() {
    draft.dispose();
    pages.dispose();
    first.dispose();
    second.dispose();
    super.dispose();
  }

  Widget _list(String tag, ScrollController scroll, EdgeInsets padding) =>
      ListView.builder(
        controller: scroll,
        padding: padding,
        itemExtent: 58,
        itemCount: 40,
        itemBuilder: (context, i) => Focus(
          canRequestFocus: true,
          child: ColoredBox(
            color: const Color(0xFF204060),
            child: Text('$tag $i'),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => PageView(
      controller: pages,
      allowImplicitScrolling: widget.implicit,
      children: [_list('a', first, padding), _list('b', second, padding)],
    ),
    foot: CloudyFoot(
      children: [
        CloudyComposer(controller: draft, hint: 'Start', onSend: () {}),
        CloudyTabBar(
          items: const [
            CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
            CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
          ],
          selectedIndex: 0,
          onSelected: (i) {
            if (i == 0) {
              first.animateTo(
                0,
                duration: const Duration(milliseconds: 100),
                curve: Curves.linear,
              );
            }
          },
        ),
      ],
    ),
  );
}

/// A page whose bar or whole foot is built anew on each tab.
class _Tabs extends StatefulWidget {
  const _Tabs(this.kind);
  final String kind;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  final List<CloudyComposerController> drafts = [
    CloudyComposerController(),
    CloudyComposerController(),
  ];
  final ScrollController scroll = ScrollController();
  int tab = 0;

  void show(int to) => setState(() => tab = to);

  @override
  void dispose() {
    for (final draft in drafts) {
      draft.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  CloudyTabBar _bar({Key? key}) => CloudyTabBar(
    key: key,
    items: const [
      CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
      CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
    ],
    selectedIndex: tab,
    onSelected: show,
  );

  @override
  Widget build(BuildContext context) {
    final box = CloudyComposer(
      key: ValueKey(tab),
      controller: drafts[tab],
      hint: 'Start',
      onSend: () {},
    );
    return CloudyScreen(
      body: (context, padding) => ListView.builder(
        controller: scroll,
        padding: padding,
        itemExtent: 58,
        itemCount: 40,
        itemBuilder: (context, i) => Text('row $i'),
      ),
      foot: switch (widget.kind) {
        'keyed bar' => CloudyFoot(
          children: [
            box,
            _bar(key: ValueKey(tab)),
          ],
        ),
        'keyed foot' => CloudyFoot(key: ValueKey(tab), children: [box, _bar()]),
        'bare bar' => _bar(key: ValueKey(tab)),
        _ =>
          tab == 0
              ? CloudyFoot(children: [box, _bar()])
              : _bar(key: const ValueKey('alone')),
      },
    );
  }
}

/// A foot whose tabs the app pads round.
class _Padded extends StatefulWidget {
  const _Padded();

  @override
  State<_Padded> createState() => _PaddedState();
}

class _PaddedState extends State<_Padded> {
  final CloudyComposerController draft = CloudyComposerController();

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => ListView.builder(
      padding: padding,
      itemExtent: 58,
      itemCount: 40,
      itemBuilder: (context, i) => Text('row $i'),
    ),
    foot: CloudyFoot(
      children: [
        CloudyComposer(controller: draft, hint: 'Start', onSend: () {}),
        Padding(
          padding: const EdgeInsets.all(8),
          child: CloudyTabBar(
            items: const [
              CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
              CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ],
    ),
  );
}

/// A block that scrolls in itself, on the page or over its list.
class _Blocks extends StatefulWidget {
  const _Blocks(this.kind);
  final String kind;

  @override
  State<_Blocks> createState() => _BlocksState();
}

class _BlocksState extends State<_Blocks> {
  final CloudyComposerController draft = CloudyComposerController();

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Widget _block() => ListView.builder(
    itemExtent: 58,
    itemCount: 40,
    itemBuilder: (context, i) => Text('block $i'),
  );

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => switch (widget.kind) {
      'a log' => Column(
        children: [
          const SizedBox(height: 100),
          CloudyLogView(text: List.generate(80, (i) => 'line $i').join('\n')),
        ],
      ),
      'a list of its own height' => Column(
        children: [
          const SizedBox(height: 100),
          SizedBox(height: 300, child: _block()),
        ],
      ),
      _ => Stack(
        children: [
          ListView.builder(
            padding: padding,
            itemExtent: 58,
            itemCount: 40,
            itemBuilder: (context, i) => Text('row $i'),
          ),
          Positioned(left: 0, right: 0, top: 100, height: 300, child: _block()),
        ],
      ),
    },
    foot: CloudyFoot(
      children: [
        CloudyComposer(controller: draft, hint: 'Start', onSend: () {}),
        CloudyTabBar(
          items: const [
            CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
            CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
          ],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
      ],
    ),
  );
}
