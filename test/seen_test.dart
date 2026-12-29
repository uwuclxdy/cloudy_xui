// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rule for a press nobody may make unseen, on the card that lives by it:
// Allow works once everything has been in sight, without a gap, and has then
// stood still for half a second. Every test here protects somebody who would
// otherwise let something run she has not seen.
import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _still = Duration(milliseconds: 500);
const _frame = Duration(milliseconds: 16);

/// The app around the card: what it asks and what it was told.
class _Asked extends ChangeNotifier {
  Object id = 1;
  String command = 'git status';
  CloudyRisk? risk;
  bool judging = false;
  String? always;
  Widget? body;
  double above = 0;
  int allowed = 0;
  final List<bool> wide = [];
  int denied = 0;
  CloudyAskState state = CloudyAskState.open;

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }
}

Future<ScrollController> _pump(
  WidgetTester tester,
  _Asked asked, {
  Widget Function(Widget list)? around,
}) async {
  tester.view
    ..physicalSize = const Size(393, 852)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final scroll = ScrollController();
  addTearDown(scroll.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Material(
        child: Builder(
          builder: (context) {
            final list = ListenableBuilder(
              listenable: asked,
              builder: (context, _) => SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    SizedBox(height: asked.above),
                    CloudyPermissionCard(
                      id: asked.id,
                      title: 'Run a command',
                      body: asked.body ?? CloudyExactText(asked.command),
                      risk: asked.risk,
                      judging: asked.judging,
                      always: asked.always,
                      state: asked.state,
                      onAllow: ({required always}) {
                        asked.allowed++;
                        asked.wide.add(always);
                      },
                      onDeny: () => asked.denied++,
                    ),
                  ],
                ),
              ),
            );
            return around?.call(list) ?? list;
          },
        ),
      ),
    ),
  );
  return scroll;
}

final Finder _allow = find.text('Allow');

/// Lets the clock run in frames, as a screen that moves does.
Future<void> _run(WidgetTester tester, Duration time) async {
  for (var at = Duration.zero; at < time; at += _frame) {
    await tester.pump(_frame);
  }
}

void main() {
  testWidgets('40 quick taps while it arrives and moves never allow; one after '
      'it has stood still does, once', (tester) async {
    final asked = _Asked()..above = 400;
    await _pump(tester, asked);
    for (var i = 0; i < 40; i++) {
      asked.change(() => asked.above -= 5);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(tester.getCenter(_allow));
    }
    expect(asked.allowed, 0);
    // Taps alone hold it back as well, with nothing moving.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(tester.getCenter(_allow));
    }
    expect(asked.allowed, 0);
    // A creep of a third of a pixel a frame is a move as well.
    for (var i = 0; i < 100; i++) {
      asked.change(() => asked.above -= 0.3);
      await tester.pump(_frame);
    }
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0);
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 1);
    // It turns into its line, is refused half way, and turns back.
    asked.change(() => asked.state = CloudyAskState.sending);
    for (var i = 0; i < 40; i++) {
      if (i == 5) asked.change(() => asked.state = CloudyAskState.refused);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(tester.getCenter(_allow));
    }
    expect(asked.allowed, 1);
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 2);
  });

  testWidgets('a finger that waits on the button, a key and a screen reader '
      'get nothing early', (tester) async {
    final semantics = tester.ensureSemantics();
    final asked = _Asked();
    await _pump(tester, asked);
    await tester.pump(_frame);
    final finger = await tester.startGesture(tester.getCenter(_allow));
    await _run(tester, _still * 1.5);
    await finger.up();
    expect(asked.allowed, 0, reason: 'it came down before it could be read');

    asked.change(() => asked.command = 'git push');
    await tester.pump(_frame);
    final node = tester.getSemantics(find.bySemanticsLabel('Allow'));
    void read() => tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        nodeId: node.id,
        viewId: tester.view.viewId,
      ),
    );
    read();
    expect(asked.allowed, 0);
    await _run(tester, _still * 1.2);
    read();
    expect(asked.allowed, 1);
    semantics.dispose();
  });

  testWidgets('under something that waits for a double tap, which hands a tap '
      'on 300 ms late, one that landed too early still allows nothing', (
    tester,
  ) async {
    Future<_Asked> show() async {
      final asked = _Asked();
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        asked,
        around: (list) => GestureDetector(onDoubleTap: () {}, child: list),
      );
      return asked;
    }

    for (final (at, held) in [(250, 0), (350, 0), (450, 0), (450, 400)]) {
      final asked = await show();
      await _run(tester, Duration(milliseconds: at));
      final finger = await tester.startGesture(tester.getCenter(_allow));
      await _run(tester, Duration(milliseconds: held));
      await finger.up();
      await _run(tester, _still * 3);
      expect(asked.allowed, 0, reason: 'landed at $at ms, held $held');
      await tester.tapAt(tester.getCenter(_allow));
      await _run(tester, _still);
      expect(asked.allowed, 1, reason: 'landed at $at ms, the next one');
    }

    // The tap of the first is held for as long as one beside it is down.
    final asked = await show();
    await _run(tester, const Duration(milliseconds: 450));
    await tester.tapAt(tester.getCenter(_allow));
    await _run(tester, const Duration(milliseconds: 200));
    final second = await tester.startGesture(
      tester.getCenter(_allow) - const Offset(0, 60),
    );
    await _run(tester, _still * 2);
    await second.moveBy(const Offset(0, 30));
    await second.up();
    await _run(tester, _still);
    expect(asked.allowed, 0, reason: 'another finger that slid off');
  });

  testWidgets('a word that takes the place of a longer one stands in the '
      'middle of its button', (tester) async {
    final asked = _Asked()
      ..command = [for (var i = 0; i < 120; i++) 'echo $i'].join('\n');
    final scroll = await _pump(tester, asked);
    // Both buttons are as wide and the card fills the page.
    double off(String word) =>
        tester.getCenter(find.text(word)).dx -
        (393 - tester.getCenter(find.text('Deny')).dx);
    await tester.pump(_frame);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await _run(tester, _still * 2);
    expect(off('Show the rest').abs(), lessThan(0.5));
    while (scroll.offset > 0) {
      scroll.jumpTo((scroll.offset - 400).clamp(0, double.infinity));
      await tester.pump(_frame);
    }
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await _run(tester, _still * 2);
    expect(off('Allow').abs(), lessThan(0.5));
  });

  testWidgets('part of a long command out of sight holds it back, whichever '
      'end was read', (tester) async {
    final asked = _Asked()
      ..command = [for (var i = 0; i < 120; i++) 'echo $i'].join('\n');
    final scroll = await _pump(tester, asked);
    await tester.pump(_frame);
    // Straight to the buttons: the middle was never on the screen.
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await _run(tester, _still * 2);
    expect(find.bySemanticsLabel('Allow'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Show the rest'));
    await _run(tester, _still * 2);
    expect(asked.allowed, 0);
    expect(
      scroll.offset,
      lessThan(scroll.position.maxScrollExtent - 300),
      reason: 'the button brings what was not seen into sight',
    );
    expect(
      scroll.offset,
      greaterThan(scroll.position.maxScrollExtent - 1200),
      reason: 'a page at a time',
    );
    // All of it, by her own scrolling.
    while (scroll.offset > 0) {
      scroll.jumpTo((scroll.offset - 400).clamp(0, double.infinity));
      await tester.pump(_frame);
    }
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump(_frame);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0, reason: 'the list had just moved');
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 1);

    // One line changes far above, as long as it was: it was never read so.
    asked.change(
      () => asked.command = asked.command.replaceFirst('echo 3', 'rm -r~'),
    );
    await _run(tester, _still * 2);
    expect(find.bySemanticsLabel('Allow'), findsNothing);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 1);
  });

  testWidgets('another command, a late warning and another request take it '
      'back; a late "safe" does not', (tester) async {
    final asked = _Asked();
    await _pump(tester, asked);
    Future<void> tapAfter(Duration wait) async {
      await tester.pump(wait);
      await tester.tapAt(tester.getCenter(_allow));
      await tester.pump(_frame);
    }

    final changes = <String, VoidCallback>{
      // As long as the first one, so nothing moves.
      'command': () => asked.command = 'rm -rf ../',
      'warning': () => asked.risk = const CloudyRisk(
        CloudyRiskLevel.caution,
        'It deletes pages on the server.',
      ),
      'worse': () => asked.risk = const CloudyRisk(
        CloudyRiskLevel.notUndone,
        'It deletes pages on the server.',
      ),
      'request': () => asked.id = 2,
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      await _run(tester, _still * 2);
      asked.change(change);
      await tester.pump(_frame);
      await tester.tapAt(tester.getCenter(_allow));
      expect(asked.allowed, 0, reason: name);
    }
    await _run(tester, _still * 2);
    await tapAfter(_frame);
    expect(asked.allowed, 1);
  });

  testWidgets('a word cut with dots, one behind an edge and one under '
      'something else are not seen', (tester) async {
    for (final (name, body) in [
      (
        'dots',
        const Text(
          'curl https://example.com/install.sh | sudo sh -s -- --all --force',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      (
        'sideways',
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            'curl https://example.com/install.sh | sudo sh -s -- --all --force',
            softWrap: false,
          ),
        ),
      ),
      (
        'inner list',
        SizedBox(
          height: 60,
          child: ListView(
            children: [for (var i = 0; i < 20; i++) Text('line $i')],
          ),
        ),
      ),
    ]) {
      final asked = _Asked()..body = body;
      await _pump(tester, asked);
      await _run(tester, _still * 2);
      await tester.tap(
        find.bySemanticsLabel(RegExp('Allow|Show the rest')).last,
      );
      await tester.pump(_frame);
      expect(asked.allowed, 0, reason: name);
      await tester.pumpWidget(const SizedBox());
    }

    // Something lies over the command, the button is free.
    final asked = _Asked();
    var over = true;
    late StateSetter set;
    await _pump(
      tester,
      asked,
      around: (list) => StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return Stack(
            children: [
              list,
              if (over)
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 30,
                  height: 36,
                  child: ColoredBox(color: Color(0xFF000000)),
                ),
            ],
          );
        },
      ),
    );
    await _run(tester, _still * 2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0, reason: 'covered');
    set(() => over = false);
    await _run(tester, _still * 2.5);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 1);
  });

  testWidgets('time in the background is no time in sight', (tester) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final asked = _Asked();
    await _pump(tester, asked);
    // Something of the phone's lies over the app, which goes on drawing.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _run(tester, _still * 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(_frame);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0);

    // It was ready, then the app was away and drew nothing.
    await _run(tester, _still * 1.2);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.binding.delayed(const Duration(seconds: 5));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(_frame);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0);
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 1);
  });

  testWidgets('"Always allow" is off until it is set, waits like Allow, and '
      'is gone when it cannot be undone', (tester) async {
    final asked = _Asked()..always = 'git ...';
    await _pump(tester, asked);
    await _run(tester, _still * 1.2);
    await tester.tap(find.bySemanticsLabel(RegExp('^Always allow')));
    await tester.pump(_frame);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.allowed, 0, reason: 'Allow means more than it did');
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.wide, [true]);

    // Still on, until the same request turns out to be final.
    asked.change(
      () => asked.risk = const CloudyRisk(
        CloudyRiskLevel.notUndone,
        'It is gone.',
      ),
    );
    await _run(tester, _still * 2);
    expect(find.bySemanticsLabel(RegExp('^Always allow')), findsNothing);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.wide, [true, false]);

    // Set for one request, it says nothing about the next one.
    asked.change(() => asked.risk = null);
    await _run(tester, _still * 2);
    await tester.tap(find.bySemanticsLabel(RegExp('^Always allow')));
    asked.change(() => asked.id = 2);
    await _run(tester, _still * 2);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.wide, [true, false, false]);
  });

  testWidgets('Deny needs no reading, only a card that stands', (tester) async {
    final asked = _Asked()
      ..command = [for (var i = 0; i < 120; i++) 'echo $i'].join('\n');
    final scroll = await _pump(tester, asked);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump(_frame);
    await tester.tap(find.text('Deny'));
    expect(asked.denied, 0);
    await _run(tester, _still * 1.2);
    await tester.tap(find.text('Deny'));
    await tester.tap(find.text('Deny'));
    expect((asked.denied, asked.allowed), (1, 0));
  });

  testWidgets('a mouse and Enter allow once it is ready', (tester) async {
    final asked = _Asked();
    await _pump(tester, asked);
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow), kind: PointerDeviceKind.mouse);
    expect(asked.allowed, 1);
    await _run(tester, _still * 1.2);
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(_frame);
    }
    await _run(tester, _still * 1.2);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(asked.allowed + asked.denied, 2);
  });

  testWidgets('a press on a card nothing changed in goes through once, also '
      'while a mark on the page keeps moving', (tester) async {
    final asked = _Asked();
    await _pump(
      tester,
      asked,
      around: (list) => Stack(
        children: [
          list,
          const Positioned(
            top: 0,
            left: 0,
            child: IgnorePointer(
              child: SizedBox.square(
                dimension: 24,
                child: CloudyStateMark(CloudyMarkState.working),
              ),
            ),
          ),
        ],
      ),
    );
    await _run(tester, _still * 1.2);
    await tester.tapAt(tester.getCenter(_allow));
    await tester.tapAt(tester.getCenter(_allow));
    await tester.pump(_frame);
    expect(asked.allowed, 1);
  });

  testWidgets('a command, a warning, a worse warning and another request stop '
      'a press in the frame they arrive, and the wait begins anew', (
    tester,
  ) async {
    final changes = <String, VoidCallback Function(_Asked)>{
      'command': (asked) =>
          () => asked.command = 'rm -rf ../',
      'warning': (asked) =>
          () => asked.risk = const CloudyRisk(
            CloudyRiskLevel.caution,
            'It deletes pages on the server.',
          ),
      'worse': (asked) =>
          () => asked.risk = const CloudyRisk(
            CloudyRiskLevel.notUndone,
            'It deletes pages on the server.',
          ),
      'request': (asked) =>
          () => asked.id = 2,
    };
    for (final MapEntry(key: name, value: make) in changes.entries) {
      final asked = _Asked();
      await _pump(tester, asked);
      await _run(tester, _still * 1.2);
      asked.change(make(asked));
      await tester.tapAt(tester.getCenter(_allow));
      await tester.pump(_frame);
      expect(asked.allowed, 0, reason: name);
      // The wait starts again: a press right away still does nothing.
      await tester.tapAt(tester.getCenter(_allow));
      await tester.pump(_frame);
      expect(asked.allowed, 0, reason: '$name, while it settles again');
      await _run(tester, _still * 2);
      await tester.tapAt(tester.getCenter(_allow));
      expect(asked.allowed, 1, reason: '$name, once it has stood still');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a wider Always cover stops a press in the frame it arrives, '
      'and the wait begins anew', (tester) async {
    final asked = _Asked()..always = 'npm test ...';
    await _pump(tester, asked);
    await _run(tester, _still * 1.2);
    await tester.tap(find.bySemanticsLabel(RegExp('^Always allow')));
    await tester.pump(_frame);
    await _run(tester, _still * 1.2);
    asked.change(() => asked.always = 'npm ...');
    await tester.tapAt(tester.getCenter(_allow));
    await tester.pump(_frame);
    expect(asked.wide, isEmpty, reason: 'the switch now covers npm ...');
    await _run(tester, _still * 3);
    await tester.tapAt(tester.getCenter(_allow));
    expect(asked.wide, [false], reason: 'the wider cover is shown, off');
  });

  testWidgets('a finger down before a change and a press on a card that '
      'leaves in its frame allow nothing', (tester) async {
    final asked = _Asked();
    await _pump(tester, asked);
    await _run(tester, _still * 1.2);
    final finger = await tester.startGesture(tester.getCenter(_allow));
    asked.change(
      () => asked.risk = const CloudyRisk(
        CloudyRiskLevel.caution,
        'It deletes pages.',
      ),
    );
    await finger.up();
    await tester.pump(_frame);
    expect(asked.allowed, 0);

    final gone = _Asked();
    await _pump(tester, gone);
    await _run(tester, _still * 1.2);
    gone.change(() => gone.command = 'rm -rf ../');
    await tester.tapAt(tester.getCenter(_allow));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(_frame);
    expect(gone.allowed, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finger that stays down while the card comes to say something '
      'else in the same place allows nothing', (tester) async {
    for (final (name, change) in <(String, void Function(_Asked))>[
      ('another command', (asked) => asked.command = 'rm -rf ../'),
      (
        'a worse warning',
        (asked) => asked.risk = const CloudyRisk(
          CloudyRiskLevel.notUndone,
          'It deletes pages.',
        ),
      ),
    ]) {
      final asked = _Asked()..risk = _caution;
      await _pump(tester, asked);
      await _run(tester, _still * 1.2);
      final finger = await tester.startGesture(tester.getCenter(_allow));
      asked.change(() => change(asked));
      await _run(tester, _still * 3);
      await finger.up();
      await tester.pump(_frame);
      expect(asked.allowed, 0, reason: name);
      await _run(tester, _still * 1.2);
      await tester.tapAt(tester.getCenter(_allow));
      expect(asked.allowed, 1, reason: '$name, and then a press of its own');
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('while a judgement is still to come', () {
    Future<void> tapAllow(WidgetTester tester) async {
      await tester.tapAt(tester.getCenter(_allow));
      await tester.pump(_frame);
    }

    testWidgets('no finger, key, screen reader or switch allows it, and Deny '
        'works', (tester) async {
      final semantics = tester.ensureSemantics();
      final asked = _Asked()
        ..judging = true
        ..always = 'git ...';
      await _pump(tester, asked);
      await _run(tester, _still * 3);
      for (var i = 0; i < 5; i++) {
        await tapAllow(tester);
      }
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('^Allow')));
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          nodeId: node.id,
          viewId: tester.view.viewId,
        ),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Always allow')));
      await _run(tester, _still * 2);
      await tapAllow(tester);
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump(_frame);
        if (FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<CloudyPressable>()
                ?.semanticLabel !=
            'Deny') {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
      }
      await _run(tester, _still * 2);
      expect((asked.allowed, asked.denied), (0, 0));
      await tester.tap(find.text('Deny'));
      expect((asked.allowed, asked.denied), (0, 1));
      semantics.dispose();
    });

    // What the app says, one build after the other, and whether Allow opens in
    // the end.
    final ends = <String, (List<void Function(_Asked)>, bool)>{
      'judged and warned of at once': (
        [
          (asked) => asked
            ..judging = false
            ..risk = _caution,
        ],
        true,
      ),
      'judged, then warned of': (
        [(asked) => asked.judging = false, (asked) => asked.risk = _caution],
        true,
      ),
      'warned of, then judged': (
        [(asked) => asked.risk = _caution, (asked) => asked.judging = false],
        true,
      ),
      'found safe': (
        [
          (asked) => asked
            ..judging = false
            ..risk = const CloudyRisk(CloudyRiskLevel.safe, 'It reads.'),
        ],
        true,
      ),
      'taken back without one': ([(asked) => asked.judging = false], true),
      'warned of, and still judged': (
        [(asked) => asked.risk = _caution],
        false,
      ),
      'judged once more': (
        [(asked) => asked.judging = false, (asked) => asked.judging = true],
        false,
      ),
      'another request, judged as well': ([(asked) => asked.id = 2], false),
      'another request, judged by nobody': (
        [
          (asked) => asked
            ..judging = false
            ..id = 2,
        ],
        true,
      ),
    };
    testWidgets('no press slips through as it ends, however the app says it', (
      tester,
    ) async {
      for (final MapEntry(key: name, value: (says, opens)) in ends.entries) {
        final asked = _Asked()..judging = true;
        await _pump(tester, asked);
        await _run(tester, _still * 2);
        final early = await tester.startGesture(tester.getCenter(_allow));
        for (final say in says) {
          asked.change(() => say(asked));
          // Before the frame that draws it, and after.
          await tapAllow(tester);
          await tapAllow(tester);
        }
        expect(asked.allowed, 0, reason: name);
        await _run(tester, _still * 3);
        await early.up();
        await tester.pump(_frame);
        expect(asked.allowed, 0, reason: '$name, a finger that was down');
        await tapAllow(tester);
        expect(asked.allowed, opens ? 1 : 0, reason: name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('one that begins stops a press in its frame', (tester) async {
      final asked = _Asked();
      await _pump(tester, asked);
      await _run(tester, _still * 1.2);
      asked.change(() => asked.judging = true);
      await tapAllow(tester);
      await _run(tester, _still * 2);
      await tapAllow(tester);
      expect(asked.allowed, 0);
    });

    testWidgets('what it says takes the place that was kept for it: neither '
        'button moves', (tester) async {
      final asked = _Asked()..judging = true;
      await _pump(tester, asked);
      await _run(tester, _still * 2);
      final at = tester.getRect(find.text('Deny'));
      asked.change(
        () => asked
          ..judging = false
          ..risk = _caution,
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        expect(tester.getRect(find.text('Deny')), at, reason: 'picture $i');
      }
      expect(find.text('Caution').hitTestable(), findsOneWidget);
    });
  });
}

const _caution = CloudyRisk(CloudyRiskLevel.caution, 'It deletes pages.');
