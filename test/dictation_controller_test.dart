// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A voice in a typing box: no spoken word is lost whatever ends it, nothing is
// sent that nobody meant to send, the microphone is open only while the box
// shows it, and a phone in a silent room draws nothing.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/drawn_frames.dart';

/// A microphone and what understands it, answered by the test.
class _Recogniser {
  final List<String> calls = [];
  Completer<CloudyMicrophone>? opens;
  FutureOr<String?> Function() reads = () => null;

  Future<CloudyMicrophone> open() async {
    calls.add('open');
    return await opens?.future ?? CloudyMicrophone.open;
  }

  Future<String?> finish() async {
    calls.add('finish');
    return await reads();
  }

  Future<void> close() async => calls.add('close');
}

/// A page that takes what it made with it.
class _Home extends StatefulWidget {
  const _Home({required this.onGone, required this.child});

  final VoidCallback onGone;
  final Widget child;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  @override
  void dispose() {
    widget.onGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Page {
  _Page(this.tester, {String draft = '', int? cursor})
    : box = CloudyComposerController(text: draft) {
    box.text.selection = TextSelection.collapsed(
      offset: cursor ?? draft.length,
    );
  }

  final WidgetTester tester;
  final CloudyComposerController box;
  final _Recogniser mic = _Recogniser();
  final List<String> sent = [];

  /// Whether the controller goes with its page.
  bool owned = true;

  late final CloudyDictationController voice = CloudyDictationController(
    box: box,
    onListen: mic.open,
    onFinish: mic.finish,
    onCancel: mic.close,
  );

  Future<void> show() async {
    addTearDown(box.dispose);
    addTearDown(() {
      if (!owned) voice.dispose();
    });
    void send() => sent.add(box.take());
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          builder: (context, app) => CloudyToastStack(child: app!),
          home: _Home(
            onGone: () {
              if (owned) voice.dispose();
            },
            child: CloudyScreen(
              body: (_, _) => const SizedBox.expand(),
              foot: ListenableBuilder(
                listenable: voice,
                builder: (context, _) => CloudyComposer(
                  controller: box,
                  trailing: CloudyMicrophoneButton(voice),
                  line: voice.line,
                  dictation: voice.view(onSend: send),
                  onSend: send,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> wait([int milliseconds = 700]) async {
    for (var i = 0; i < milliseconds; i += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> press(String label) async {
    await tester.tap(find.bySemanticsLabel(label).last, warnIfMissed: false);
    await wait(300);
  }

  Future<void> leave() => tester.pumpWidget(const SizedBox());

  Future<void> speak(String words) async {
    await press('Speak');
    voice
      ..level.value = 0.5
      ..hear(words);
    await wait(300);
  }
}

void main() {
  for (final (name, end) in <(String, Future<void> Function(_Page))>[
    ('the check', (page) => page.press('Done')),
    ('a call', (page) async => page.voice.interrupt()),
    (
      'the app going to the back',
      (page) async {
        const away = [AppLifecycleState.inactive, AppLifecycleState.hidden];
        final app = page.tester.binding;
        away.forEach(app.handleAppLifecycleStateChanged);
        away.reversed.forEach(app.handleAppLifecycleStateChanged);
        app.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      },
    ),
    ('the page going', (page) => page.leave()),
    (
      'the page going without what listens',
      (page) {
        page.owned = false;
        return page.leave();
      },
    ),
    (
      'the page going while they are checked',
      (page) async {
        page.mic.reads = () => Completer<String?>().future;
        page.voice.keep();
        await page.wait(100);
        await page.leave();
      },
    ),
    (
      'the page going while they settle',
      (page) async {
        page.voice.keep();
        await page.wait(100);
        expect(page.voice.state, CloudyDictationState.settled);
        await page.leave();
      },
    ),
    (
      'a reading that fails',
      (page) async {
        page.mic.reads = () => throw const FormatException('no reading');
        await page.press('Done');
        expect(page.tester.takeException(), isFormatException);
      },
    ),
    ('a long silence', (page) => page.wait(61000)),
  ]) {
    testWidgets('$name leaves the words in the draft, once, where the cursor '
        'was, and the microphone shut', (tester) async {
      final page = _Page(tester, draft: 'one four', cursor: 3);
      await page.show();
      await page.speak('two three');
      await end(page);
      await tester.pump(const Duration(seconds: 1));
      expect(page.box.text.text, 'one two three four');
      expect(page.mic.calls.first, 'open');
      expect(page.mic.calls, anyOf(contains('finish'), contains('close')));
      expect(page.sent, isEmpty);
    });
  }

  testWidgets('words thrown away come back into the draft on Undo, also those '
      'that stood in it for a moment', (tester) async {
    final page = _Page(tester, draft: 'one four', cursor: 3);
    await page.show();
    for (final settled in [false, true]) {
      await page.speak('two three');
      if (settled) {
        page.voice.keep();
        await page.wait(100);
        expect(page.voice.state, CloudyDictationState.settled);
      }
      // Once they stand in the box its row is back, and only the app throws
      // them away.
      settled ? page.voice.drop() : await page.press('Discard');
      await page.wait(300);
      expect(page.box.text.text, 'one four');
      await page.press('Undo');
      expect(page.box.text.text, 'one two three four');
      page.box.text.value = const TextEditingValue(
        text: 'one four',
        selection: TextSelection.collapsed(offset: 3),
      );
      await page.wait();
    }
  });

  testWidgets('the arrow sends nothing before there is a word, then the '
      'careful reading, once', (tester) async {
    final page = _Page(tester);
    await page.show();
    page.mic.reads = () => 'Two, three.';
    await page.press('Speak');
    await page.press('Send');
    expect(page.voice.state, CloudyDictationState.listening);
    page.voice.hear('two three');
    await page.wait(100);
    await page.press('Done');
    page.voice
      ..drop()
      ..start();
    await page.wait(100);
    page.voice.hear('two three');
    await page.wait(100);
    // The first press keeps them; the mind changes while they are checked.
    final reading = Completer<String?>();
    page.mic.reads = () => reading.future;
    await page.press('Done');
    await page.press('Send');
    expect(page.sent, isEmpty);
    reading.complete('Two, three.');
    await page.wait();
    expect(page.sent, ['Two, three.']);
    expect(page.box.text.text, isEmpty);
  });

  testWidgets('while the words grow firm the box is its own again: the arrow '
      'sends them once, and the microphone listens anew beside them', (
    tester,
  ) async {
    final page = _Page(tester);
    await page.show();
    for (final sends in [true, false]) {
      await page.speak('two three');
      page.voice.keep();
      await page.wait(100);
      expect(page.voice.state, CloudyDictationState.settled);
      await page.press(sends ? 'Send' : 'Speak');
      expect(page.voice.state, sends ? null : CloudyDictationState.listening);
      await page.wait(1000);
    }
    expect(page.sent, ['two three']);
    expect(page.box.text.text, 'two three');
    page.voice.hear('four');
    page.voice.keep();
    await page.wait(1000);
    expect(page.box.text.text, 'two three four');
  });

  testWidgets('what is offered back never lies on a draft', (tester) async {
    final page = _Page(tester, draft: 'one\ntwo\nthree\nfour');
    await page.show();
    await page.speak('five');
    await page.press('Discard');
    page.box.expand();
    await page.wait(1000);
    final box = tester.getRect(find.byType(CloudyComposer));
    expect(box.height, greaterThan(100));
    expect(
      tester.getRect(find.byType(CloudyToast)).bottom,
      box.top - CloudySpace.action,
    );
  });

  testWidgets('a sound no word has come of yet is still checked', (
    tester,
  ) async {
    final page = _Page(tester);
    await page.show();
    page.mic.reads = () => 'Yes.';
    await page.press('Speak');
    page.voice.level.value = 0.5;
    await page.press('Done');
    await page.wait();
    expect(page.box.text.text, 'Yes.');
  });

  testWidgets('a microphone still opening is shut by the cross, and the next '
      'one waits for that', (tester) async {
    final page = _Page(tester);
    await page.show();
    final opens = page.mic.opens = Completer();
    await page.press('Speak');
    await page.press('Discard');
    page.voice.start();
    await page.wait(100);
    expect(page.mic.calls, ['open']);
    page.mic.opens = null;
    opens.complete(CloudyMicrophone.open);
    await page.wait(100);
    expect(page.mic.calls, ['open', 'close', 'open']);
    expect(page.voice.state, CloudyDictationState.listening);
  });

  testWidgets('a microphone that is allowed only once the page has gone is '
      'shut again', (tester) async {
    final page = _Page(tester);
    await page.show();
    page.mic.opens = Completer()..complete(CloudyMicrophone.refused);
    await page.press('Speak');
    expect(find.text('No permission to use the microphone.'), findsOneWidget);
    final opens = page.mic.opens = Completer();
    await page.press('Allow');
    await page.leave();
    opens.complete(CloudyMicrophone.open);
    await tester.pump(const Duration(seconds: 1));
    expect(page.mic.calls, ['open', 'open', 'close']);
  });

  testWidgets('a voice model that is ready opens the microphone only under the '
      'eyes of who waits for it', (tester) async {
    for (final (watched, stays, calls) in [
      (false, false, <String>[]),
      (true, false, <String>[]),
      (true, true, ['open']),
    ]) {
      final page = _Page(tester);
      List<CloudyDownloadRow> models(CloudyDownloadState state) => [
        CloudyDownloadRow(name: 'Small', state: state, share: 0.5),
      ];
      page.voice.models = models(CloudyDownloadState.none);
      await page.show();
      await page.press('Speak');
      expect(find.text('Small'), findsOneWidget);
      page.voice.models = models(CloudyDownloadState.loading);
      if (!watched) page.box.closeShelf();
      await page.wait();
      page.voice.models = models(CloudyDownloadState.ready);
      await page.wait(100);
      if (!stays) page.box.closeShelf();
      await page.wait(1000);
      expect(page.mic.calls, calls, reason: '$watched, $stays');
      await page.leave();
    }
  });

  testWidgets('a voice asks for no frame in a silence, nor out of sight '
      'however loud it is', (tester) async {
    final level = ValueNotifier<double>(0);
    final scroll = ScrollController();
    addTearDown(level.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ListView(
              controller: scroll,
              children: [
                CloudyDictation(
                  state: CloudyDictationState.listening,
                  level: level,
                  heard: 'one two',
                  onKeep: () {},
                  onDrop: () {},
                ),
                const SizedBox(height: 5000),
              ],
            ),
          ),
        ),
      ),
    );
    Future<int> speaking() async {
      var frames = 0;
      for (var i = 0; i < 40; i++) {
        level.value = i.isEven ? 0.8 : 0.3;
        frames += (await drawnIn(tester, 50)).length;
      }
      return frames;
    }

    expect(await speaking(), greaterThan(40));
    level.value = 0.02;
    await drawnIn(tester, 4000);
    expect(await drawnIn(tester, 4000), isEmpty);
    await speaking();
    // Far enough that the list no longer paints it, and still keeps it.
    scroll.jumpTo(140);
    expect(await speaking(), lessThan(4));
  });
}
