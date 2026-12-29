// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The exact text: what is read is what runs. Signs that hide, turn the line
// round or pass for another one are written out, a line breaks at a space only,
// and what is copied is the text itself.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The lines as a person reads them: what is written out in `[]`, joiners and
/// isolates, which draw nothing, left out.
List<String> _read(String text) => [
  for (final line in cloudyExactLines(text))
    [
      ' ' * line.indent,
      for (final run in line.runs)
        if (run.written) '[${_bare(run.shown)}]' else _bare(run.shown),
    ].join(),
];

String _bare(String shown) =>
    shown.replaceAll(RegExp(r'[\u{2060}\u{2067}\u{2069}]', unicode: true), '');

Future<void> _pump(WidgetTester tester, String text, {double width = 300}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: CloudyExactText(text)),
          ),
        ),
      ),
    );

/// The rows a line of the text was broken into, as shown.
List<String> _rows(WidgetTester tester, Finder paragraph) {
  final box = tester.renderObject<RenderParagraph>(paragraph);
  final shown = box.text.toPlainText();
  final rows = <String>[];
  double? top;
  for (var i = 0; i < shown.length; i++) {
    if (shown.codeUnitAt(i) == 0x2060) continue;
    final at = box.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;
    if (top == null || at > top + 1) {
      rows.add('');
      top = at;
    }
    rows.last += shown[i];
  }
  return rows;
}

Finder get _texts => find.byWidgetPredicate(
  (w) => w is RichText && w.text.toPlainText().contains(RegExp('[a-z]')),
);

void main() {
  test('a sign that hides or turns the line round is written out, plain '
      'commands are left alone', () {
    const kept = {
      'git push --force origin main': 'git push --force origin main',
      'a\n  b\n\tc': 'a|  b|    c',
      // Czech, Russian, Greek with letters of its own, Japanese, an emoji.
      'mv \u{10D}l\u{E1}nek.txt \u{43F}\u{440}\u{438}\u{432}\u{435}\u{442}':
          'mv \u{10D}l\u{E1}nek.txt \u{43F}\u{440}\u{438}\u{432}\u{435}\u{442}',
      'cat \u{3BB}\u{3CC}\u{3B3}\u{3BF}\u{3C2} \u{65E5}\u{672C}.md \u{1F600}':
          'cat \u{3BB}\u{3CC}\u{3B3}\u{3BF}\u{3C2} \u{65E5}\u{672C}.md '
          '\u{1F600}',
      // Hebrew keeps its letters, and the slash after it its place.
      'rm \u{5D0}\u{5D1}/x': 'rm \u{5D0}\u{5D1}/x',
      'cafe\u{301}': 'cafe\u{301}',
    };
    for (final MapEntry(key: text, value: read) in kept.entries) {
      expect(_read(text).join('|'), read, reason: text);
    }
    const written = {
      // The line turned round, and its isolates.
      'a\u{202E}b': 'a[<U+202E>]b',
      'a\u{2066}b\u{2069}': 'a[<U+2066>]b[<U+2069>]',
      // Nothing to see: joiners, a soft hyphen, tags, a filler, a selector.
      'r\u{200B}m\u{2060}\u{AD}': 'r[<U+200B>]m[<U+2060>][<U+00AD>]',
      'a\u{E0041}': 'a[<U+E0041>]',
      'a\u{3164}\u{FE0F}': 'a[<U+3164>][<U+FE0F>]',
      // A terminal goes back to the line's start and writes over it.
      'rm x\recho ok': 'rm x[<U+000D>]echo ok',
      'a\u{1B}[8m': 'a[<U+001B>][8m',
      // Breaks that are none here, and spaces that are none.
      'a\u{2028}b\u{85}c': 'a[<U+2028>]b[<U+0085>]c',
      'rm\u{00A0}-rf': 'rm[<U+00A0>]-rf',
      'a\u{D800}b': 'a[<U+D800>]b',
      '\u{E000}': '[<U+E000>]',
      // Blanks nobody sees, and a gap that pushes the rest away.
      r'rm a\ ': r'rm a\[<U+0020>]',
      'a\n   \nb': 'a|[<U+0020*3>]|b',
      // Marks laid over a sign, or heaped on one.
      'r\u{338}m': 'r[<U+0338>]m',
      '/\u{301}': '/[<U+0301>]',
      'a\u{301}\u{301}\u{301}\u{301}': 'a\u{301}\u{301}\u{301}[<U+0301>]',
      // One sign for another: a Greek question mark, a division slash, curly
      // quotes that quote nothing, a dash that starts no option.
      'a\u{37E} b': 'a[<U+037E>] b',
      '\u{2215}etc': '[<U+2215>]etc',
      '\u{2018}a\u{2019}': '[<U+2018>]a[<U+2019>]',
      '\u{2013}rf': '[<U+2013>]rf',
      // Words made to pass for Latin ones, whole or in part.
      'g\u{456}thub.com': 'g[<U+0456>]thub.com',
      '\u{430}\u{440}\u{440}\u{4CF}\u{435}.com':
          '[<U+0430>][<U+0440>][<U+0440>][<U+04CF>][<U+0435>].com',
      '\u{FF52}m': '[<U+FF52>]m',
    };
    for (final MapEntry(key: text, value: read) in written.entries) {
      expect(_read(text).join('|'), read, reason: text.runes.toString());
    }
    expect(_read('a${' ' * 400}; rm'), ['a[<U+0020*400>]; rm']);
    expect(_read('${' ' * 400}rm'), ['[<U+0020*400>]rm']);
  });

  testWidgets('a line breaks at a space, or inside a word too long for it', (
    tester,
  ) async {
    await _pump(tester, 'rsync -a --delete dist/ box.example:/srv/www/html/');
    expect(_rows(tester, _texts), [
      'rsync -a --delete dist/ ',
      'box.example:/srv/www/html/',
    ]);
    final long = 'curl ${'a/b-' * 30}';
    await _pump(tester, long);
    final rows = _rows(tester, _texts);
    expect(rows.join(), long);
    expect(rows.length, 4, reason: '125 signs, 38 to a row');
    expect(tester.takeException(), isNull);
  });

  testWidgets('what is copied is the text itself', (tester) async {
    const text =
        'if true; then\n\t  rm \u{202E}x\u{2013}y --all  \n\n'
        '    echo \u{5D0}/b\r\nfi\n';
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, text);
    // The lines join the selection after their first frame.
    await tester.pump();
    final region = tester.state<SelectableRegionState>(
      find.byType(SelectableRegion),
    )..selectAll();
    await tester.pump();
    Actions.invoke(tester.element(_texts.first), CopySelectionTextIntent.copy);
    await tester.pump();
    expect(copied, text);

    // A part of it, from inside the second line to inside the fourth.
    region.clearSelection();
    final from = tester.getTopLeft(_texts.at(1)) + const Offset(1, 9);
    final to = tester.getTopLeft(_texts.at(2));
    final drag = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await drag.moveTo(to + const Offset(29, 9));
    await tester.pump();
    await drag.up();
    await tester.pump();
    Actions.invoke(tester.element(_texts.first), CopySelectionTextIntent.copy);
    await tester.pump();
    expect(copied, text.substring(14, text.indexOf('echo') + 4));
  });
}
