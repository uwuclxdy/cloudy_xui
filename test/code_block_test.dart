// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a code block owes its reader: a screen reader meets its name, its copy
// button and its code in that order, every line stays one line at every size,
// its numbers are no part of the code, and a finger reaches the button.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_row.dart' show CloudyCodeRow;
import 'package:cloudy_xui/src/copy_beat.dart' show CloudyCopyGlyph;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/hit_ring.dart';

Widget _page(List<Widget> children, {double scale = 1}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(
      body: SizedBox(width: 360, child: ListView(children: children)),
    ),
  ),
);

void main() {
  testWidgets('a reader meets the name, the copy button and the code of each '
      'block in that order, and no line number', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _page([
        CloudyCodeBlock(
          code: 'first();\nthen();',
          fileName: 'lib/a.dart',
          language: 'dart',
          firstLine: 7,
          onCopy: () {},
        ),
        CloudyCodeBlock(code: 'bare();', onCopy: () {}),
        const CloudyCodeBlock(code: 'still();', language: 'sh'),
      ]),
    );
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty)
            (node.label, node.flagsCollection.isButton),
      ],
      [
        ('lib/a.dart', false),
        ('Copy code', true),
        ('first();\nthen();', false),
        ('Copy code', true),
        ('bare();', false),
        ('sh', false),
        ('still();', false),
      ],
    );
    handle.dispose();
  });

  testWidgets('each number stands beside its line, long code, wide signs and '
      'large text included', (tester) async {
    for (final scale in [1.0, 2.0]) {
      final code = [
        for (var i = 0; i < 60; i++)
          if (i == 3) '名前 = "🙂";' else 'line $i ${'x' * (i * 3)}',
      ].join('\n');
      await tester.pumpWidget(
        _page([CloudyCodeBlock(code: code, firstLine: 98)], scale: scale),
      );
      final paragraphs = tester
          .renderObjectList<RenderParagraph>(
            find.byWidgetPredicate((w) => w is RichText),
          )
          .toList();
      final tops = <String, double>{};
      for (final paragraph in paragraphs) {
        final text = paragraph.text.toPlainText();
        var at = 0;
        for (final line in text.split('\n')) {
          final caret = paragraph.localToGlobal(
            paragraph.getOffsetForCaret(TextPosition(offset: at), Rect.zero),
          );
          tops[line] = caret.dy;
          at += line.length + 1;
        }
      }
      for (final (number, start) in [
        ('98', 'line 0 '),
        ('101', '名前'),
        ('102', 'line 4 '),
        ('157', 'line 59 '),
      ]) {
        final line = tops.keys.firstWhere((line) => line.startsWith(start));
        expect(
          tops[number],
          closeTo(tops[line]!, 0.5),
          reason: '$number at $scale',
        );
      }
    }
  });

  testWidgets('no line further down has the number of another one, however far '
      'in the code stands', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final code = [
      for (var signs = 20; signs < 52; signs++) 'go(${'x' * signs});',
    ].join('\n');
    final block = CloudyCodeBlock(code: code, language: 'js', firstLine: 1);
    for (final (where, host) in [
      ('a page', block),
      (
        'a step',
        CloudySteps(
          steps: [
            CloudyStep(
              id: 1,
              kind: CloudyStepKind.read,
              words: 'Read a file',
              details: (_) => block,
            ),
          ],
          opens: CloudyStepsOpen.inPlace,
        ),
      ),
      (
        'a list in a list',
        CloudyProse(
          children: [
            CloudyProseList(
              items: [
                CloudyProseList(ordered: true, items: [block]),
              ],
            ),
          ],
        ),
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(where),
          theme: buildCloudyTheme(),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(CloudySpace.edge),
              children: [host],
            ),
          ),
        ),
      );
      if (where == 'a step') await tester.tap(find.text('Read a file'));
      await tester.pumpAndSettle();
      var numbered = 0;
      for (final row in find.byType(CloudyCodeRow).evaluate()) {
        final CloudyCodeRow(:leads, :turn) = row.widget as CloudyCodeRow;
        numbered += leads.length;
        if (turn != null) continue;
        expect(
          (row.renderObject! as RenderBox).size.height,
          leads.length * 19,
          reason: '$where, from ${leads.first.text}',
        );
      }
      expect(numbered, code.split('\n').length, reason: where);
    }
  });

  testWidgets('a finger finds the copy sign, and none of the code stays under '
      'it', (tester) async {
    for (final (name, language, code) in [
      ('a.sh', null, 'x' * 400),
      (null, 'sh', 'ls'),
      (null, 'sh', 'x' * 400),
      (null, null, '${'x' * 400}\nshort'),
    ]) {
      var copies = 0;
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.android,
          SizedBox(
            width: 360,
            child: CloudyCodeBlock(
              key: UniqueKey(),
              code: code,
              fileName: name,
              language: language,
              onCopy: () => copies++,
            ),
          ),
        ),
      );
      final reason = 'named $name, $language';
      final sign = tester.getRect(find.byType(CloudyCopyGlyph));
      for (final by in const [
        Offset(-23, 0),
        Offset(19, 0),
        // The strip's words stand close under the block's edge.
        Offset(0, -18),
        Offset(0, 21),
      ]) {
        final before = copies;
        await tester.tapAt(sign.center + by);
        await tester.pump();
        expect(copies, before + 1, reason: '$reason, at $by');
      }
      await tester.pumpAndSettle();
      // Code that scrolls comes out from under the sign at the end of its way.
      for (final scroller in tester.stateList<ScrollableState>(
        find.descendant(
          of: find.byType(CloudyCodeBlock),
          matching: find.byType(Scrollable),
        ),
      )) {
        scroller.position.jumpTo(scroller.position.maxScrollExtent);
        await tester.pump();
      }
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.byWidgetPredicate((w) => w is RichText),
      )) {
        for (final box in text.getBoxesForSelection(
          TextSelection(
            baseOffset: 0,
            extentOffset: text.text.toPlainText().length,
          ),
        )) {
          final line = box.toRect().shift(text.localToGlobal(Offset.zero));
          expect(line.overlaps(sign), isFalse, reason: '$reason: $line, $sign');
        }
      }
    }
  });

  testWidgets('a finger on the words of long code moves it sideways, on every '
      'phone', (tester) async {
    final long = 'x' * 400;
    for (final code in [
      CloudyCodeBlock(code: long, firstLine: 1),
      CloudyDiffView(CloudyDiff.between(long, 'y$long'), wraps: false),
    ]) {
      await tester.pumpWidget(
        _page([KeyedSubtree(key: UniqueKey(), child: code)]),
      );
      final position = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .map((state) => state.position)
          .firstWhere((position) => position.axis == Axis.horizontal);
      final finger = await tester.startGesture(const Offset(200, 20));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(position.pixels, greaterThan(60), reason: '$code');
      await finger.up();
      await tester.pumpAndSettle();
    }
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('half of the code cannot be copied: the sign comes with the last '
      'line', (tester) async {
    CloudyCodeBlock block({required bool arriving}) => CloudyCodeBlock(
      code: arriving ? 'first();' : 'first();\nlast();',
      language: 'js',
      arriving: arriving,
      onCopy: () {},
    );
    await tester.pumpWidget(_page([block(arriving: true)]));
    expect(find.byType(CloudyCopyGlyph), findsNothing);
    await tester.pumpWidget(_page([block(arriving: false)]));
    expect(find.byType(CloudyCopyGlyph), findsOne);
    await tester.pumpAndSettle();
  });

  testWidgets('coloured code reads whole, marks over a cut or over each other '
      'included, and every colour reads on its ground', (tester) async {
    final code = [for (var i = 0; i < 30; i++) 'line $i'].join('\n');
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(brightness),
          theme: buildCloudyTheme(brightness: brightness),
          home: Align(
            child: CloudyCodeBlock(
              code: code,
              marks: [
                const CloudyCodeMark(4, 9, CloudyCodeKind.string),
                const CloudyCodeMark(0, 6, CloudyCodeKind.keyword),
                CloudyCodeMark(150, code.length, CloudyCodeKind.comment),
                const CloudyCodeMark(20, 24, CloudyCodeKind.number),
              ],
            ),
          ),
        ),
      );
      final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
      final drawn = StringBuffer();
      final colours = <Color>{};
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.byWidgetPredicate((w) => w is RichText),
      )) {
        if (drawn.isNotEmpty) drawn.write('\n');
        drawn.write(paragraph.text.toPlainText());
        paragraph.text.visitChildren((span) {
          if (span.style?.color case final color?) colours.add(color);
          return true;
        });
      }
      expect(drawn.toString(), code);
      expect(colours, hasLength(4));
      for (final colour in colours) {
        expect(contrastRatio(colour, p.well), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('code that wraps is copied as it was written: long lines whole, '
      'blanks and tabs before them, lines that came in later', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final code = [
      for (var i = 0; i < 40; i++) ...[
        'if (a$i) {',
        '    call(${'argument$i, ' * 9});',
        '',
        '\t\tthen(${'argument$i, ' * 9});',
        '\tb();',
      ],
    ].join('\n');
    for (final shown in [
      CloudyCodeBlock(code: code, fileName: 'a.js', firstLine: 1),
      CloudyDiffView(CloudyDiff.between('', code), fileName: 'a.js'),
    ]) {
      copied = null;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(shown.runtimeType),
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.linux),
          home: SingleChildScrollView(child: shown),
        ),
      );
      await tester.pumpAndSettle();
      // The first line under the strip.
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('cloudyCodeGround'))) +
            const Offset(80, CloudyControls.row),
      );
      await tester.pump(const Duration(milliseconds: 500));
      for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
        await tester.pump();
      }
      expect(copied, code, reason: '${shown.runtimeType}');
    }
  });

  testWidgets('a part of a long line, marked by hand, is copied as it was '
      'written', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    const line =
        "  call('a/b.c', x-one, 'd/e.f', y-two, 'g/h.i', the-part/of.it, z);";
    for (final shown in [
      const CloudyCodeBlock(code: 'first();\n$line', fileName: 'a.js'),
      CloudyDiffView(CloudyDiff.between('', line), fileName: 'a.js'),
    ]) {
      copied = null;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(shown.runtimeType),
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.linux),
          home: Align(child: SizedBox(width: 360, child: shown)),
        ),
      );
      await tester.pumpAndSettle();
      final row = tester
          .renderObjectList<RenderParagraph>(
            find.byWidgetPredicate((w) => w is RichText),
          )
          .firstWhere((text) => text.text.toPlainText().contains('call'));
      final signs = row.text.toPlainText(includeSemanticsLabels: false);
      Offset at(String sign, {required bool after}) {
        final start = signs.indexOf(sign);
        final box = row
            .getBoxesForSelection(
              TextSelection(baseOffset: start, extentOffset: start + 1),
            )
            .single
            .toRect();
        return row.localToGlobal(
          after ? box.centerRight : box.centerLeft + const Offset(0.5, 0),
        );
      }

      final mouse = await tester.startGesture(
        at('the', after: false),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await mouse.moveTo(at('z', after: false));
      await tester.pump();
      await mouse.up();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
      expect(copied, 'the-part/of.it, ', reason: '${shown.runtimeType}');
    }
  });

  testWidgets('every sign of a change reads on its ground, in every colour, '
      'the letters that differ included', (tester) async {
    const before =
        "const a = 1; // one\nlet b = 'x';\nreturn c(2, 'y'); // and so on";
    const after =
        "const a = 3; // two\nlet b = 'z';\nreturn c(4, 'w'); // and no more";
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(brightness),
          theme: buildCloudyTheme(brightness: brightness),
          home: CloudyDiffView(
            CloudyDiff.between(before, after),
            fileName: 'a.js',
          ),
        ),
      );
      final read = <(Color, Color)>{};
      var letters = 0;
      for (final element
          in find.byWidgetPredicate((w) => w is RichText).evaluate()) {
        final line = element.findAncestorWidgetOfExactType<ColoredBox>();
        final bed = element.findAncestorWidgetOfExactType<CloudyWordsGround>();
        if (bed == null) continue;
        final ground = Color.alphaBlend(
          line?.color ?? Colors.transparent,
          bed.ground!,
        );
        final text = (element.widget as RichText).text;
        void look(InlineSpan span, TextStyle over) {
          final style = over.merge(span.style);
          if (span is! TextSpan) return;
          if (span.text?.trim().isNotEmpty ?? false) {
            if (style.backgroundColor != null) letters++;
            read.add((style.color!, style.backgroundColor ?? ground));
          }
          for (final child in span.children ?? const <InlineSpan>[]) {
            look(child, style);
          }
        }

        look(text, const TextStyle());
      }
      expect(letters, greaterThan(6));
      expect(read.length, greaterThan(12));
      for (final (ink, ground) in read) {
        expect(
          contrastRatio(ink, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$ink on $ground',
        );
      }
    }
  });
}
