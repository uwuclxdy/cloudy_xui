// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The question card: an answer goes out once and to the question it was given
// to, what was picked and typed survives everything but the answer, and the
// list round the card never pulls a row from under a finger.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show OpacityLayer;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';

const _frame = Duration(milliseconds: 16);

const _cookie = CloudyQuestion(
  'Which cookie should win?',
  options: [
    CloudyQuestionOption('The newest', note: 'Nobody gets logged out'),
    CloudyQuestionOption('The site one'),
    CloudyQuestionOption('Neither'),
  ],
);

final List<CloudyQuestion> _three = [
  const CloudyQuestion(
    'Where to?',
    id: 'where',
    options: [CloudyQuestionOption('Back'), CloudyQuestionOption('Account')],
  ),
  const CloudyQuestion(
    'Which tests?',
    id: 'tests',
    several: true,
    options: [
      CloudyQuestionOption('Two tabs', id: 1),
      CloudyQuestionOption('Old cookie', id: 2),
      CloudyQuestionOption('Password', id: 3),
    ],
  ),
  CloudyQuestion(
    'How?',
    id: 'how',
    note: true,
    options: [
      CloudyQuestionOption('On login', preview: (_) => const Text('clear()')),
      CloudyQuestionOption('New name', preview: (_) => const Text('sid2')),
    ],
  ),
];

/// The app round the card.
class _App extends ChangeNotifier {
  List<CloudyQuestion> questions = const [_cookie];
  CloudyAskState state = CloudyAskState.open;
  List<CloudyAnswer>? answers;
  String? reason;
  bool reopen = false;
  VoidCallback? onSkip;
  final List<List<CloudyAnswer>> sent = [];

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Takes an answer the way an app does.
  void take(List<CloudyAnswer> given) => change(() {
    sent.add(given);
    answers = given;
    state = CloudyAskState.sending;
  });
}

Widget _card(_App app) => CloudyQuestionCard(
  questions: app.questions,
  state: app.state,
  answers: app.answers,
  reason: app.reason,
  reopen: app.reopen,
  onSkip: app.onSkip,
  onAnswer: app.take,
);

Future<void> _pump(
  WidgetTester tester,
  _App app, {
  Widget Function(Widget card)? around,
  double scale = 1,
  bool still = false,
}) async {
  if (tester.view.devicePixelRatio != 1) {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: still,
        ),
        child: child!,
      ),
      home: Material(
        child: ListenableBuilder(
          listenable: app,
          builder: (context, _) =>
              around?.call(_card(app)) ??
              SingleChildScrollView(child: _card(app)),
        ),
      ),
    ),
  );
  await _run(tester, 600);
}

Future<void> _run(WidgetTester tester, int ms) async {
  for (var at = 0; at < ms; at += 16) {
    await tester.pump(_frame);
  }
}

/// Lets every movement end, the wait after it included.
Future<void> _rest(WidgetTester tester) => _run(tester, 900);

double _tall(WidgetTester tester) =>
    tester.getSize(find.byType(CloudyQuestionCard)).height;

void main() {
  testWidgets('how an ask stands is drawn, and a screen reader hears it', (
    tester,
  ) async {
    final app = _App()
      ..answers = const [
        CloudyAnswer('Which cookie should win?', options: ['Neither']),
      ];
    await _pump(tester, app);
    for (final (state, says) in [
      (CloudyAskState.slow, 'No answer yet.'),
      (CloudyAskState.elsewhere, 'Answered elsewhere'),
      (CloudyAskState.expired, 'Nobody answered in time.'),
    ]) {
      app.change(() => app.state = state);
      await _rest(tester);
      expect(find.semantics.byLabel(says), findsOneWidget);
      expect(find.text(says), findsNothing);
    }
  });

  testWidgets('one tap answers once, whatever the finger does next', (
    tester,
  ) async {
    final app = _App();
    // An app that takes a while to say so.
    await tester.pumpWidget(const SizedBox());
    await _pump(
      tester,
      app,
      around: (_) => SingleChildScrollView(
        child: CloudyQuestionCard(
          questions: app.questions,
          onAnswer: app.sent.add,
        ),
      ),
    );
    await tester.tap(find.text('The site one'));
    await tester.tap(find.text('The site one'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Neither'));
    expect(app.sent, [
      const [
        CloudyAnswer('Which cookie should win?', options: ['The site one']),
      ],
    ]);
  });

  testWidgets('the second half of a double tap sends nothing, however soon the '
      'app refuses, and another try goes out', (tester) async {
    for (final many in [false, true]) {
      final app = _App()..questions = [_cookie, if (many) _three.first];
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        app,
        around: (_) => SingleChildScrollView(
          child: CloudyQuestionCard(
            questions: app.questions,
            state: app.state,
            onAnswer: (given) => app.change(() {
              app.sent.add(given);
              app.state = CloudyAskState.refused;
            }),
          ),
        ),
      );
      if (many) {
        for (final option in ['Neither', 'Back']) {
          await tester.tap(find.text(option));
          await _rest(tester);
        }
      }
      final button = find.text(many ? 'Send' : 'Neither');
      await tester.tap(button);
      await _run(tester, 100);
      await tester.tap(button);
      expect(app.sent, hasLength(1), reason: 'the double tap, many: $many');
      await _run(tester, 300);
      await tester.tap(button);
      expect(app.sent, hasLength(2), reason: 'the other try, many: $many');
    }
  });

  testWidgets('a question that takes the place of another under the finger is '
      'not answered by that tap', (tester) async {
    final app = _App();
    await _pump(tester, app);
    final at = tester.getCenter(find.text('The newest'));
    app.change(
      () => app.questions = const [
        CloudyQuestion(
          'Delete all of it?',
          options: [CloudyQuestionOption('Yes'), CloudyQuestionOption('No')],
        ),
      ],
    );
    await _run(tester, 96);
    await tester.tapAt(at);
    await _run(tester, 100);
    expect(app.sent, isEmpty);
    await _run(tester, 400);
    await tester.tapAt(at);
    expect(app.sent.single.single.options, ['Yes']);
  });

  testWidgets('a choice that has just moved under the finger is not picked by '
      'it, however long that stays down', (tester) async {
    final app = _App();
    final above = ValueNotifier<double>(0);
    addTearDown(above.dispose);
    await _pump(
      tester,
      app,
      around: (card) => SingleChildScrollView(
        child: Column(
          children: [
            ValueListenableBuilder(
              valueListenable: above,
              builder: (_, height, _) => SizedBox(height: height),
            ),
            card,
          ],
        ),
      ),
    );
    final first = tester.getCenter(find.text('The newest'));
    final second = tester.getCenter(find.text('The site one'));
    late Offset at;
    // By one choice, and by so much that the finger was nowhere near.
    for (final by in [second.dy - first.dy, 200.0]) {
      at = first.translate(0, by);
      above.value = 0;
      await _rest(tester);
      above.value = by;
      await _run(tester, 32);
      final finger = await tester.startGesture(at);
      await _run(tester, 300);
      await finger.up();
      await _run(tester, 100);
      expect(app.sent, isEmpty, reason: 'moved by $by');
    }
    await tester.tapAt(at);
    expect(app.sent.single.single.options, ['The newest']);
  });

  testWidgets('a second tap right on the last choice of the last question does '
      'not send what is to be looked over', (tester) async {
    final app = _App()..questions = [_three.first, _cookie];
    await _pump(tester, app);
    await tester.tap(find.text('Back'));
    await _rest(tester);
    final at = tester.getCenter(find.text('Neither'));
    await tester.tapAt(at);
    await _run(tester, 60);
    await tester.tapAt(at);
    await _run(tester, 400);
    expect(app.sent, isEmpty);
    // The same place, so that the tap above did come to it.
    await tester.tapAt(at);
    expect(app.sent, hasLength(1));
  });

  testWidgets('a refused answer opens the card again with the reason, the '
      'answer still there, and goes out again', (tester) async {
    final app = _App();
    await _pump(tester, app);
    final open = _tall(tester);
    await tester.enterText(find.byType(EditableText), 'The later one.');
    await _run(tester, 400);
    await tester.tap(find.bySemanticsLabel('Send'));
    await _rest(tester);
    const given = [
      CloudyAnswer('Which cookie should win?', words: 'The later one.'),
    ];
    expect(app.sent, [given]);
    expect(_tall(tester), lessThan(open / 2));

    app.change(
      () => app
        ..state = CloudyAskState.refused
        ..reason = 'The session is busy.',
    );
    // Turned round while it still folds, it goes on from where it stands.
    await _rest(tester);
    expect(find.text('The session is busy.'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'The later one.',
    );
    await tester.tap(find.bySemanticsLabel('Send'));
    expect(app.sent, [given, given]);
  });

  testWidgets('several go step by step: skipped, picked, written and noted '
      'come back under their own names', (tester) async {
    final app = _App()..questions = _three;
    await _pump(tester, app);
    await tester.tap(find.bySemanticsLabel('Skip').first);
    await _run(tester, 300);
    await tester.tap(find.text('Password'));
    await tester.pump(_frame);
    await tester.tap(find.text('Two tabs'));
    await tester.pump(_frame);
    await tester.enterText(find.byType(EditableText).at(1), ' a phone too ');
    await _run(tester, 400);
    await tester.tap(find.bySemanticsLabel('Next question').last);
    await _run(tester, 300);
    await tester.tap(find.text('New name'));
    await _run(tester, 500);
    expect(find.text('sid2').hitTestable(), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find
            .byWidgetPredicate(
              (w) => w is CloudyInput && w.placeholder == 'Note (optional)',
            )
            .last,
        matching: find.byType(EditableText),
      ),
      'not v2',
    );
    await tester.pump(_frame);
    expect(app.sent, isEmpty);
    await tester.tap(find.bySemanticsLabel('Pick this one').last);
    await _rest(tester);
    expect(app.sent, isEmpty);
    expect(find.text('Two tabs, Password').hitTestable(), findsOneWidget);
    expect(find.text('a phone too').hitTestable(), findsOneWidget);
    expect(find.text('not v2').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Send').hitTestable());
    await _rest(tester);
    expect(app.sent, [
      const [
        CloudyAnswer('where'),
        CloudyAnswer('tests', options: [1, 3], words: 'a phone too'),
        CloudyAnswer('how', options: ['New name'], note: 'not v2'),
      ],
    ]);
  });

  testWidgets('nothing picked is never sent as an answer', (tester) async {
    final app = _App()..questions = _three;
    await _pump(tester, app);
    for (final _ in _three) {
      await tester.tap(find.bySemanticsLabel('Skip').hitTestable());
      await _rest(tester);
    }
    final warning = find.text('Answer at least one question.').hitTestable();
    expect(warning, findsNothing);
    await tester.tap(find.text('Send').hitTestable());
    await _rest(tester);
    expect(warning, findsOneWidget);
    var skipped = 0;
    app.change(() => app.onSkip = () => skipped++);
    await tester.pump(_frame);
    await tester.tap(find.text('Send').hitTestable());
    await tester.tap(find.text('Send').hitTestable());
    expect(skipped, 1);
    expect(app.sent, isEmpty);
  });

  testWidgets('only Send commits the edited answers, once', (tester) async {
    final app = _App()..questions = [..._three.take(2), _cookie];
    await _pump(
      tester,
      app,
      around: (_) => SingleChildScrollView(
        child: CloudyQuestionCard(
          questions: app.questions,
          onAnswer: app.sent.add,
        ),
      ),
    );
    Future<void> tap(Finder target) async {
      await tester.tap(target.hitTestable());
      await _rest(tester);
    }

    await tap(find.text('Back'));
    await tap(find.text('Old cookie'));
    await tap(find.bySemanticsLabel('Next question').last);
    await tap(find.text('Neither'));
    expect(app.sent, isEmpty);
    await tap(find.text('Where to?'));
    await tap(find.text('Account'));
    await tap(find.text('Which tests?'));
    await tap(find.bySemanticsLabel('Skip'));
    expect(app.sent, isEmpty);
    final send = find.text('Send').hitTestable();
    await tester.tap(send);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(send);
    expect(app.sent, [
      const [
        CloudyAnswer('where', options: ['Account']),
        CloudyAnswer('tests'),
        CloudyAnswer('Which cookie should win?', options: ['Neither']),
      ],
    ]);
    await _rest(tester);
  });

  testWidgets('submitting text or advancing with either arrow reviews without '
      'sending', (tester) async {
    final app = _App()..questions = _three;
    await _pump(tester, app);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.bySemanticsLabel('Next question').first);
      await _rest(tester);
    }
    await tester.enterText(find.byType(EditableText).last, 'My choice');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _rest(tester);
    expect(app.sent, isEmpty);
    for (final end in [false, true]) {
      await tester.tap(find.bySemanticsLabel('Previous question'));
      await _rest(tester);
      final arrows = find.bySemanticsLabel('Review').hitTestable();
      expect(arrows, findsNWidgets(2));
      await tester.tap(end ? arrows.last : arrows.first);
      await _rest(tester);
      expect(app.sent, isEmpty);
    }
    await tester.tap(find.text('Send').hitTestable());
    expect(app.sent, [
      const [
        CloudyAnswer('where'),
        CloudyAnswer('tests'),
        CloudyAnswer('how', words: 'My choice'),
      ],
    ]);
  });

  testWidgets('a refused or reopened set of answers has one live review and '
      'one action per answer', (tester) async {
    final app = _App()
      ..questions = _three
      ..answers = const [
        CloudyAnswer('where', options: ['Back']),
        CloudyAnswer('tests', options: [1, 3]),
        CloudyAnswer('how'),
      ]
      ..reason = 'Try another way'
      ..state = CloudyAskState.refused
      ..reopen = true;
    await _pump(tester, app);
    void review() {
      final title = find.semantics.byLabel('Check your answers');
      expect(title.evaluate().single, isSemantics(isLiveRegion: true));
      for (final label in [
        'Where to?\nBack',
        'Which tests?\nTwo tabs, Password',
        'How?\nSkipped',
        'Send',
      ]) {
        expect(
          find.semantics.byLabel(label).evaluate().single,
          isSemantics(isButton: true, hasTapAction: true),
        );
      }
      expect(
        find.semantics.byLabel('Next question').evaluate().single,
        isSemantics(hasTapAction: false),
      );
    }

    review();
    expect(find.text('Try another way').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Send').hitTestable());
    await _rest(tester);
    app.change(() => app.state = CloudyAskState.answered);
    await _rest(tester);
    await tester.tap(find.text('Back').hitTestable());
    await _rest(tester);
    review();
    await tester.tap(find.text('Send').hitTestable());
    await _rest(tester);
    expect(app.sent, [app.answers]);
    expect(find.semantics.byLabel('Send'), findsNothing);
  });

  // Both draft owners need real eviction from the lazy list, with the fold
  // and page changes settled before each scroll.
  testWidgets('a folded review survives a long scroll, even when empty', (
    tester,
  ) async {
    for (final held in [false, true]) {
      final draft = held ? CloudyQuestionDraft() : null;
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      if (draft != null) addTearDown(draft.dispose);
      final app = _App()..questions = _three;
      var folded = false;
      await _pump(
        tester,
        app,
        around: (_) => ListView.builder(
          controller: scroll,
          itemCount: 60,
          itemBuilder: (context, i) => i == 0
              ? CloudyQuestionCard(
                  questions: app.questions,
                  draft: draft,
                  folded: folded,
                  state: app.state,
                  reason: app.reason,
                  answers: app.answers,
                  onAnswer: app.take,
                )
              : const SizedBox(height: 200),
        ),
      );
      Future<void> away({bool fold = false}) async {
        if (fold) app.change(() => folded = true);
        await _rest(tester);
        scroll.jumpTo(9000);
        await _rest(tester);
        app.change(() => folded = false);
        scroll.jumpTo(0);
        await _rest(tester);
        // A row unfolding above the viewport keeps its neighbours in place.
        if (scroll.offset != 0) {
          scroll.jumpTo(0);
          await _rest(tester);
        }
      }

      for (final _ in _three) {
        await tester.tap(find.bySemanticsLabel('Skip').hitTestable());
        await _rest(tester);
      }
      await away(fold: true);
      await away();
      expect(find.text('Skipped').hitTestable(), findsNWidgets(3));
      await tester.tap(find.text('Where to?').hitTestable());
      await away();
      await tester.tap(find.text('Back').hitTestable());
      await away(fold: true);
      expect(find.semantics.byLabel('Where to?\nBack'), findsOneWidget);
      if (draft != null) expect(draft.page, 2);
      await tester.tap(find.text('Send').hitTestable());
      await away();
      app.change(
        () => app
          ..state = CloudyAskState.refused
          ..reason = 'Try later',
      );
      await _rest(tester);
      expect(find.text('Try later').hitTestable(), findsOneWidget);
      expect(find.semantics.byLabel('Where to?\nBack'), findsOneWidget);
      expect(app.sent, [
        const [
          CloudyAnswer('where', options: ['Back']),
          CloudyAnswer('tests'),
          CloudyAnswer('how'),
        ],
      ]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an answered card is no button, unless it may be opened again', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = _App();
    await _pump(tester, app);
    await tester.tap(find.text('The site one'));
    await _rest(tester);
    app.change(() => app.state = CloudyAskState.answered);
    await _rest(tester);
    final answer = find.semantics.byLabel('The site one');
    expect(
      answer.evaluate().single,
      isSemantics(label: 'The site one', isSelected: true, hasTapAction: false),
    );
    await tester.tap(find.text('The site one'));
    await _rest(tester);
    expect(find.text('Neither').hitTestable(), findsNothing);

    app.change(() => app.reopen = true);
    await _rest(tester);
    expect(
      answer.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isTrue,
    );
    await tester.tap(find.text('The site one'));
    await _rest(tester);
    // The same answer again closes it and sends nothing.
    await tester.tap(find.text('The site one'));
    await _rest(tester);
    expect(find.text('Neither').hitTestable(), findsNothing);
    expect(app.sent.length, 1);
    await tester.tap(find.text('The site one'));
    await _rest(tester);
    await tester.tap(find.text('Neither'));
    expect(app.sent.last.single.options, ['Neither']);
    await _rest(tester);
    // An answer in somebody's own words opens again as well, words in place.
    app.change(
      () => app
        ..state = CloudyAskState.answered
        ..answers = const [
          CloudyAnswer('Which cookie should win?', words: 'Both'),
        ],
    );
    await _rest(tester);
    await tester.tap(find.text('Both').hitTestable());
    await _rest(tester);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Both',
    );
    semantics.dispose();
  });

  testWidgets('words typed survive a long scroll away and a rebuild', (
    tester,
  ) async {
    final app = _App();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _pump(
      tester,
      app,
      around: (card) => ListView.builder(
        controller: scroll,
        itemCount: 60,
        itemBuilder: (context, i) =>
            i == 0 ? card : const SizedBox(height: 200),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Both, by date');
    // A field in focus would keep its row by itself.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump(_frame);
    scroll.jumpTo(9000);
    await _run(tester, 100);
    app.change(() {});
    scroll.jumpTo(0);
    await _run(tester, 100);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Both, by date',
    );
  });

  testWidgets('a note typed under an open preview survives a long scroll '
      'away', (tester) async {
    final app = _App()
      ..questions = [
        CloudyQuestion(
          'Which layout?',
          note: true,
          options: [
            CloudyQuestionOption(
              'Side by side',
              preview: (_) => const Text('preview one'),
            ),
          ],
        ),
      ];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _pump(
      tester,
      app,
      around: (card) => ListView.builder(
        controller: scroll,
        itemCount: 60,
        itemBuilder: (context, i) =>
            i == 0 ? card : const SizedBox(height: 200),
      ),
    );
    await tester.tap(find.text('Side by side'));
    await _rest(tester);
    expect(find.text('preview one'), findsOneWidget);
    // The note field stands in the preview, before the own-words field.
    await tester.enterText(find.byType(EditableText).first, 'Keep it wide');
    // A field in focus would keep its row by itself.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump(_frame);
    scroll.jumpTo(9000);
    await _run(tester, 1600);
    app.change(() {});
    scroll.jumpTo(0);
    await _run(tester, 1600);
    expect(find.text('preview one'), findsOneWidget);
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .first
          .controller
          .text,
      'Keep it wide',
    );
  });

  for (final reverse in [false, true]) {
    testWidgets('while it folds, the row under a finger stays under it, '
        '${reverse ? 'in a list from its end' : 'in a plain list'}', (
      tester,
    ) async {
      final app = _App();
      final scroll = ScrollController(initialScrollOffset: 700);
      addTearDown(scroll.dispose);
      await _pump(
        tester,
        app,
        around: (card) => ListView(
          controller: scroll,
          reverse: reverse,
          children: [
            for (var i = 0; i < 6; i++)
              SizedBox(height: 150, child: Text('before $i')),
            card,
            for (var i = 0; i < 20; i++)
              SizedBox(height: 150, child: Text('after $i')),
          ],
        ),
      );
      final row = find.text('after 1');
      scroll.jumpTo(
        scroll.offset +
            (reverse
                ? 120 - tester.getTopLeft(row).dy
                : tester.getTopLeft(row).dy - 700),
      );
      await _run(tester, 400);
      await tester.tap(find.text('Neither'));
      await tester.pump(_frame);
      final finger = await tester.startGesture(
        tester.getTopLeft(row) + const Offset(10, 10),
      );
      // Past the slop first: a list takes that much before it follows.
      await finger.moveBy(const Offset(0, -20));
      await tester.pump(_frame);
      final before = tester.getTopLeft(row).dy;
      final open = _tall(tester);
      for (var i = 1; i <= 20; i++) {
        await finger.moveBy(const Offset(0, -3));
        await tester.pump(_frame);
        expect(
          tester.getTopLeft(row).dy,
          moreOrLessEquals(before - 3 * i, epsilon: 0.01),
          reason: 'frame $i',
        );
      }
      expect(_tall(tester), lessThan(open - 60), reason: 'it did fold');
      await finger.up();
      await _rest(tester);
      expect(tester.takeException(), isNull);
    });
  }

  for (final host in ['a list', 'a list whose rows glide', 'a sheet']) {
    testWidgets(
      'several questions that come back together leave the row under a '
      'finger where it is, in $host',
      (tester) async {
        final app = _App()..questions = _three;
        final scroll = ScrollController(initialScrollOffset: 700);
        addTearDown(scroll.dispose);
        Widget part(int i, Widget card) => i == 6
            ? card
            : SizedBox(
                height: 150,
                child: Text(i < 6 ? 'before $i' : 'after ${i - 7}'),
              );
        Widget list(Widget card, ScrollController scroll) => ListView(
          controller: scroll,
          children: [for (var i = 0; i < 27; i++) part(i, card)],
        );
        final card = ValueNotifier<Widget>(_card(app));
        addTearDown(card.dispose);
        app.addListener(() => card.value = _card(app));
        await _pump(
          tester,
          app,
          around: (card) => switch (host) {
            'a list' => list(card, scroll),
            'a sheet' => const SizedBox(key: ValueKey('page')),
            _ => CloudyGlideList<int>(
              controller: scroll,
              items: [for (var i = 0; i < 27; i++) i],
              idOf: (i) => i,
              builder: (context, i) => part(i, card),
            ),
          },
        );
        if (host == 'a sheet') {
          unawaited(
            showCloudySheet<void>(
              context: tester.element(find.byKey(const ValueKey('page'))),
              builder: (context, scroll) => ValueListenableBuilder(
                valueListenable: card,
                builder: (context, card, _) => list(card, scroll),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.dragFrom(const Offset(200, 700), const Offset(0, -500));
          await tester.pumpAndSettle();
          Scrollable.of(tester.element(find.textContaining('before').first))
              .position
              .jumpTo(700);
          await tester.pump();
        }
        final row = find.text('after 1');
        // The list whose rows glide learns how high a row is as it shows it,
        // and keeps those in sight where they are meanwhile.
        final asked = find.byType(CloudyQuestionCard);
        for (var i = 0; i < 20 && asked.evaluate().isEmpty; i++) {
          scroll.jumpTo(scroll.offset - 200);
          await tester.pump();
        }
        if (host == 'a list whose rows glide') {
          scroll.jumpTo(scroll.offset - 250);
          await tester.pump();
        }
        // Answered somewhere else, then open again after all.
        for (final state in [
          CloudyAskState.elsewhere,
          CloudyAskState.refused,
        ]) {
          app.change(
            () => app
              ..state = state
              ..reason = 'The session is busy. Try again.'
              ..answers = const [
                CloudyAnswer('where', options: ['Back']),
                CloudyAnswer('tests', options: [1, 3], words: 'a phone too'),
                CloudyAnswer('how', options: ['New name'], note: 'not v2'),
              ],
          );
          await tester.pump(_frame);
          final finger = await tester.startGesture(
            tester.getTopLeft(row) + const Offset(10, 10),
          );
          await finger.moveBy(const Offset(0, -20));
          await tester.pump(_frame);
          final before = tester.getTopLeft(row).dy;
          final tall = _tall(tester);
          for (var i = 1; i <= 26; i++) {
            await finger.moveBy(const Offset(0, -2));
            await tester.pump(_frame);
            expect(
              tester.getTopLeft(row).dy,
              moreOrLessEquals(before - 2 * i, epsilon: 0.01),
              reason: '$state, frame $i',
            );
          }
          expect(_tall(tester), isNot(moreOrLessEquals(tall, epsilon: 20)));
          await finger.moveBy(const Offset(0, 72));
          await finger.up();
          await _rest(tester);
        }
      },
    );
  }

  testWidgets('turned round half way it goes on from where it stands', (
    tester,
  ) async {
    final app = _App();
    await _pump(tester, app);
    await tester.tap(find.text('Neither'));
    await _run(tester, 110);
    final folding = <double>[_tall(tester)];
    app.change(() => app.state = CloudyAskState.refused);
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
      folding.add(_tall(tester));
    }
    // No frame moves further than the fastest one of a whole fold does.
    for (var i = 1; i < folding.length; i++) {
      expect((folding[i] - folding[i - 1]).abs(), lessThan(40));
    }
    // The frame of the turn itself moves nothing yet.
    expect(folding[2], lessThan(folding[1]), reason: 'it still has its speed');
  });

  testWidgets('under reduced motion what leaves fades first, then the room '
      'changes once and nothing travels', (tester) async {
    osRemoveAnimations(tester);
    final app = _App();
    await _pump(tester, app, still: true);
    final open = _tall(tester);
    int faintest() => tester.layers.whereType<OpacityLayer>().fold(
      255,
      (least, layer) => math.min(least, layer.alpha!),
    );

    Future<void> turns(VoidCallback turn) async {
      turn();
      await tester.pump(_frame);
      final from = _tall(tester);
      final lit = <int>[];
      while (_tall(tester) == from) {
        expect(lit.length, lessThan(20), reason: 'it does change its room');
        lit.add(faintest());
        await tester.pump(_frame);
      }
      expect(lit[1], greaterThan(150), reason: 'not gone in one frame');
      expect(lit.last, lessThan(60), reason: 'gone before its room is');
      final to = _tall(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        expect(_tall(tester), to, reason: 'one step, $i');
      }
      expect(faintest(), 255);
    }

    final at = tester.getCenter(find.text('Neither'));
    await tester.tapAt(at);
    await turns(() {});
    expect(_tall(tester), lessThan(open / 2));
    await turns(() => app.change(() => app.state = CloudyAskState.refused));
    expect(_tall(tester), open);
  });

  testWidgets('large text on a small phone fits', (tester) async {
    for (final (size, scale) in [
      (const Size(360, 740), 1.3),
      (const Size(393, 852), 2.0),
    ]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = _App()..questions = _three;
      await _pump(tester, app, scale: scale);
      await tester.tap(find.text('Back'));
      await _rest(tester);
      await tester.tap(find.text('Old cookie'));
      await _rest(tester);
      app.change(() => app.state = CloudyAskState.slow);
      await _rest(tester);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    }
  });
}
