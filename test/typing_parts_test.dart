// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The parts round the typing box, each alone in a bare app: a file, a voice, a
// download. Which press does what, and what is said of what is only seen.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

Future<void> _pump(WidgetTester tester, Widget child, {Brightness? theme}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Theme(
          data: buildCloudyTheme(brightness: theme ?? Brightness.dark),
          child: Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 360, child: child),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a file: its press opens it, or loads it again when it failed; '
      'the cross takes it out', (tester) async {
    final done = <String>[];
    for (final (state, press, value) in [
      (CloudyAttachmentState.ready, 'open', '48 KB'),
      (CloudyAttachmentState.loading, 'open', '48 KB, Loading'),
      (CloudyAttachmentState.failed, 'retry', '48 KB, Not loaded'),
      (CloudyAttachmentState.expired, 'retry', '48 KB, Expired'),
      (CloudyAttachmentState.refused, 'open', '48 KB, Cannot be sent'),
    ]) {
      done.clear();
      await _pump(
        tester,
        Align(
          child: CloudyAttachmentTile(
            name: 'trace.txt',
            note: '48 KB',
            state: state,
            onPressed: () => done.add('open'),
            onRetry: () => done.add('retry'),
            onRemove: () => done.add('remove'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final name = press == 'retry' ? 'Try again trace.txt' : 'trace.txt';
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)).value,
        value,
        reason: '$state',
      );
      await tester.tapAt(tester.getCenter(find.text('trace.txt')));
      await tester.tap(find.bySemanticsLabel('Remove trace.txt'));
      expect(done, [press, 'remove'], reason: '$state');
    }
  });

  testWidgets('a long name keeps its ending', (tester) async {
    await _pump(
      tester,
      const Align(
        child: CloudyAttachmentTile(name: 'recording-of-the-whole-screen.mp4'),
      ),
    );
    final shown = tester.widget<Text>(
      find.descendant(
        of: find.byType(CloudyAttachmentTile),
        matching: find.byType(Text),
      ),
    );
    expect(shown.data, startsWith('rec'));
    expect(shown.data, endsWith('.mp4'));
    expect(
      tester
          .renderObject<RenderParagraph>(find.text(shown.data!))
          .getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(152 - 2 * 12 - 18 - 10),
    );
  });

  testWidgets('a download: each state runs what its button says', (
    tester,
  ) async {
    final done = <String>[];
    for (final (state, label, press) in [
      (CloudyDownloadState.none, 'Download Small', 'load'),
      (CloudyDownloadState.loading, 'Pause Small', 'pause'),
      (CloudyDownloadState.paused, 'Resume Small', 'load'),
      (CloudyDownloadState.failed, 'Try again Small', 'load'),
      (CloudyDownloadState.ready, 'Delete Small', 'delete'),
    ]) {
      done.clear();
      await _pump(
        tester,
        CloudyDownloadRow(
          name: 'Small',
          size: '103 MB',
          state: state,
          share: 0.42,
          onLoad: () => done.add('load'),
          onPause: () => done.add('pause'),
          onDelete: () => done.add('delete'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final button = find.bySemanticsLabel(label);
      await tester.tap(button);
      expect(done, [press], reason: '$state');
      expect(
        tester.getSemantics(button).value,
        state == CloudyDownloadState.loading ||
                state == CloudyDownloadState.paused
            ? '42%'
            : '',
        reason: '$state',
      );
    }
  });

  testWidgets('a voice: while the words are put right only throwing them away '
      'works, and the line stands still under reduced motion', (tester) async {
    final level = ValueNotifier<double>(0.5);
    addTearDown(level.dispose);
    final done = <String>[];
    Widget voice(CloudyDictationState state) => CloudyDictation(
      state: state,
      level: level,
      heard: 'hello',
      onKeep: () => done.add('keep'),
      onDrop: () => done.add('drop'),
      onSend: () => done.add('send'),
    );
    Future<void> pressAll() async {
      for (final label in ['Done', 'Send', 'Discard']) {
        await tester.tap(find.bySemanticsLabel(label), warnIfMissed: false);
        await tester.pump();
      }
    }

    await _pump(tester, voice(CloudyDictationState.listening));
    await tester.pump(const Duration(milliseconds: 200));
    await pressAll();
    expect(done, ['keep', 'send', 'drop']);
    done.clear();
    await _pump(tester, voice(CloudyDictationState.checking));
    await tester.pump(const Duration(milliseconds: 500));
    await pressAll();
    expect(done, ['drop']);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: Theme(
          data: buildCloudyTheme(),
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Material(child: voice(CloudyDictationState.listening)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final brightness in Brightness.values) {
    test('$brightness: every new pair of ink and ground is told apart', () {
      final p = buildCloudyTheme(brightness: brightness)
          .extension<CloudyTokens>()!
          .palette;
      for (final (name, ink, ground, least) in [
        ('a line that warns', p.warning, p.surface1, 4.5),
        ('a line that is red', p.dangerText, p.surface1, 4.5),
        ('a quiet line', p.text3, p.surface1, 4.5),
        ('spoken words', p.text4, p.surface1, 4.5),
        ('the name of a tool', p.text2, p.surface2, 4.5),
        ('the check of a voice', p.onInk, p.ink, 4.5),
        ('the arrow', p.inkOnEye, p.eye, 3.0),
        ('the cross of a file', p.text2, p.surface3, 3.0),
        ('a rim', p.accent, p.surface1, 3.0),
      ]) {
        expect(
          contrastRatio(ink, ground),
          greaterThanOrEqualTo(least),
          reason: name,
        );
      }
    });
  }
}
