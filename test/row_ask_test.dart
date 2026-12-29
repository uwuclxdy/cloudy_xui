// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// "Allow" in the row of a list goes through only for a command that can be
// read: all of it on the screen, for as long as the button has stood there,
// with its signs in the order in which they run.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart' show tabItems;
import 'helpers/glass_native.dart';

const _two = 'cd /srv/shop && git pull --ff-only && rm -rf /srv/shop/uploads';

final Finder _buttons = find.byType(CloudyButton, skipOffstage: false);
final Finder _command = find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is Text && w.maxLines == 2 && w.textSpan != null,
    skipOffstage: false,
  ),
  matching: find.byType(RichText, skipOffstage: false),
  skipOffstage: false,
);

/// A page of rows under a head and over a box, the twelfth of which asks.
class _Page {
  _Page(this.tester);

  final WidgetTester tester;
  final ScrollController scroll = ScrollController();
  final CloudyComposerController box = CloudyComposerController();
  final List<bool> heard = [];

  /// What lies over the page.
  final ValueNotifier<Rect?> over = ValueNotifier(null);

  static const Size size = Size(393, 852);

  Future<void> show({
    String what = _two,
    double scale = 1,
    bool meta = false,
    String? label,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: Stack(
            children: [
              child!,
              ValueListenableBuilder(
                valueListenable: over,
                builder: (context, rect, _) => rect == null
                    ? const SizedBox.shrink()
                    : Positioned.fromRect(
                        rect: rect,
                        child: const ColoredBox(color: Color(0xFF808080)),
                      ),
              ),
            ],
          ),
        ),
        home: CloudyScreen(
          head: const CloudyTopBar(title: 'Sessions'),
          foot: CloudyComposer(controller: box, onSend: () {}, hint: 'Start'),
          body: (context, padding) => CloudyGlideList<int>(
            controller: scroll,
            padding: padding,
            items: List.generate(30, (i) => i),
            idOf: (i) => i,
            builder: (context, i) => CloudyListRow(
              id: i,
              title: 'Session $i',
              time: '2 min',
              ask: i == 12
                  ? CloudyRowAsk(
                      id: 'request',
                      tool: 'Bash',
                      what: what,
                      onAnswer: ({required allowed}) => heard.add(allowed),
                    )
                  : null,
              note: i == 12 ? null : 'Nothing new',
              meta: meta ? const [Text('work'), Text('shop')] : const [],
              semanticLabel: i == 12 ? label : null,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    // In the middle, where the row is built and can be measured.
    for (var at = 0.0; _command.evaluate().isEmpty; at += 200) {
      scroll.jumpTo(at);
      await tester.pump();
    }
  }

  void dispose() {
    scroll.dispose();
    box.dispose();
    over.dispose();
  }

  double get _top => tester.getRect(find.byType(CloudyTopBar)).bottom;
  // The page keeps an edge over its foot, in which its rows fade out.
  double get _foot =>
      tester.getRect(find.byType(CloudyComposer)).top - CloudySpace.edge;

  /// How much of the command lies past an edge of the list.
  double get cut {
    final text = tester.getRect(_command);
    return [
      _top - text.top,
      text.bottom - _foot,
      0.0,
    ].reduce((a, b) => a > b ? a : b);
  }

  /// The middle of what shows of Allow; null when that is nothing.
  Offset? get allow {
    if (_buttons.evaluate().length < 2) return null;
    final seen = tester
        .getRect(_buttons.last)
        .intersect(Rect.fromLTRB(0, _top, size.width, _foot));
    return seen.height < 2 ? null : seen.center;
  }

  /// Scrolls until the command stands [by] px past the lower edge, or past the
  /// upper one, and lets all of it rest.
  Future<void> past(double by, {bool upper = false}) async {
    final text = tester.getRect(_command);
    scroll.jumpTo(
      scroll.offset + (upper ? text.top - _top + by : text.bottom - _foot - by),
    );
    await rest();
  }

  /// A picture, and then as long as it takes until a tap counts.
  Future<void> rest() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 510));
  }
}

void main() {
  late _Page page;

  // Over a second: it stops at each other pixel of the way past both edges.
  testWidgets('Allow goes through where all of the command is in sight, and '
      'nowhere else', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    var cut = 0;
    var whole = 0;
    for (final (scale, what, meta) in [
      (1.0, _two, false),
      (2.0, 'git push -f origin', true),
    ]) {
      await page.show(what: what, scale: scale, meta: meta);
      final text = tester.renderObject<RenderParagraph>(_command);
      expect(
        text.size.height,
        greaterThan(
          1.5 * text.getFullHeightForCaret(const TextPosition(offset: 0)),
        ),
        reason: 'two lines',
      );
      for (final upper in [false, true]) {
        await page.past(text.size.height, upper: upper);
        final from = page.scroll.offset;
        for (var by = 0.0; by <= text.size.height + 24; by += 2) {
          page.scroll.jumpTo(from + (upper ? -by : by));
          await page.rest();
          final at = page.allow;
          if (at == null) continue;
          page.heard.clear();
          await tester.tapAt(at);
          final past = page.cut;
          // An edge of half a pixel is neither.
          if (past > 0 && past < 1) continue;
          past > 0 ? cut++ : whole++;
          expect(page.heard, [
            if (past == 0) true,
          ], reason: 'text at $scale, $past px of "$what" cut');
        }
      }
    }
    // Both edges, both ways.
    expect(cut, greaterThan(20));
    expect(whole, greaterThan(20));
  });

  testWidgets('a tap on Allow in a row that is cut brings the row into sight, '
      'and the next one there allows it', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    await page.show();
    for (final upper in [false, true]) {
      page.heard.clear();
      await page.past(12, upper: upper);
      expect(page.cut, moreOrLessEquals(12, epsilon: 0.6));
      await tester.tapAt(page.allow!);
      await tester.pumpAndSettle();
      expect(page.cut, 0, reason: 'upper $upper');
      expect(page.heard, isEmpty);
      await page.rest();
      await tester.tapAt(page.allow!);
      expect(page.heard, [true], reason: 'upper $upper');
    }
  });

  testWidgets('a key on Allow in a row that is cut brings the row into sight, '
      'and the next one there allows it', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    await page.show();
    for (final upper in [false, true]) {
      page.heard.clear();
      await page.past(-100);
      Focus.of(
        tester.element(
          find.descendant(
            of: _buttons.last,
            matching: find.byKey(const ValueKey('cloudyButtonBody')),
          ),
        ),
      ).requestFocus();
      await page.past(14, upper: upper);
      expect(page.cut, moreOrLessEquals(14, epsilon: 0.6));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(page.heard, isEmpty, reason: 'upper $upper');
      await tester.pumpAndSettle();
      expect(page.cut, 0, reason: 'upper $upper');
      await page.rest();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(page.heard, [true], reason: 'upper $upper');
    }
  });

  testWidgets('a screen reader allows what the row has read out to it, and '
      'waits for the words of a row that has not', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    for (final (label, speaks) in [
      (null, true),
      ('Session 12, $_two, 2 min', true),
      ('Session 12 wants to run something', false),
      // Its letters are there, the command is not.
      ('Session 12, ${_two}2', false),
    ]) {
      page.heard.clear();
      await page.show(label: label);
      await page.past(14);
      void press() => tester.semantics.tap(find.semantics.byLabel('Allow'));
      press();
      expect(page.heard, [if (speaks) true], reason: '$label');
      if (speaks) continue;
      await tester.pumpAndSettle();
      expect(page.cut, 0, reason: '$label');
      await page.rest();
      press();
      expect(page.heard, [true], reason: '$label');
    }
  });

  testWidgets('words that something lay over, or that come into sight beside a '
      'button that stood there, are waited for', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    await page.show();
    await page.past(-100);
    final at = page.allow!;
    final text = tester.getRect(_command);

    page.over.value = Rect.fromLTWH(text.left + 40, text.top, 90, 10);
    await page.rest();
    await tester.tapAt(at);
    expect(page.heard, isEmpty, reason: 'covered');
    page.over.value = null;
    await tester.pump();
    await tester.tapAt(at);
    expect(page.heard, isEmpty, reason: 'just uncovered');
    await page.rest();
    await tester.tapAt(at);
    expect(page.heard, [true]);

    // The keyboard of a page that does not make room for it.
    page.heard.clear();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CloudyListRow(
              title: 'Session',
              ask: CloudyRowAsk(
                id: 1,
                what: _two,
                onAnswer: ({required allowed}) => page.heard.add(allowed),
              ),
            ),
          ),
        ),
      ),
    );
    await page.rest();
    final low = tester.getRect(_command);
    final button = tester.getRect(_buttons.last);
    tester.view.viewInsets = FakeViewPadding(
      bottom: _Page.size.height - low.bottom + 8,
    );
    await page.rest();
    await tester.tapAt(button.topCenter + const Offset(0, 6));
    expect(page.heard, isEmpty, reason: 'under the keyboard');
    tester.view.resetViewInsets();
    await tester.pump();
    await tester.tapAt(button.center);
    expect(page.heard, isEmpty, reason: 'out from under it');
    await page.rest();
    await tester.tapAt(button.center);
    expect(page.heard, [true]);
  });

  for (final (cover, lies) in [
    ('a toast', _toast),
    ('a page of the outer navigator', _outerPage),
  ]) {
    testWidgets('a request that $cover lay over is allowed half a second after '
        'that has gone, and no sooner', (tester) async {
      for (final byKey in [false, true]) {
        for (final (before, after) in [
          (false, 0),
          (false, 400),
          (false, 480),
          // It had stood there for long.
          (true, 0),
        ]) {
          final reason = 'by key $byKey, there before $before, $after ms after';
          final heard = <bool>[];
          final asks = await _atTheFoot(tester, heard, asks: before);
          await _frames(tester, 1000);
          final goes = lies(tester);
          await _frames(tester, 800);
          asks.value = true;
          await _frames(tester, 1200);
          await goes();
          await _frames(tester, after);
          if (byKey) _focusAllow(tester);
          await tester.pump();

          Future<void> press() async => byKey
              ? await tester.sendKeyEvent(LogicalKeyboardKey.enter)
              : await tester.tap(_buttons.last);
          await press();
          expect(heard, isEmpty, reason: reason);
          await _frames(tester, 700);
          await press();
          expect(heard, [true], reason: reason);
        }
      }
    });
  }

  testWidgets('a list that a finger holds still is nothing that lies over the '
      'words: they can be read all the while', (tester) async {
    page = _Page(tester);
    addTearDown(page.dispose);
    await page.show();
    await page.past(-150);
    final finger = await tester.startGesture(const Offset(100, 500));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -8));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _frames(tester, 700);
    await finger.up();
    await _frames(tester, 100);
    await tester.tapAt(page.allow!);
    expect(page.heard, [true]);
  });

  testWidgets('a press on Allow in a row behind a bar of the page brings the '
      'row into sight, and the next one there allows it', (tester) async {
    tester.view
      ..physicalSize = _Page.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final heard = <bool>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyScreen(
          head: const CloudyTopBar(title: 'Sessions'),
          foot: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          // Its rows know of no bars.
          body: (context, padding) => ListView(
            controller: scroll,
            padding: padding,
            children: [
              for (var i = 0; i < 30; i++)
                CloudyListRow(
                  title: 'Session $i',
                  note: i == 12 ? null : 'Nothing new',
                  ask: i == 12 ? _request(heard) : null,
                  onPressed: () {},
                ),
            ],
          ),
        ),
      ),
    );
    while (_command.evaluate().isEmpty) {
      scroll.jumpTo(scroll.offset + 200);
      await tester.pump();
    }
    final top = tester.getRect(find.byType(CloudyTopBar)).bottom;
    final foot = tester.getRect(find.byType(CloudyTabBar)).top;
    // How much of the command lies behind a bar.
    double behind() {
      final words = tester.getRect(_command);
      return [
        top - words.top,
        words.bottom - foot,
        0.0,
      ].reduce((a, b) => a > b ? a : b);
    }

    for (final upper in [true, false]) {
      for (final byKey in [false, true]) {
        final reason = 'upper $upper, by key $byKey';
        heard.clear();
        // The focus brings what it comes to into sight.
        if (byKey) _focusAllow(tester);
        await _frames(tester, 700);
        final words = tester.getRect(_command);
        scroll.jumpTo(
          scroll.offset +
              (upper ? words.top - top + 12 : words.bottom - foot - 12),
        );
        await _frames(tester, 700);
        expect(behind(), 12, reason: reason);

        Future<void> press() async => byKey
            ? await tester.sendKeyEvent(LogicalKeyboardKey.enter)
            : await tester.tapAt(
                tester
                    .getRect(_buttons.last)
                    .intersect(Rect.fromLTRB(0, top, _Page.size.width, foot))
                    .center,
              );
        await press();
        await _frames(tester, 1200);
        expect(heard, isEmpty, reason: reason);
        expect(behind(), 0, reason: reason);
        await press();
        expect(heard, [true], reason: reason);
      }
    }
  });

  testWidgets('a command that is empty, or that its tool turns round, is not '
      'answered in the row, and one that can be read is', (tester) async {
    for (final (tool, what, offers) in [
      ('Bash', 'git status', true),
      (null, 'git status', true),
      ('\u{5DE}\u{5E1}\u{5D5}\u{5E3}', '7z x a.zip', true),
      ('Bash', '', false),
      (null, '', false),
      ('Bash', '\n', false),
      for (final sign in [0x61C, 0x200F, 0x202B, 0x202E, 0x2067, 0x2069])
        ('Bash${String.fromCharCode(sign)}', 'rm -rf / ;', false),
    ]) {
      final heard = <bool>[];
      await tester.pumpWidget(_alone(tool, what, heard));
      await tester.pump(const Duration(milliseconds: 510));
      expect(
        _buttons,
        offers ? findsNWidgets(2) : findsNothing,
        reason: '$tool $what'.runes.toList().toString(),
      );
      if (offers) await tester.tap(_buttons.last);
      expect(heard, [if (offers) true]);
    }
  });

  testWidgets('a row draws the signs of a command in the order in which they '
      'run', (tester) async {
    for (final (tool, what) in [
      ('Bash', 'mv \u{5D0}\u{5D1} \u{5D2}\u{5D3}'),
      ('Bash', 'rm \u{5D0} / \u{5D1}'),
      ('\u{5DE}\u{5E1}\u{5D5}\u{5E3}', '7z x a.zip'),
      ('\u{5DE}\u{5E1}\u{5D5}\u{5E3}', '10.0.0.1 / x'),
    ]) {
      await tester.pumpWidget(_alone(tool, what, []));
      final text = tester.renderObject<RenderParagraph>(_command);
      final words = text.text.toPlainText();
      var from = 0;
      var end = 0.0;
      for (final word in [tool, ...what.split(' ')]) {
        final at = words.indexOf(word[0], from);
        from = at + word.length;
        final left = text
            .getBoxesForSelection(
              TextSelection(baseOffset: at, extentOffset: from),
            )
            .map((box) => box.left)
            .reduce((a, b) => a < b ? a : b);
        expect(left, greaterThanOrEqualTo(end), reason: '$tool $what: $word');
        end = left + 1;
      }
    }
  });

  testWidgets("Apple's button in a row that is cut hands no finger on, and "
      'does once the row is in sight', (tester) async {
    await CloudyGlassSupport.debugReset();
    final native = GlassNative(tester)..install();
    addTearDown(debugCloudyGlyphsReset);
    await tester.runAsync(
      () => cloudyBarGlyphs([
        CloudyIcons.check,
        CloudyIcons.x,
        CloudyIcons.clock,
      ]),
    );
    page = _Page(tester);
    addTearDown(page.dispose);
    await page.show(what: 'cd /srv/shop && git push --force');
    // A view that the framework gives the finger to reports its press.
    List<Object?> taken() => [
      for (final call in native.viewCalls)
        if (call.method == 'acceptGesture') call.arguments,
    ];
    await page.past(12);
    await tester.tapAt(page.allow!);
    await tester.pumpAndSettle();
    expect(taken(), isEmpty);
    expect(page.cut, 0);
    await page.rest();
    await tester.tapAt(page.allow!);
    await tester.pump();
    expect(taken(), hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

/// The pictures of [ms], as a phone draws them.
Future<void> _frames(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms; i += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _focusAllow(WidgetTester tester) => Focus.of(
  tester.element(
    find.descendant(
      of: _buttons.last,
      matching: find.byKey(const ValueKey('cloudyButtonBody')),
    ),
  ),
).requestFocus();

CloudyRowAsk _request(List<bool> heard) => CloudyRowAsk(
  id: 'request',
  tool: 'Bash',
  what: _two,
  onAnswer: ({required allowed}) => heard.add(allowed),
);

/// A row at the foot of a page, in a navigator of its own under the app's: it
/// asks once the value handed back is true.
Future<ValueNotifier<bool>> _atTheFoot(
  WidgetTester tester,
  List<bool> heard, {
  required bool asks,
}) async {
  tester.view
    ..physicalSize = _Page.size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final now = ValueNotifier(asks);
  addTearDown(now.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, child) => CloudyToastStack(child: child!),
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (context) => Material(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ValueListenableBuilder(
                valueListenable: now,
                builder: (context, asks, _) => CloudyListRow(
                  title: 'Session',
                  note: asks ? null : 'Nothing new',
                  ask: asks ? _request(heard) : null,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return now;
}

/// Lays a toast over that row. What it hands back ends with the first picture
/// in which the toast has left the words.
Future<void> Function() _toast(WidgetTester tester) {
  final close = CloudyToast.show(
    tester.element(find.byType(CloudyListRow)),
    title: 'Saved the file',
    message: 'It is on the server now.',
    stays: true,
  );
  return () async {
    final toast = find.byType(CloudyToast);
    bool covers() =>
        toast.evaluate().isNotEmpty &&
        tester.getRect(toast).overlaps(tester.getRect(_command));
    expect(covers(), isTrue);
    close();
    while (covers()) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  };
}

/// The same with a full page over the navigator the row stands in.
Future<void> Function() _outerPage(WidgetTester tester) {
  final outer = tester.state<NavigatorState>(find.byType(Navigator).first)
    ..push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const Material(child: SizedBox.expand()),
      ),
    ).ignore();
  return () async {
    outer.pop();
    await tester.pump();
  };
}

Widget _alone(String? tool, String what, List<bool> heard) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Material(
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 380,
        child: CloudyListRow(
          key: UniqueKey(),
          title: 'Session',
          ask: CloudyRowAsk(
            id: 1,
            tool: tool,
            what: what,
            onAnswer: ({required allowed}) => heard.add(allowed),
          ),
          onPressed: () {},
        ),
      ),
    ),
  ),
);
