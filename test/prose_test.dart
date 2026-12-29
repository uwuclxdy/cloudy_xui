// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a reader of running text relies on: nothing they copy or hear differs
// from what was written, code words and addresses break where they may, every
// number has its room, and no text setting of the app reaches in.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart' show semanticsRectInView;

/// [child] in a [width] slot at the start of a page that scrolls.
Widget _scene(
  Widget child, {
  double width = 359,
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
  bool select = false,
  Widget Function(Widget child)? ambient,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: direction,
          child: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: width,
                child: (ambient ?? (child) => child)(
                  select ? SelectionArea(child: child) : child,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

CloudyProseParagraph _p(String text, {Key? key}) =>
    CloudyProseParagraph(TextSpan(text: text), key: key);

final Finder _anyText = find.byWidgetPredicate((w) => w is RichText);

/// The words on each line of the paragraph at [of], with nothing of what only
/// steers its breaks.
List<String> _lines(WidgetTester tester, Finder of) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: of, matching: _anyText).first,
  );
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final lines = <int, StringBuffer>{};
  for (var i = 0; i < text.length; i++) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    final line = boxes.first.toRect().center.dy ~/ 22;
    lines.putIfAbsent(line, StringBuffer.new).write(text[i]);
  }
  final steering = RegExp('[\u{FEFF}\u{00A0}\u{2009}]');
  return [
    for (final line in lines.values)
      line.toString().replaceAll(steering, '').trim(),
  ];
}

/// Selects everything round [at] and copies it.
Future<String?> _copyAll(WidgetTester tester, Finder at) async {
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
  await tester.tap(at);
  await tester.pump(const Duration(milliseconds: 500));
  for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
  }
  return copied;
}

const String _host = 'my-desktop.home-net.example.net:8443';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('a copy holds the words as they were written, code words, '
        'addresses and long code included (${direction.name})', (tester) async {
      final code = [for (var i = 1; i <= 60; i++) 'line $i;'].join('\n');
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              const CloudyProseHeading(level: 1, text: 'Why it spins'),
              CloudyProseParagraph(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Run '),
                    CloudyProse.code('git push -- a/b'),
                    const TextSpan(text: ', then ask '),
                    CloudyProse.address(_host),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
              CloudyProseList(ordered: true, items: [_p('look again')]),
              const CloudyProseTable(
                head: ['Disk', 'Free'],
                rows: [
                  [TextSpan(text: 'old'), TextSpan(text: '4%')],
                ],
              ),
              CloudyCodeBlock(code: code, firstLine: 1),
            ],
          ),
          direction: direction,
          select: true,
        ),
      );
      final copied = await _copyAll(tester, find.text('Why it spins'));
      expect(
        copied,
        'Why it spins\n'
        'Run git push -- a/b, then ask $_host.\n'
        'look again\n'
        'Disk\tFree\n'
        'old\t4%\n'
        '$code',
      );
    });
  }

  testWidgets('the first "Select all" in the area of an app, before anything '
      'is touched, leaves nothing out', (tester) async {
    for (final (part, words) in [
      (
        const CloudyProseTable(
          head: ['Disk', 'Free'],
          rows: [
            [TextSpan(text: 'old'), TextSpan(text: '4%')],
          ],
        ),
        'Disk\tFree\nold\t4%',
      ),
      (CloudyDiffView(CloudyDiff.between('a\nb', 'c\nb')), 'a\nc\nb'),
      (const CloudyLogView(text: 'one\ntwo'), 'one\ntwo'),
    ]) {
      String? marked;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Material(
            child: SelectionArea(
              onSelectionChanged: (content) => marked = content?.plainText,
              child: CloudyProse(children: [_p('above'), part, _p('below')]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester
          .state<SelectionAreaState>(find.byType(SelectionArea))
          .selectableRegion
          .selectAll(SelectionChangedCause.toolbar);
      await tester.pumpAndSettle();
      expect(marked, 'above\n$words\nbelow');
    }
  });

  testWidgets('a code word keeps to one line with the comma behind it, and one '
      'wider than the line loses nothing', (tester) async {
    CloudyProse prose() => CloudyProse(
      textInset: 0,
      children: [
        CloudyProseParagraph(
          TextSpan(
            children: [
              const TextSpan(text: 'The page is '),
              CloudyProse.code('git push/pull-all'),
              const TextSpan(text: ', then on.'),
            ],
          ),
        ),
      ],
    );
    for (final (width, lines) in [
      (340.0, ['The page is git push/pull-all, then on.']),
      (220.0, ['The page is', 'git push/pull-all, then on.']),
      (152.0, ['The page is', 'git push/pull-all,', 'then on.']),
      (90.0, ['The page is', 'git push/pu', 'll-all,', 'then on.']),
    ]) {
      await tester.pumpWidget(_scene(prose(), width: width));
      expect(
        _lines(tester, find.byType(CloudyProseParagraph)),
        lines,
        reason: '$width wide',
      );
    }
  });

  testWidgets('an address breaks only after a dot', (tester) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          textInset: 0,
          children: [
            CloudyProseParagraph(
              TextSpan(
                children: [
                  const TextSpan(text: 'Pair with '),
                  CloudyProse.address(_host),
                  const TextSpan(text: ' only.'),
                ],
              ),
            ),
          ],
        ),
        width: 170,
      ),
    );
    expect(_lines(tester, find.byType(CloudyProseParagraph)), [
      'Pair with my-desktop.',
      'home-net.example.',
      'net:8443 only.',
    ]);
  });

  testWidgets('a link opens its address, in running text and in a table, and '
      'the same prose handed in anew keeps it', (tester) async {
    final handle = tester.ensureSemantics();
    final opened = <String>[];
    InlineSpan line(String words, String address) => TextSpan(
      children: [
        const TextSpan(text: 'As '),
        CloudyProse.link(words, address, onOpen: opened.add),
        const TextSpan(text: ' says.'),
      ],
    );
    Widget prose() => CloudyProse(
      children: [
        CloudyProseParagraph(line('the paper', 'https://example.org/a')),
        CloudyProseTable(
          head: const ['Part'],
          rows: [
            [line('its table', 'https://example.org/b')],
          ],
        ),
      ],
    );
    for (var i = 0; i < 2; i++) {
      opened.clear();
      await tester.pumpWidget(_scene(prose()));
      for (final words in ['the paper', 'its table']) {
        await tester.tapOnText(find.textRange.ofSubstring(words));
        await tester.pump();
      }
      expect(opened, ['https://example.org/a', 'https://example.org/b']);
    }
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.flagsCollection.isLink) node.label,
      ],
      ['the paper', 'its table'],
    );
    handle.dispose();
  });

  testWidgets('a screen reader hears headings with their level, and a '
      'paragraph whole with its code word in place', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _scene(
        Semantics(
          container: true,
          child: CloudyProse(
            children: [
              const CloudyProseHeading(level: 2, text: 'What broke'),
              CloudyProseParagraph(
                TextSpan(
                  children: [
                    const TextSpan(text: 'It reads '),
                    CloudyProse.code(r'$?'),
                    const TextSpan(text: ' late.'),
                  ],
                ),
              ),
              CloudyProseList(ordered: true, start: 4, items: [_p('look')]),
            ],
          ),
        ),
      ),
    );
    final heard = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        (node.label, node.getSemanticsData().headingLevel),
    ];
    expect(heard, [
      ('What broke', 2),
      (r'It reads $? late.', 0),
      ('4.', 0),
      ('look', 0),
    ]);
    handle.dispose();
  });

  testWidgets('every node a reader meets lies on its text after the width, the '
      'text size and the direction changed', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(2400, 6000);
    addTearDown(tester.view.reset);
    Widget doc() => CloudyProse(
      children: [
        const CloudyProseHeading(
          key: ValueKey('Why it'),
          level: 1,
          text: 'Why it spins',
        ),
        _p('The loop reads the status.', key: const ValueKey('The loop')),
        CloudyProseList(
          items: [_p('read it there', key: const ValueKey('read it'))],
        ),
      ],
    );
    for (final (width, scale, direction) in [
      (359.0, 1.0, TextDirection.ltr),
      (240.0, 1.0, TextDirection.ltr),
      (240.0, 2.0, TextDirection.ltr),
      (240.0, 2.0, TextDirection.rtl),
    ]) {
      await tester.pumpWidget(
        _scene(doc(), width: width, scale: scale, direction: direction),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      for (final start in ['Why it', 'The loop', 'read it']) {
        final node = nodes.firstWhere((n) => n.label.startsWith(start));
        final rect = semanticsRectInView(tester, node);
        final box = tester.getRect(find.byKey(ValueKey(start)));
        expect(
          (rect.topLeft - box.topLeft).distance +
              (rect.bottomRight - box.bottomRight).distance,
          lessThan(1),
          reason: '$start at $width, $scale, $direction: $rect on $box',
        );
      }
    }
    handle.dispose();
  });

  testWidgets('no text setting of the app reaches the text', (tester) async {
    Widget prose() => CloudyProse(
      children: [
        const CloudyProseHeading(level: 2, text: 'What the loop reads'),
        CloudyProseParagraph(
          TextSpan(
            children: [
              const TextSpan(text: 'The first exit still runs one more pass '),
              CloudyProse.code('--force'),
            ],
          ),
        ),
        CloudyProseList(ordered: true, items: [_p('read the status there')]),
        CloudyProseQuote(child: _p('Read the status where it is set.')),
      ],
    );
    List<Rect> drawn() => [
      for (final element
          in find
              .descendant(of: find.byType(CloudyProse), matching: _anyText)
              .evaluate())
        tester.getRect(find.byElementPredicate((e) => e == element)),
    ];
    await tester.pumpWidget(_scene(prose(), width: 240));
    final plain = drawn();
    await tester.pumpWidget(
      _scene(
        prose(),
        width: 240,
        ambient: (child) => DefaultTextStyle(
          style: const TextStyle(letterSpacing: 3, wordSpacing: 6, height: 3),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          child: child,
        ),
      ),
    );
    expect(drawn(), plain);
  });

  group('a list', () {
    List<String> labels(WidgetTester tester) => [
      for (final marker
          in find.byKey(const ValueKey('cloudyProseMarker')).evaluate())
        tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: find.byElementPredicate((e) => e == marker),
                matching: _anyText,
              ),
            )
            .text
            .toPlainText(),
    ];

    testWidgets(
      'counts from its start; letters, then roman numerals, below it',
      (tester) async {
        CloudyProseList list(int start, List<Widget> items) =>
            CloudyProseList(ordered: true, start: start, items: items);
        await tester.pumpWidget(
          _scene(
            CloudyProse(
              children: [
                list(9, [
                  _p('nine'),
                  CloudyProse(
                    children: [
                      _p('ten'),
                      list(26, [
                        _p('z'),
                        CloudyProse(
                          children: [
                            _p('aa'),
                            list(4, [_p('four'), _p('five')]),
                          ],
                        ),
                      ]),
                    ],
                  ),
                ]),
                list(0, [_p('nought')]),
              ],
            ),
          ),
        );
        expect(labels(tester), ['9.', '10.', 'z.', 'aa.', 'iv.', 'v.', '0.']);
      },
    );

    testWidgets('gives its widest number room, on the first line of its item', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(
            _scene(
              CloudyProse(
                children: [
                  CloudyProseList(
                    ordered: true,
                    start: 998,
                    items: [
                      for (var i = 0; i < 4; i++)
                        _p('item $i', key: ValueKey(i)),
                    ],
                  ),
                ],
              ),
              scale: scale,
              direction: direction,
            ),
          );
          final column = tester.getRect(find.byType(CloudyProse));
          final markers = find.byKey(const ValueKey('cloudyProseMarker'));
          final starts = <double>{};
          for (var i = 0; i < 4; i++) {
            final marker = tester.getRect(markers.at(i));
            final words = tester.getRect(find.text('item $i'));
            final ltr = direction == TextDirection.ltr;
            final reason = 'item $i at $scale, ${direction.name}';
            expect(
              ltr ? marker.left - column.left : column.right - marker.right,
              greaterThanOrEqualTo(12 - 0.01),
              reason: reason,
            );
            expect(
              ltr ? words.left - marker.right : marker.left - words.right,
              closeTo(6 * scale, 0.01),
              reason: reason,
            );
            expect(marker.top, closeTo(words.top, 0.01), reason: reason);
            starts.add((ltr ? words.left : words.right).roundToDouble());
          }
          expect(starts, hasLength(1));
        }
      }
    });

    testWidgets('sizes by intrinsics and dry layout as it lays out', (
      tester,
    ) async {
      for (final ordered in [false, true]) {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(
            _scene(
              IntrinsicHeight(
                child: CloudyProse(
                  children: [
                    CloudyProseList(
                      ordered: ordered,
                      items: [
                        _p('A first item long enough to wrap in this slot.'),
                        CloudyProseList(items: [_p('one more level')]),
                        const CloudyProseHeading(level: 1, text: 'A heading'),
                      ],
                    ),
                  ],
                ),
              ),
              width: 240,
              scale: scale,
            ),
          );
          final box = tester.renderObject<RenderBox>(find.byType(CloudyProse));
          expect(tester.takeException(), isNull);
          expect(
            box.getDryLayout(const BoxConstraints(maxWidth: 240)).height,
            box.size.height,
            reason: 'ordered $ordered at $scale',
          );
        }
      }
    });
  });

  testWidgets('a heading ends on no lone word', (tester) async {
    await tester.pumpWidget(
      _scene(
        const CloudyProse(
          textInset: 0,
          children: [
            CloudyProseHeading(level: 1, text: 'What each check returns'),
          ],
        ),
        width: 260,
      ),
    );
    expect(
      _lines(tester, find.byType(CloudyProseHeading)).last.split(' ').length,
      greaterThan(1),
    );
  });
}
