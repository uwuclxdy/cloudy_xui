// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What somebody has written is never lost: not by a refusal, a voice, a lock,
// a box that closes or a page that goes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/composer_page.dart';

CloudyComposerController _box([String text = '']) {
  final box = CloudyComposerController(text: text);
  addTearDown(box.dispose);
  return box;
}

CloudyDictation _speech(
  ValueListenable<double> level, {
  CloudyDictationState state = CloudyDictationState.listening,
  String heard = 'spoken words',
  VoidCallback? onKeep,
}) => CloudyDictation(
  state: state,
  level: level,
  heard: heard,
  onKeep: onKeep ?? () {},
  onDrop: () {},
);

void main() {
  testWidgets('a message refused while the next one is written stays in the '
      'chat, and both texts are whole', (tester) async {
    final box = _box('the first');
    final page = await pumpComposer(tester, box);
    page.send('a');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), 'the second');
    expect(page.refuse('a'), isFalse);
    await tester.pumpAndSettle();
    expect(box.text.text, 'the second');
    expect(find.text('the first'), findsOneWidget);

    // Once the box is free it takes it back.
    page.send('b');
    await tester.pumpAndSettle();
    expect(page.refuse('a'), isTrue);
    await tester.pumpAndSettle();
    expect(box.text.text, 'the first');
    expect(find.text('the second'), findsOneWidget);
  });

  testWidgets('a refused message mixes with nothing begun since', (
    tester,
  ) async {
    final level = ValueNotifier<double>(0);
    addTearDown(level.dispose);
    final box = _box();
    final page = await pumpComposer(tester, box);
    for (final (name, begin, end, taken) in [
      ('blanks', () => box.text.text = ' \n', box.text.clear, true),
      ('files', () => page.files = ['a.txt'], () => page.files = [], false),
      (
        'a voice',
        () => page.dictation = _speech(level),
        () => page.dictation = null,
        false,
      ),
    ]) {
      page.change(begin);
      await tester.pump(const Duration(milliseconds: 400));
      expect(box.giveBack('refused'), taken, reason: name);
      page.change(end);
      await tester.pump(const Duration(milliseconds: 400));
      box.text.clear();
    }
  });

  testWidgets('a draft outlives a voice that is thrown away, a lock, the box '
      'closing and another page', (tester) async {
    final level = ValueNotifier<double>(0);
    addTearDown(level.dispose);
    const draft = 'one\ntwo\nthree';
    final box = _box(draft);
    final page = await pumpComposer(tester, box);
    for (final (name, begin, end) in [
      (
        'a voice',
        () => page.dictation = _speech(level),
        () => page.dictation = null,
      ),
      ('a lock', () => page.locked = 'Read only.', () => page.locked = null),
      ('closing', box.expand, box.close),
    ]) {
      page.change(begin);
      await frames(tester, const Duration(milliseconds: 120));
      page.change(end);
      await tester.pumpAndSettle();
      expect(box.text.text, draft, reason: name);
      expect(find.text(draft), findsOneWidget, reason: name);
    }
    await tester.pumpWidget(const SizedBox());
    await pumpComposer(tester, box);
    expect(find.text(draft), findsOneWidget);
  });

  testWidgets('a letter typed over a voice ends it once and is kept', (
    tester,
  ) async {
    final level = ValueNotifier<double>(0);
    addTearDown(level.dispose);
    final box = _box('so ');
    final page = await pumpComposer(tester, box);
    box.focus.requestFocus();
    await tester.pump();
    var kept = 0;
    page.change(() => page.dictation = _speech(level, onKeep: () => kept++));
    await tester.pump(const Duration(milliseconds: 300));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'so x',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    expect(kept, 1);
    page.change(
      () => page.dictation = _speech(
        level,
        state: CloudyDictationState.checking,
        onKeep: () => kept++,
      ),
    );
    await tester.pump();
    box.add('Spoken words.');
    page.change(() => page.dictation = null);
    await tester.pumpAndSettle();
    expect(kept, 1);
    expect(box.text.text, 'so x Spoken words.');
  });

  test(
    'words added stand where the cursor is, parted from their neighbours',
    () {
      for (final (text, selection, whole) in [
        ('', const TextSelection.collapsed(offset: 0), 'new'),
        ('one', const TextSelection.collapsed(offset: -1), 'one new'),
        ('one two', const TextSelection.collapsed(offset: 3), 'one new two'),
        ('one\ntwo', const TextSelection.collapsed(offset: 4), 'one\nnew two'),
        (
          'one bad two',
          const TextSelection(baseOffset: 4, extentOffset: 7),
          'one new two',
        ),
      ]) {
        final box = CloudyComposerController();
        box.text.value = TextEditingValue(text: text, selection: selection);
        box.add('new');
        expect(box.text.text, whole, reason: text);
        expect(
          box.text.selection.extentOffset,
          whole.indexOf('new') + 3,
          reason: text,
        );
        box.dispose();
      }
    },
  );
}
