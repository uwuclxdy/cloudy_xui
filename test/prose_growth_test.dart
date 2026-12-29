// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An answer arrives a few words at a time, and with each of them the app hands
// the whole of it in anew. What stood already costs nothing, and yet never
// shows or does what is no longer so.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/work.dart';

/// An answer of every kind of block, [words] long at its end, all of it new
/// widgets; its code block copies through [onCopy].
List<Widget> _answer({
  required int words,
  int lines = 40,
  VoidCallback? onCopy,
}) => [
  const CloudyProseHeading(level: 2, text: 'What broke'),
  CloudyProseParagraph(
    TextSpan(
      children: [
        const TextSpan(text: 'The loop reads '),
        CloudyProse.code('auth/session.ts'),
        const TextSpan(text: ', after the body.'),
      ],
    ),
  ),
  CloudyProseList(
    ordered: true,
    items: [
      for (var i = 0; i < 9; i++)
        CloudyProseParagraph(TextSpan(text: 'point $i')),
    ],
  ),
  CloudyProseQuote(child: CloudyProseParagraph(TextSpan(text: 'quoted' * 2))),
  CloudyCodeBlock(
    code: [for (var i = 0; i < lines; i++) 'line $i();'].join('\n'),
    fileName: 'a/b.dart',
    onCopy: () => onCopy?.call(),
  ),
  CloudyProseParagraph(
    TextSpan(text: [for (var i = 0; i < words; i++) 'word$i'].join(' ')),
  ),
];

void main() {
  late StateSetter change;
  late List<Widget> Function() blocks;

  Future<void> pump(WidgetTester tester, {ThemeData? theme}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: theme ?? buildCloudyTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return SingleChildScrollView(
                  child: Column(children: [CloudyProse(children: blocks())]),
                );
              },
            ),
          ),
        ),
      );

  testWidgets('a word more builds and lays out the paragraph it joins, and no '
      'other text', (tester) async {
    var words = 20;
    blocks = () => _answer(words: words);
    await pump(tester);
    change(() => words++);
    final work = await workOf(tester);
    final texts = [
      for (final box in work.layouts)
        if (box is RenderParagraph) box.text.toPlainText(),
    ];
    expect(texts, [for (var i = 0; i < 21; i++) 'word$i'].join(' ').split('|'));
    expect(
      work.builds.whereType<CloudyProseParagraph>(),
      hasLength(1),
      reason: '${tally(work.builds)}',
    );
    expect(work.builds.whereType<CloudyProseHeading>(), isEmpty);
    expect(work.builds.whereType<CloudyProseList>(), isEmpty);
    expect(work.builds.whereType<CloudyPressable>(), isEmpty);
  });

  testWidgets('what stood keeps its place while more arrives: the words of a '
      'list when its tenth item comes, the words of a heading on their lines', (
    tester,
  ) async {
    var items = 9;
    var words = 4;
    const heading = 'What I would change about the backup tonight and after it';
    blocks = () => [
      SizedBox(
        width: 260,
        child: CloudyProse(
          children: [
            CloudyProseHeading(
              level: 1,
              text: heading.split(' ').take(words).join(' '),
            ),
            CloudyProseList(
              ordered: true,
              items: [
                for (var i = 0; i < items; i++)
                  CloudyProseParagraph(TextSpan(text: 'point $i')),
              ],
            ),
          ],
        ),
      ),
    ];
    await pump(tester);
    final before = tester.getTopLeft(find.text('point 0')).dx;
    change(() => items = 12);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('point 0')).dx, before);
    // Where each word begins.
    List<Offset> places() {
      final text = tester.renderObject<RenderParagraph>(
        find.textContaining('What I'),
      );
      return [
        for (final word in RegExp(r'\S+').allMatches(text.text.toPlainText()))
          text
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: word.start,
                  extentOffset: word.start + 1,
                ),
              )
              .single
              .toRect()
              .topLeft,
      ];
    }

    change(() => words++);
    await tester.pump();
    var stood = places();
    while (words < heading.split(' ').length) {
      change(() => words++);
      await tester.pump();
      final now = places();
      expect(now.take(stood.length), stood, reason: '$words words');
      stood = now;
    }
  });

  testWidgets('a line more of code lays out the last lines, not those over '
      'them', (tester) async {
    var lines = 400;
    blocks = () => _answer(words: 1, lines: lines);
    await pump(tester);
    // So many lines come in over some frames.
    await tester.pumpAndSettle();
    change(() => lines++);
    final work = await workOf(tester);
    final texts = [
      for (final box in work.layouts)
        if (box is RenderParagraph) box.text.toPlainText(),
    ];
    expect(texts, hasLength(1));
    expect(
      work.builds.whereType<Text>(),
      hasLength(1),
      reason: '${tally(work.builds)}',
    );
    expect(texts.single, endsWith('line 399();\nline 400();'));
    expect(texts.single, isNot(contains('line 0();')));
  });

  testWidgets(
    'text that stood shows the theme and the text size there are now',
    (tester) async {
      blocks = () => _answer(words: 3);
      await pump(tester);
      Color? heading() => tester
          .renderObject<RenderParagraph>(
            find.text('What broke', findRichText: true),
          )
          .text
          .style!
          .color;
      double code() => tester
          .getSize(
            find
                .descendant(
                  of: find.byType(CloudyCodeBlock),
                  matching: find.byWidgetPredicate((w) => w is RichText),
                )
                .last,
          )
          .height;
      expect(heading(), cloudyMocha.text);
      final small = code();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, theme: buildCloudyTheme(brightness: Brightness.light));
      await tester.pumpAndSettle();
      expect(heading(), cloudyLatte.text);
      expect(code(), closeTo(2 * small, 1));
    },
  );

  testWidgets('the copy button of code that stood runs the write of now', (
    tester,
  ) async {
    final ran = <String>[];
    var write = () => ran.add('the first');
    blocks = () => _answer(words: 3, onCopy: write);
    await pump(tester);
    change(() => write = () => ran.add('the second'));
    await tester.pump();
    final copy = find.bySemanticsLabel('Copy code');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pump();
    expect(ran, ['the second']);
    await tester.pumpAndSettle(CloudyMotion.copied);
  });
}
