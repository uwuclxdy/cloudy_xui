// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A message sent while the other side is at work: it waits at the end of the
// chat and stands where it was heard from then on, so that nobody takes an
// answer for one to something it was not. And what the line says by itself
// while somebody has to answer.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);

/// One row of an app's list, which only ever grows at its end.
class _Row {
  _Row(this.id, {this.waits = false});

  final String id;
  bool waits;
  double height = 40;
  Object? heardAfter;
}

void main() {
  late List<_Row> rows;
  late StateSetter change;
  late CloudyChatController chat;

  setUp(() => chat = CloudyChatController());
  tearDown(() => chat.dispose());

  Future<void> show(WidgetTester tester, List<_Row> first) async {
    rows = first;
    tester.view
      ..physicalSize = const Size(400, 600)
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
                controller: chat,
                itemCount: rows.length,
                idAt: (i) => rows[i].id,
                waits: (i) => rows[i].waits,
                heardAfter: (i) => rows[i].heardAfter,
                itemBuilder: (_, i) =>
                    SizedBox(height: rows[i].height, child: Text(rows[i].id)),
                below: const SizedBox(height: 40, child: Text('line')),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// What stands on the screen, from its top to its end.
  List<String> read(WidgetTester tester) {
    final found = [
      for (final e in find.byType(Text).evaluate())
        (
          (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
          (e.widget as Text).data!,
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, id) in found) id];
  }

  testWidgets('messages that wait stay at the end in their order, and stand '
      'where they were heard once they are taken', (tester) async {
    await show(tester, [_Row('ask'), _Row('work')]);
    change(() => rows = [...rows, _Row('one', waits: true)]);
    chat.sent('one');
    await tester.pumpAndSettle();
    change(() => rows = [...rows, _Row('two', waits: true)]);
    change(() => rows = [...rows, _Row('three', waits: true)]);
    change(() => rows = [...rows, _Row('answer'), _Row('more')]);
    await tester.pumpAndSettle();
    expect(read(tester), [
      ...['ask', 'work', 'answer', 'more', 'line', 'one', 'two', 'three'],
    ]);

    // One is taken back, the next one taken in the frame in which its first
    // answer comes.
    change(() {
      rows
        ..removeWhere((row) => row.id == 'two')
        ..firstWhere((row) => row.id == 'one').waits = false
        ..add(_Row('answer to one'));
    });
    await tester.pumpAndSettle();
    const heard = ['ask', 'work', 'answer', 'more', 'one', 'answer to one'];
    expect(read(tester), [...heard, 'line', 'three']);

    // What it was heard after leaves: it keeps its place.
    change(() => rows.removeWhere((row) => row.id == 'more'));
    change(() => rows.last.height = 50);
    await tester.pumpAndSettle();
    expect(read(tester), [
      ...['ask', 'work', 'answer', 'one', 'answer to one', 'line', 'three'],
    ]);
  });

  testWidgets('a chat that is opened again has every message where it was '
      'heard', (tester) async {
    await show(tester, [
      _Row('ask'),
      _Row('one')..heardAfter = 'work',
      // Taken together with the one before it.
      _Row('two')..heardAfter = 'one',
      _Row('three', waits: true),
      _Row('work'),
      _Row('answer'),
    ]);
    expect(read(tester), [
      ...['ask', 'work', 'one', 'two', 'answer', 'line', 'three'],
    ]);
  });

  testWidgets('whoever stands at the end goes along with a line that comes as '
      'the chat has just caught up with the last one', (tester) async {
    for (final pause in [20, 21, 22]) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, [for (var i = 0; i < 30; i++) _Row('$i')]);
      for (var i = 0; i < 6 * pause; i++) {
        if (i % pause == 0) change(() => rows.last.height += 24);
        await tester.pump(_frame);
      }
      await tester.pumpAndSettle();
      expect(chat.atEnd, isTrue, reason: 'a line every $pause frames');
    }
  });

  testWidgets('for whoever stands at the end, the line and what waits under it '
      'stand still while an answer grows over them', (tester) async {
    for (final still in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await show(tester, [
        for (var i = 0; i < 30; i++) _Row('$i'),
        _Row('waits', waits: true),
      ]);
      double top(String id) => tester.getTopLeft(find.text(id)).dy;
      final (line, waits) = (top('line'), top('waits'));
      // Lines slower and faster than the chat goes, and a tall block at once.
      for (final (grows, pause) in [(24.0, 30), (24.0, 5), (200.0, 40)]) {
        for (var i = 0; i < 4 * pause; i++) {
          if (i % pause == 0) change(() => rows[29].height += grows);
          await tester.pump(_frame);
          expect(top('line'), moreOrLessEquals(line, epsilon: 0.5));
          expect(top('waits'), moreOrLessEquals(waits, epsilon: 0.5));
        }
        await tester.pumpAndSettle();
      }
      expect(top('29') + rows[29].height, lessThanOrEqualTo(line));
    }
  });

  testWidgets('the line says who is waited for, and that an answer comes, '
      'without the app', (tester) async {
    const question = CloudyQuestion(
      'Which one?',
      options: [CloudyQuestionOption('This'), CloudyQuestionOption('That')],
    );
    CloudyStep push(CloudyAskState state) => CloudyStep(
      id: 'push',
      kind: CloudyStepKind.command,
      words: 'Pushed',
      ask: CloudyStepAsk(
        title: 'Run a command',
        state: state,
        allowed: state == CloudyAskState.open ? null : false,
        onAllow: ({required always}) {},
        onDeny: () {},
      ),
    );
    Widget asks(List<CloudyQuestion> questions, CloudyAskState state) =>
        CloudyQuestionCard(
          questions: questions,
          state: state,
          onAnswer: (_) {},
        );
    Widget text({required bool arriving}) => CloudyArrivingText(
      arriving: arriving,
      child: const Text('It went through.'),
    );
    var last = asks(const [question], CloudyAskState.open);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return CloudyChatView(
                itemCount: 2,
                idAt: (i) => i,
                itemBuilder: (_, i) => i == 0 ? const Text('Hello') : last,
                below: const CloudyNowLine(semanticLabel: 'nothing'),
              );
            },
          ),
        ),
      ),
    );
    for (final (now, said) in [
      (last, 'Waiting for your answer'),
      (asks(const [question], CloudyAskState.sending), 'nothing'),
      (
        asks(const [question, question], CloudyAskState.refused),
        'Waiting for your answers',
      ),
      (asks(const [question], CloudyAskState.answered), 'nothing'),
      (
        CloudySteps(steps: [push(CloudyAskState.open)]),
        'Waiting for permission',
      ),
      (CloudySteps(steps: [push(CloudyAskState.sending)]), 'nothing'),
      (text(arriving: true), 'Writing'),
      (text(arriving: false), 'nothing'),
    ]) {
      change(() => last = now);
      await tester.pump();
      await tester.pump(_frame);
      expect(
        tester.getSemantics(find.byType(CloudyNowLine)).label,
        said,
        reason: '$now',
      );
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
