// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProse pins: each heading level's size, weight, tracking and line
// height at the reader's text scale; the one gap between two blocks, chosen by
// the block below and measured between laid-out boxes; the code block and the
// data table seated with that gap and nothing else; the quote's start bar and
// inset; headings as header nodes in reading order; the 528 column at the
// slot's start edge; and no `package:markdown` import in the package.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _script = r'''
while :; do
  rg -q "$pat" "$file" && break
  sleep 1
done''';

Key _k(String id) => ValueKey('prose $id');

/// [child] in a [width] slot at the start of a scrolling page under
/// [direction] and [scale].
Widget _scene(
  Widget child, {
  double width = 359,
  TextDirection direction = TextDirection.ltr,
  TextScaler scale = TextScaler.noScaling,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scale),
        child: Directionality(
          textDirection: direction,
          child: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(key: _k('slot'), width: width, child: child),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The outermost paragraph at or under [of].
Finder _para(Finder of) => find
    .descendant(
      of: of,
      matching: find.byWidgetPredicate((w) => w is RichText),
      matchRoot: true,
    )
    .first;

CloudyProseParagraph _p(String text, {Key? key}) =>
    CloudyProseParagraph(TextSpan(text: text), key: key);

CloudyDataTable _table({Key? key}) => CloudyDataTable(
  key: key,
  columns: const [
    CloudyTableColumn(label: 'Check'),
    CloudyTableColumn(label: 'Result'),
  ],
  rows: const [
    CloudyTableRow(
      key: 'rc',
      cells: [Text('rc after rg'), Text('1 until the mark lands')],
    ),
  ],
);

void main() {
  for (final (level, size, weight, tracking, height, box) in [
    (1, 24.0, FontWeight.w600, -0.72, 1.1, 26.0),
    (2, 20.0, FontWeight.w600, -0.4, 1.15, 23.0),
    (3, 16.0, FontWeight.w500, -0.16, 1.2, 19.0),
    (4, 14.0, FontWeight.w500, 0.0, 1.3, 18.0),
  ]) {
    testWidgets('h$level draws $size px, $weight, tracking $tracking at '
        'line height $height (a $box box), scaled with the reader', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          _scene(
            CloudyProse(
              children: [
                CloudyProseHeading(level: level, text: 'Notes', key: _k('h')),
              ],
            ),
            scale: TextScaler.linear(scale),
          ),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          _para(find.byKey(_k('h'))),
        );
        final style = paragraph.text.style!;
        expect(style.fontFamily, CloudyType.sansFamily);
        expect(style.fontSize, size);
        expect(style.fontWeight, weight);
        expect(style.height, height);
        expect(style.color, cloudyMocha.text);
        expect(style.letterSpacing ?? 0, closeTo(tracking * scale, 1e-9));
        expect(paragraph.textScaler, TextScaler.linear(scale));
        expect(
          paragraph.size.height,
          scale == 1 ? box : (size * scale * height).roundToDouble(),
          reason: 'one line at $scale x',
        );
      }
    });
  }

  testWidgets('h5 and h6 fold onto h4, as the web folds them', (tester) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          children: [
            CloudyProseHeading(level: 4, text: 'Four', key: _k('h4')),
            _p('Body.', key: _k('p')),
            CloudyProseHeading(level: 5, text: 'Five', key: _k('h5')),
            CloudyProseHeading(level: 6, text: 'Six', key: _k('h6')),
          ],
        ),
      ),
    );
    final four = tester.renderObject<RenderParagraph>(
      _para(find.byKey(_k('h4'))),
    );
    for (final id in ['h5', 'h6']) {
      expect(
        tester
            .renderObject<RenderParagraph>(_para(find.byKey(_k(id))))
            .text
            .style,
        four.text.style,
        reason: id,
      );
    }
    expect(
      tester.getRect(find.byKey(_k('h5'))).top -
          tester.getRect(find.byKey(_k('p'))).bottom,
      20,
    );
  });

  testWidgets('one gap between two blocks, chosen by the block below; the '
      'first block takes none', (tester) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          key: _k('prose'),
          children: [
            CloudyProseHeading(key: _k('h1'), level: 1, text: 'Why it spins'),
            _p('The loop reads the status late.', key: _k('p1')),
            CloudyProseHeading(key: _k('h2'), level: 2, text: 'Read too late'),
            CloudyProseList(key: _k('ul'), items: [_p('read it first')]),
            CloudyProseHeading(key: _k('h3'), level: 3, text: 'The fix'),
            CloudyProseList(
              key: _k('ol'),
              ordered: true,
              items: [_p('capture it')],
            ),
            CloudyCodeBlock(key: _k('code'), code: _script),
            CloudyProseHeading(key: _k('h4'), level: 4, text: 'Returns'),
            _table(key: _k('table')),
            _p('Then it stops.', key: _k('p2')),
            _p('Twice.', key: _k('p3')),
            CloudyProseHeading(key: _k('h1b'), level: 1, text: 'Again'),
            CloudyProseHeading(key: _k('h2b'), level: 2, text: 'Under it'),
            _p('A note.', key: _k('p4')),
            CloudyProseQuote(key: _k('quote'), child: _p('Quoted.')),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byKey(_k('h1'))).top,
      tester.getRect(find.byKey(_k('prose'))).top,
      reason: 'the first block has no top gap',
    );
    final order = [
      ('h1', null),
      ('p1', 12.0),
      ('h2', 32.0),
      ('ul', 12.0),
      ('h3', 24.0),
      ('ol', 12.0),
      ('code', 16.0),
      ('h4', 20.0),
      ('table', 12.0),
      ('p2', 16.0),
      ('p3', 16.0),
      ('h1b', 40.0),
      ('h2b', 12.0),
      ('p4', 12.0),
      ('quote', 16.0),
    ];
    for (var i = 1; i < order.length; i++) {
      final above = tester.getRect(find.byKey(_k(order[i - 1].$1)));
      final below = tester.getRect(find.byKey(_k(order[i].$1)));
      expect(
        below.top - above.bottom,
        order[i].$2,
        reason: '${order[i - 1].$1} to ${order[i].$1}',
      );
    }
    expect(
      tester.getRect(find.byKey(_k('prose'))).bottom,
      tester.getRect(find.byKey(_k('quote'))).bottom,
      reason: 'the last block takes no gap below',
    );
  });

  testWidgets('a code block and a data table take the block gap and nothing '
      'else: the full column width, their own size', (tester) async {
    await tester.pumpWidget(
      _scene(
        Column(
          children: [
            CloudyCodeBlock(key: _k('alone code'), code: _script),
            _table(key: _k('alone table')),
          ],
        ),
      ),
    );
    final aloneCode = tester.getSize(find.byKey(_k('alone code')));
    final aloneTable = tester.getSize(find.byKey(_k('alone table')));
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          key: _k('prose'),
          children: [
            _p('Before.', key: _k('before')),
            CloudyCodeBlock(key: _k('code'), code: _script),
            CloudyProseHeading(key: _k('h2'), level: 2, text: 'Between'),
            _table(key: _k('table')),
            CloudyProseHeading(key: _k('h3'), level: 3, text: 'After'),
          ],
        ),
      ),
    );
    final prose = tester.getRect(find.byKey(_k('prose')));
    final code = tester.getRect(find.byKey(_k('code')));
    final table = tester.getRect(find.byKey(_k('table')));
    expect(code.size, aloneCode);
    expect(table.size, aloneTable);
    for (final block in [code, table]) {
      expect(block.left, prose.left);
      expect(block.width, prose.width);
    }
    expect(code.top - tester.getRect(find.byKey(_k('before'))).bottom, 16);
    expect(tester.getRect(find.byKey(_k('h2'))).top - code.bottom, 32);
    expect(table.top - tester.getRect(find.byKey(_k('h2'))).bottom, 12);
    expect(tester.getRect(find.byKey(_k('h3'))).top - table.bottom, 24);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a quote draws a 2px text4 bar at its start and insets its '
        'content 22, in text3 (${direction.name})', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseQuote(
                key: _k('quote'),
                child: CloudyProse(
                  children: [
                    _p(
                      'Quoted words run on long enough to wrap twice over in '
                      'this narrow column.',
                      key: _k('qp'),
                    ),
                    CloudyProseHeading(key: _k('qh'), level: 4, text: 'Inner'),
                  ],
                ),
              ),
            ],
          ),
          direction: direction,
          width: 240,
        ),
      );
      final quote = tester.getRect(find.byKey(_k('quote')));
      final text = tester.getRect(_para(find.byKey(_k('qp'))));
      final ltr = direction == TextDirection.ltr;
      if (ltr) {
        expect(text.left, quote.left + 22);
      } else {
        expect(text.right, quote.right - 22);
      }
      expect(text.width, quote.width - 22);
      final decorated = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byKey(_k('quote')),
          matching: find.byType(DecoratedBox),
        ),
      );
      final bars = [
        for (final box in decorated)
          if (box.decoration case BoxDecoration(
            :final BorderDirectional border,
          ))
            border,
      ];
      expect(bars, hasLength(1));
      expect(bars.single.start, BorderSide(color: cloudyMocha.text4, width: 2));
      expect(bars.single.end, BorderSide.none);
      final barBox = tester.getRect(
        find
            .descendant(
              of: find.byKey(_k('quote')),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(barBox, quote, reason: 'the bar runs the full quote height');
      expect(
        tester
            .renderObject<RenderParagraph>(_para(find.byKey(_k('qp'))))
            .text
            .style!
            .color,
        cloudyMocha.text3,
      );
      expect(
        tester
            .renderObject<RenderParagraph>(_para(find.byKey(_k('qh'))))
            .text
            .style!
            .color,
        cloudyMocha.text,
        reason: 'a heading keeps the heading colour inside a quote',
      );
    });
  }

  testWidgets('a screen reader reaches each heading as a header node of its '
      'level, in reading order', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          children: [
            const CloudyProseHeading(level: 1, text: 'Why it spins'),
            _p('The loop reads the status late.'),
            const CloudyProseHeading(level: 2, text: 'Read too late'),
            CloudyProseList(items: [_p('read it first')]),
            const CloudyProseHeading(level: 3, text: 'The fix'),
            _p('Capture it.'),
            const CloudyProseHeading(level: 4, text: 'Returns'),
          ],
        ),
      ),
    );
    final nodes = tester.semantics.simulatedAccessibilityTraversal();
    final read = [
      for (final node in nodes)
        if (node.label.isNotEmpty)
          (
            node.label,
            node.getSemanticsData().flagsCollection.isHeader,
            node.getSemanticsData().headingLevel,
          ),
    ];
    expect(read, [
      ('Why it spins', true, 1),
      ('The loop reads the status late.', false, 0),
      ('Read too late', true, 2),
      ('read it first', false, 0),
      ('The fix', true, 3),
      ('Capture it.', false, 0),
      ('Returns', true, 4),
    ]);
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets('the column stops at 528 at the slot start edge '
        '(${direction.name})', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(key: _k('prose'), children: [_p('Words.')]),
          width: 760,
          direction: direction,
        ),
      );
      final slot = tester.getRect(find.byKey(_k('slot')));
      final column = tester.getRect(_para(find.byKey(_k('prose'))));
      expect(column.width, 528);
      if (direction == TextDirection.ltr) {
        expect(column.left, slot.left);
      } else {
        expect(column.right, slot.right);
      }
    });
  }

  test('no package source imports package:markdown', () {
    final sources = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f,
    ];
    expect(sources, isNotEmpty);
    final import = RegExp(
      r'''^\s*(import|export)\s+['"]package:markdown/''',
      multiLine: true,
    );
    expect([
      for (final f in sources)
        if (import.hasMatch(f.readAsStringSync())) f.path,
    ], isEmpty);
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains(RegExp(r'^\s+markdown:', multiLine: true))),
    );
  });
}
