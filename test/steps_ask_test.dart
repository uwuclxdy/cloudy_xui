// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A request among the steps of an agent. Nobody may allow there what she could
// not have read, however the steps over it move, and what the group and the
// line under it say of a step is what became of it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/steps_rail.dart' show RenderCloudyRail;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);

/// What the app knows of one request.
class _Call {
  _Call(this.id, {this.command = 'git push'});

  final Object id;
  final String command;
  CloudyAskState state = CloudyAskState.open;
  bool? allowed;
  CloudyStepState step = CloudyStepState.running;
  CloudyRisk? risk;
  bool judging = false;
  final List<bool> heard = [];

  void answer(CloudyAskState now, {required bool allow}) {
    state = now;
    allowed = allow;
  }

  CloudyStep get value => CloudyStep(
    id: id,
    kind: CloudyStepKind.command,
    words: step == CloudyStepState.running ? 'Running $id' : 'Ran $id',
    state: step,
    details: (_) => Text('what $id wrote'),
    ask: CloudyStepAsk(
      title: 'Run a command',
      body: CloudyExactText(command),
      risk: risk,
      judging: judging,
      state: state,
      allowed: allowed,
      onAllow: ({required always}) => heard.add(true),
      onDeny: () => heard.add(false),
    ),
  );
}

CloudyStep _read(String file, {CloudyStepState state = CloudyStepState.done}) =>
    CloudyStep(
      id: file,
      kind: CloudyStepKind.read,
      words: state == CloudyStepState.running ? 'Reading $file' : 'Read $file',
      state: state,
      details: (_) => Text('what stands in $file'),
    );

void main() {
  late List<CloudyStep> Function() steps;
  late StateSetter change;

  Future<void> show(
    WidgetTester tester,
    List<CloudyStep> Function() first, {
    Widget? below = const CloudyNowLine(words: 'Thinking'),
    bool reduce = false,
    bool cat = true,
    bool chat = true,
  }) async {
    steps = first;
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
            child: CloudyMascot(
              small: cat,
              child: Material(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    change = setState;
                    // A chat keeps under a finger what the finger is on; on any
                    // other page the steps push the card away from it.
                    if (!chat) {
                      return SingleChildScrollView(
                        child: CloudySteps(steps: steps()),
                      );
                    }
                    return CloudyChatView(
                      itemCount: 1,
                      idAt: (_) => 'work',
                      itemBuilder: (_, _) => CloudySteps(steps: steps()),
                      below: below,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var at = 0; at < ms; at += 16) {
      await tester.pump(_frame);
    }
  }

  // The name of the group, wherever it stands: its line is the first there is.
  Future<void> tapLine(WidgetTester tester) => tester.tapAt(
    tester.getTopLeft(find.byType(CloudySteps)) + const Offset(200, 24),
  );
  final allow = find.text('Allow');

  /// Everything a person can read in the group and on the line now.
  List<String> readable(WidgetTester tester) => [
    for (final node
        in tester.semantics.simulatedAccessibilityTraversal().toList())
      if (node.label.isNotEmpty) node.label,
  ];

  group('Allow in a group', () {
    testWidgets('goes through once everything has stood still in sight, and '
        'only once', (tester) async {
      final call = _Call('push');
      await show(tester, () => [_read('a'), _read('b'), call.value]);
      await run(tester, 800);
      await tester.tap(allow);
      await tester.tap(allow);
      expect(call.heard, [true]);
      // Neither while the answer is on its way, nor as the card folds away, is
      // anything on it asked again.
      final deny = tester.getCenter(find.text('Deny'));
      final at = tester.getCenter(allow);
      for (final state in [CloudyAskState.sending, CloudyAskState.answered]) {
        change(() => call.answer(state, allow: true));
        for (var i = 0; i < 60; i++) {
          await tester.pump(_frame);
          await tester.tapAt(i.isEven ? at : deny);
        }
      }
      expect(call.heard, [true]);
    });

    testWidgets('holds a press back while the steps over it open, shut or '
        'grow', (tester) async {
      final call = _Call('push');
      final done = [_read('a'), _read('b')];
      await show(tester, () => [...done, call.value], chat: false);

      Future<void> hold(String when, Future<void> Function() move) async {
        await run(tester, 800);
        await move();
        // A press before anything has moved is as good as any. From then on
        // taps go where the button is in each frame.
        await run(tester, 48);
        for (var i = 0; i < 28; i++) {
          await tester.tapAt(tester.getCenter(allow));
          await tester.pump(_frame);
        }
        expect(call.heard, isEmpty, reason: when);
      }

      await hold('the group opens', () => tapLine(tester));
      await hold('the group shuts', () => tapLine(tester));
      await hold('a step joins an open group', () async {
        await tapLine(tester);
        await run(tester, 800);
        change(() => done.add(_read('c')));
      });
      await run(tester, 1200);
      await tester.tap(allow);
      expect(call.heard, [true]);
    });

    testWidgets('a long command that only ran past as its card came in has '
        'not been seen', (tester) async {
      final call = _Call(
        'push',
        command: [for (var i = 0; i < 60; i++) 'echo line $i'].join('\n'),
      );
      var asks = false;
      await show(tester, () => [_read('a'), if (asks) call.value]);
      await run(tester, 800);
      change(() => asks = true);
      await run(tester, 2400);
      await tester.tap(find.byType(CloudySeenGate).last);
      expect(call.heard, isEmpty);
    });

    testWidgets('waits for a command longer than the screen, in a folded '
        'group too', (tester) async {
      final call = _Call(
        'push',
        command: [for (var i = 0; i < 80; i++) 'echo line $i'].join('\n'),
      );
      await show(tester, () => [_read('a'), _read('b'), call.value]);
      await run(tester, 1000);
      // The end is in sight, the beginning has never been.
      expect(find.text('Show the rest'), findsOneWidget);
      await tester.tap(find.text('Show the rest'));
      expect(call.heard, isEmpty);
    });

    testWidgets('a warning that comes late takes it back', (tester) async {
      final call = _Call('push');
      await show(tester, () => [_read('a'), _read('b'), call.value]);
      await run(tester, 800);
      change(
        () => call.risk = const CloudyRisk(CloudyRiskLevel.caution, 'Public.'),
      );
      await tester.pump();
      await tester.tapAt(tester.getCenter(allow));
      expect(call.heard, isEmpty);
      await run(tester, 1200);
      await tester.tap(allow);
      expect(call.heard, [true]);
    });

    testWidgets('waits for a judgement that is still to come, and for the '
        'warning it brings', (tester) async {
      final call = _Call('push')..judging = true;
      await show(tester, () => [_read('a'), _read('b'), call.value]);
      await run(tester, 1200);
      await tester.tapAt(tester.getCenter(allow));
      change(() => call.judging = false);
      await tester.tapAt(tester.getCenter(allow));
      await tester.pump(_frame);
      change(
        () => call.risk = const CloudyRisk(CloudyRiskLevel.caution, 'Public.'),
      );
      await tester.tapAt(tester.getCenter(allow));
      await tester.pump(_frame);
      await tester.tapAt(tester.getCenter(allow));
      expect(call.heard, isEmpty);
      await run(tester, 1200);
      await tester.tap(allow);
      expect(call.heard, [true]);

      final other = _Call('pull')..judging = true;
      change(() => steps = () => [_read('a'), _read('b'), other.value]);
      await run(tester, 1200);
      await tester.tap(find.text('Deny').last);
      expect(other.heard, [false]);
    });
  });

  testWidgets('a request stays in sight while its group is folded, and comes '
      'back with its reason when the answer was refused', (tester) async {
    final call = _Call('push');
    var state = CloudyStepState.running;
    // Without a line under the chat: the steps show the one at work themselves
    // until only the request is left.
    await show(
      tester,
      () => [_read('a'), _read('b', state: state), call.value],
      below: null,
    );
    await run(tester, 500);
    change(() => state = CloudyStepState.done);
    await run(tester, 500);
    expect(allow.hitTestable(), findsOneWidget);
    expect(find.text('Read a').hitTestable(), findsNothing);
    await tapLine(tester);
    await run(tester, 800);
    expect(find.text('Read a').hitTestable(), findsOneWidget);
    expect(allow.hitTestable(), findsOneWidget);
    await tapLine(tester);
    await run(tester, 800);
    expect(allow.hitTestable(), findsOneWidget);

    // Until the agent has the answer the card is there and nobody says that the
    // command runs.
    change(() => call.answer(CloudyAskState.sending, allow: true));
    await run(tester, 800);
    expect(allow.hitTestable(), findsOneWidget);
    expect(readable(tester).join(), isNot(contains('Running')));
    expect(readable(tester), contains('Sending'));
    change(() => call.state = CloudyAskState.refused);
    await run(tester, 1600);
    await tester.tap(allow);
    expect(call.heard, [true]);
  });

  testWidgets('what was allowed runs on the line and is in the group once it '
      'is through; what was denied is there at once and counts for nothing', (
    tester,
  ) async {
    final push = _Call('push');
    final drop = _Call('drop');
    await show(tester, () => [_read('a'), _read('b'), push.value, drop.value]);
    await run(tester, 500);
    change(() => push.answer(CloudyAskState.answered, allow: true));
    await run(tester, 900);
    expect(
      readable(tester),
      containsAllInOrder(['Read 2 files', 'Running push, running']),
    );
    // The other request was not touched by it.
    expect(allow.hitTestable(), findsOneWidget);

    change(() => push.step = CloudyStepState.done);
    await run(tester, 900);
    expect(readable(tester), contains('Ran a command, read 2 files'));
    expect(readable(tester), contains('Waiting for permission'));

    change(() {
      drop
        ..answer(CloudyAskState.answered, allow: false)
        ..step = CloudyStepState.done;
    });
    await run(tester, 900);
    expect(readable(tester), contains('Ran a command, read 2 files, 1 denied'));
    expect(readable(tester), contains('Thinking'));
    await tapLine(tester);
    await run(tester, 900);
    expect(readable(tester), contains('Ran drop, Denied'));
  });

  testWidgets('what became of a request somewhere else is drawn, and a screen '
      'reader hears it', (tester) async {
    for (final (state, allowed, said) in [
      (CloudyAskState.elsewhere, true, 'Ran push, Allowed elsewhere'),
      (CloudyAskState.elsewhere, false, 'Ran push, Denied elsewhere'),
      (CloudyAskState.expired, null, 'Ran push, Nobody answered in time.'),
    ]) {
      final call = _Call('push')
        ..state = state
        ..allowed = allowed
        ..step = CloudyStepState.done;
      await tester.pumpWidget(const SizedBox());
      await show(tester, () => [call.value]);
      await run(tester, 300);
      expect(readable(tester), [said, 'Thinking']);
      expect(find.text(said.split(', ').last), findsNothing);
    }
  });

  testWidgets('one at work is said once, by the line, by the steps where there '
      'is no line, and without the cat', (tester) async {
    for (final (below, cat) in [
      (const CloudyNowLine(words: 'Thinking'), true),
      (const CloudyNowLine(words: 'Thinking'), false),
      (null, true),
      (const SizedBox(height: 20), true),
    ]) {
      await tester.pumpWidget(const SizedBox());
      var state = CloudyStepState.running;
      await show(
        tester,
        () => [_read('a'), _read('b', state: state)],
        below: below,
        cat: cat,
      );
      await run(tester, 600);
      expect(
        [
          for (final label in readable(tester))
            if (label.contains(' b')) label,
        ],
        ['Reading b, running'],
        reason: '$below, $cat',
      );
      change(() => state = CloudyStepState.done);
      await run(tester, 900);
      expect(readable(tester), contains('Read 2 files'));
      expect(readable(tester).join(), isNot(contains('running')));
    }
  });

  testWidgets('the line stands still until there is a group over it to see', (
    tester,
  ) async {
    var work = <CloudyStep>[];
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return CloudyChatView(
                itemCount: work.isEmpty ? 1 : 2,
                idAt: (i) => i,
                itemBuilder: (_, i) => i == 0
                    ? const CloudyMessage(text: 'Read it')
                    : CloudySteps(steps: work),
                below: const CloudyNowLine(words: 'Thinking'),
              );
            },
          ),
        ),
      ),
    );
    await run(tester, 600);
    final at = tester.getTopLeft(find.byType(CloudyNowLine)).dy;
    change(() => work = [_read('a', state: CloudyStepState.running)]);
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
      expect(tester.getTopLeft(find.byType(CloudyNowLine)).dy, at);
    }
    change(() => work = [_read('a')]);
    await run(tester, 900);
    // The group and the usual gap.
    expect(tester.getTopLeft(find.byType(CloudyNowLine)).dy, at + 48 + 12);
  });

  testWidgets('the line counts what it says and nothing before it', (
    tester,
  ) async {
    var works = <CloudyStep>[];
    await show(
      tester,
      () => works,
      below: CloudyNowLine(
        words: 'Thinking',
        since: DateTime.now().subtract(const Duration(seconds: 70)),
      ),
    );
    await run(tester, 600);
    final figure = find.textContaining(RegExp(r'\d:\d\d'));
    expect(find.textContaining('1:10'), findsOneWidget);
    // Not known since when it runs: it has only just begun to be seen.
    change(() => works = [_read('a', state: CloudyStepState.running)]);
    await run(tester, 900);
    expect(figure, findsNothing);
    change(
      () => works = [
        _read('a'),
        CloudyStep(
          id: 'b',
          kind: CloudyStepKind.command,
          words: 'Running b',
          state: CloudyStepState.running,
          since: DateTime.now().subtract(const Duration(seconds: 125)),
        ),
      ],
    );
    await run(tester, 900);
    expect(find.textContaining('2:05'), findsOneWidget);
    expect(figure, findsOneWidget);
  });

  testWidgets('a press on the line opens what the step at work wrote so far', (
    tester,
  ) async {
    await show(
      tester,
      () => [_read('a'), _read('b', state: CloudyStepState.running)],
    );
    await run(tester, 600);
    await tester.tap(find.text('Reading b'));
    await run(tester, 900);
    expect(find.text('what stands in b'), findsOneWidget);
  });

  testWidgets('several at work: the line names the newest and counts the '
      'others, and each goes into the group when it ends', (tester) async {
    final over = <String>{};
    CloudyStep one(String file) => _read(
      file,
      state: over.contains(file)
          ? CloudyStepState.done
          : CloudyStepState.running,
    );
    await show(tester, () => [one('a'), one('b'), one('c')]);
    await run(tester, 600);
    expect(readable(tester), ['Reading c, running, and 2 more']);
    change(() => over.add('c'));
    await run(tester, 900);
    expect(readable(tester), ['Read c', 'Reading b, running, and 1 more']);
    change(() => over.addAll(['a', 'b']));
    await run(tester, 900);
    expect(readable(tester), ['Read 3 files', 'Thinking']);
  });

  testWidgets('steps that end faster than anybody reads are all in the group '
      'at once, with nothing left on its way', (tester) async {
    var at = 0;
    await show(
      tester,
      () => [
        for (var i = 0; i < at; i++) _read('$i'),
        if (at < 10) _read('$at', state: CloudyStepState.running),
      ],
    );
    await run(tester, 600);
    while (at < 10) {
      change(() => at++);
      await run(tester, 150);
      if (at < 10) expect(readable(tester), contains('Reading $at, running'));
    }
    await run(tester, 1000);
    expect(find.textContaining('Reading'), findsNothing);
    expect(readable(tester), ['Read 10 files', 'Thinking']);
    final rail = tester.allRenderObjects.whereType<RenderCloudyRail>().first;
    expect(rail.debugIcons, hasLength(5));
  });

  testWidgets('a long run lets go of a row for a new one where nothing may '
      'travel', (tester) async {
    var many = 6;
    await show(
      tester,
      () => [for (var i = 0; i < many; i++) _read('$i')],
      reduce: true,
    );
    await tapLine(tester);
    await run(tester, 600);
    expect(find.text('Read 5').hitTestable(), findsOneWidget);
    change(() => many = 7);
    await run(tester, 900);
    expect(find.text('Read 6').hitTestable(), findsOneWidget);
    expect(find.text('Read 1').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('a title holds what was done and nothing else', () {
    CloudyStep step(
      CloudyStepKind kind,
      String words, {
      String? file,
      CloudyStepState state = CloudyStepState.done,
    }) => CloudyStep(
      id: Object(),
      kind: kind,
      words: words,
      file: file,
      state: state,
    );
    const words = CloudyStepsWords();
    CloudyStep edit(String file, [String? words]) =>
        step(CloudyStepKind.change, words ?? 'Edited $file', file: file);
    for (final (steps, title) in [
      (
        [
          for (var i = 0; i < 32; i++) step(CloudyStepKind.read, 'Read $i'),
          for (var i = 0; i < 4; i++) edit('$i'),
          step(CloudyStepKind.command, 'Ran it', state: CloudyStepState.failed),
        ],
        'Edited 4 files, read 32 files',
      ),
      // Two changes of one file, told by its name or by the same words.
      ([edit('a'), edit('a', 'Edited it again')], 'Edited a file'),
      (
        [
          step(CloudyStepKind.read, 'Read a'),
          step(CloudyStepKind.read, 'Read a'),
          step(CloudyStepKind.search, 'Searched'),
          step(CloudyStepKind.command, 'Ran it'),
          step(CloudyStepKind.command, 'No', state: CloudyStepState.denied),
          step(CloudyStepKind.command, 'Now', state: CloudyStepState.running),
        ],
        'Ran a command, read a file',
      ),
      ([step(CloudyStepKind.thought, 'Thought about it')], null),
    ]) {
      expect(words.titleOf(steps), title);
    }
  });
}
