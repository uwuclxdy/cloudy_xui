// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProseList pins: markers in text4 hanging in the 20 indent on the
// item's first baseline (the web's `li::marker`, outside), the web's marker
// ladder by depth in both directions, the 8 item gap (a nested list first in
// its item included), nested lists indenting once more, and intrinsic sizes
// and dry layout equal to the laid-out boxes at 1.0 and 2.0x.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Key _k(String id) => ValueKey('prose $id');

const Key _marker = ValueKey('cloudyProseMarker');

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
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    ),
  ),
);

Finder _para(Finder of) => find
    .descendant(
      of: of,
      matching: find.byWidgetPredicate((w) => w is RichText),
      matchRoot: true,
    )
    .first;

CloudyProseParagraph _p(String text, {Key? key}) =>
    CloudyProseParagraph(TextSpan(text: text), key: key);

/// The markers directly drawn for [list]'s own items, in order.
List<Finder> _markers(WidgetTester tester, Key list) {
  final all = find.descendant(
    of: find.byKey(list),
    matching: find.byKey(_marker),
  );
  final nested = find.descendant(
    of: find.descendant(
      of: find.byKey(list),
      matching: find.byType(CloudyProseList),
    ),
    matching: find.byKey(_marker),
  );
  final inner = nested.evaluate().toSet();
  return [
    for (var i = 0; i < all.evaluate().length; i++)
      if (!inner.contains(all.evaluate().elementAt(i))) all.at(i),
  ];
}

/// A text marker's label, its trailing space (the web's `"1. "`) dropped.
String _markerText(WidgetTester tester, Finder marker) => tester
    .renderObject<RenderParagraph>(_para(marker))
    .text
    .toPlainText()
    .trimRight();

/// The view y of [paragraph]'s first alphabetic baseline: its dry baseline
/// under the constraints it was laid out at, the same layout read again.
double _baseline(WidgetTester tester, Finder paragraph) {
  final render = tester.renderObject<RenderParagraph>(paragraph);
  final local = render.getDryBaseline(
    render.constraints,
    TextBaseline.alphabetic,
  )!;
  return render.localToGlobal(Offset(0, local)).dy;
}

/// A list nested [depth] deep, each item holding its text and the next list.
Widget _ladder(bool Function(int depth) ordered, int depth, [int at = 0]) =>
    CloudyProseList(
      key: _k('list $at'),
      ordered: ordered(at),
      items: [
        if (at == depth - 1)
          _p('item at depth $at', key: _k('text $at'))
        else
          CloudyProse(
            children: [
              _p('item at depth $at', key: _k('text $at')),
              _ladder(ordered, depth, at + 1),
            ],
          ),
      ],
    );

void main() {
  testWidgets('an ordered list numbers 1. 2. 3. in text4, an unordered one '
      'draws text4 discs; markers hang in the 20 indent beside the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          children: [
            CloudyProseList(
              key: _k('ol'),
              ordered: true,
              items: [
                _p('capture the status into a variable', key: _k('o0')),
                _p('break when it is zero', key: _k('o1')),
                _p(
                  'sleep only on a non-zero status, which runs long enough '
                  'to wrap',
                  key: _k('o2'),
                ),
              ],
            ),
            CloudyProseList(
              key: _k('ul'),
              items: [
                _p('read the status in the command', key: _k('u0')),
                _p('break before the sleep', key: _k('u1')),
              ],
            ),
          ],
        ),
        width: 240,
      ),
    );
    final ol = tester.getRect(find.byKey(_k('ol')));
    final ordered = _markers(tester, _k('ol'));
    expect(
      [for (final m in ordered) _markerText(tester, m)],
      ['1.', '2.', '3.'],
    );
    for (final (i, m) in ordered.indexed) {
      final text = tester.getRect(find.byKey(_k('o$i')));
      expect(text.left, ol.left + 20, reason: 'item $i content');
      expect(tester.getRect(m).right, lessThanOrEqualTo(text.left));
      expect(
        tester.renderObject<RenderParagraph>(_para(m)).text.style!.color,
        cloudyMocha.text4,
      );
    }
    final ul = tester.getRect(find.byKey(_k('ul')));
    final discs = _markers(tester, _k('ul'));
    expect(discs, hasLength(2));
    for (final (i, m) in discs.indexed) {
      final text = tester.getRect(find.byKey(_k('u$i')));
      expect(text.left, ul.left + 20);
      expect(tester.getRect(m).right, lessThanOrEqualTo(text.left));
      expect(
        tester.renderObject(m),
        paints..circle(color: cloudyMocha.text4, style: PaintingStyle.fill),
      );
    }
    // Wrapped lines align with the first line's text: the wrapped item's
    // paragraph is the content box, every line starting at its start.
    final wrapped = tester.renderObject<RenderParagraph>(
      _para(find.byKey(_k('o2'))),
    );
    final text = wrapped.text.toPlainText();
    final starts = {
      for (final box in wrapped.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      ))
        if (box.left < 1) box.top,
    };
    expect(starts.length, greaterThan(1), reason: 'the item wraps');
  });

  testWidgets('a nested list indents once more and the item gap is 8', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          children: [
            CloudyProseList(
              key: _k('outer'),
              items: [
                CloudyProse(
                  children: [
                    _p('outer one', key: _k('a')),
                    CloudyProseList(
                      key: _k('inner'),
                      items: [_p('inner one', key: _k('b'))],
                    ),
                  ],
                ),
                _p('outer two', key: _k('c')),
              ],
            ),
          ],
        ),
      ),
    );
    final a = tester.getRect(find.byKey(_k('a')));
    final b = tester.getRect(find.byKey(_k('b')));
    final c = tester.getRect(find.byKey(_k('c')));
    expect(b.left, a.left + 20);
    expect(
      tester.getRect(find.byKey(_k('inner'))).top - a.bottom,
      8,
      reason: 'a nested list after the item text takes the item gap',
    );
    expect(c.top - b.bottom, 8, reason: 'the next item');
  });

  for (final direction in TextDirection.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the unordered ladder is disc, ring, square, square; each '
          'bullet ink sits ${6.25 * scale} from the text '
          '(${direction.name}, $scale x)', (tester) async {
        await tester.pumpWidget(
          _scene(
            CloudyProse(children: [_ladder((_) => false, 4)]),
            direction: direction,
            scale: TextScaler.linear(scale),
          ),
        );
        final shapes = [
          paints..circle(color: cloudyMocha.text4, style: PaintingStyle.fill),
          paints..circle(color: cloudyMocha.text4, style: PaintingStyle.stroke),
          paints..rect(color: cloudyMocha.text4),
          paints..rect(color: cloudyMocha.text4),
        ];
        for (var depth = 0; depth < 4; depth++) {
          final markers = _markers(tester, _k('list $depth'));
          expect(markers, hasLength(1));
          final marker = markers.single;
          expect(tester.renderObject(marker), shapes[depth], reason: '$depth');
          final ink = tester.getRect(marker);
          final text = tester.getRect(find.byKey(_k('text $depth')));
          final gap = direction == TextDirection.ltr
              ? text.left - ink.right
              : ink.left - text.right;
          expect(gap, closeTo(6.25 * scale, 1e-6), reason: 'depth $depth');
        }
      });
    }

    testWidgets(
      'the ordered ladder is 1., a., i. and a fourth roman item reads '
      'iv. (${direction.name})',
      (tester) async {
        await tester.pumpWidget(
          _scene(
            CloudyProse(
              children: [
                _ladder((_) => true, 3),
                CloudyProseList(
                  ordered: true,
                  items: [
                    CloudyProse(
                      children: [
                        _p('outer'),
                        CloudyProseList(
                          ordered: true,
                          items: [
                            CloudyProse(
                              children: [
                                _p('middle'),
                                CloudyProseList(
                                  key: _k('roman'),
                                  ordered: true,
                                  items: [
                                    for (var i = 0; i < 4; i++) _p('r$i'),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            direction: direction,
          ),
        );
        for (final (depth, label) in [(0, '1.'), (1, 'a.'), (2, 'i.')]) {
          final marker = _markers(tester, _k('list $depth')).single;
          expect(_markerText(tester, marker), label);
          final ink = tester.getRect(marker);
          final text = tester.getRect(find.byKey(_k('text $depth')));
          if (direction == TextDirection.ltr) {
            expect(ink.right, lessThanOrEqualTo(text.left));
          } else {
            expect(ink.left, greaterThanOrEqualTo(text.right));
          }
        }
        expect(
          [
            for (final m in _markers(tester, _k('roman')))
              _markerText(tester, m),
          ],
          ['i.', 'ii.', 'iii.', 'iv.'],
        );
      },
    );
  }

  testWidgets('an unordered list inside an ordered one draws the ring, an '
      'ordered one inside an unordered one counts 1.', (tester) async {
    await tester.pumpWidget(
      _scene(
        CloudyProse(
          children: [
            CloudyProseList(
              ordered: true,
              items: [
                CloudyProse(
                  children: [
                    _p('step'),
                    CloudyProseList(key: _k('ring'), items: [_p('note')]),
                  ],
                ),
              ],
            ),
            CloudyProseList(
              items: [
                CloudyProse(
                  children: [
                    _p('point'),
                    CloudyProseList(
                      key: _k('decimal'),
                      ordered: true,
                      items: [_p('first')],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(
      tester.renderObject(_markers(tester, _k('ring')).single),
      paints..circle(style: PaintingStyle.stroke),
    );
    expect(_markerText(tester, _markers(tester, _k('decimal')).single), '1.');
  });

  for (final ordered in [true, false]) {
    testWidgets('an item that starts with a list takes the item gap and its '
        'marker sits on the nested first baseline (ordered $ordered)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseList(
                key: _k('outer'),
                ordered: ordered,
                items: [
                  CloudyProseList(
                    key: _k('inner'),
                    ordered: true,
                    items: [_p('nested first', key: _k('nested'))],
                  ),
                  CloudyProse(
                    children: [
                      CloudyProseList(
                        key: _k('inner2'),
                        ordered: true,
                        items: [_p('nested again', key: _k('nested2'))],
                      ),
                      _p('then text'),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getRect(find.byKey(_k('inner'))).top -
            tester.getRect(find.byKey(_k('outer'))).top,
        8,
      );
      final markers = _markers(tester, _k('outer'));
      expect(markers, hasLength(2));
      for (final (i, id) in [(0, 'nested'), (1, 'nested2')]) {
        final textBaseline = _baseline(tester, _para(find.byKey(_k(id))));
        if (ordered) {
          expect(
            _baseline(tester, _para(markers[i])),
            closeTo(textBaseline, 0.01),
          );
        } else {
          final ink = tester.getRect(markers[i]);
          expect(ink.bottom, lessThan(textBaseline));
          expect(ink.top, greaterThan(textBaseline - 14));
        }
      }
    });
  }

  for (final level in [1, 4]) {
    testWidgets('an item that starts with an h$level carries its marker on '
        'the heading baseline', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseList(
                key: _k('ol'),
                ordered: true,
                items: [
                  CloudyProse(
                    children: [
                      CloudyProseHeading(
                        level: level,
                        text: 'Heading',
                        key: _k('h'),
                      ),
                      _p('Body.'),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      expect(
        _baseline(tester, _para(_markers(tester, _k('ol')).single)),
        closeTo(_baseline(tester, _para(find.byKey(_k('h')))), 0.01),
      );
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('intrinsic sizes and dry layout equal the laid-out boxes under '
        'IntrinsicHeight ($scale x)', (tester) async {
      List<Widget> doc(String id) => [
        const CloudyProseHeading(level: 1, text: 'Why the poller spins'),
        CloudyProseParagraph(
          TextSpan(
            children: [
              const TextSpan(text: 'The loop reads '),
              CloudyProse.code(r'$?'),
              const TextSpan(text: ' after the body, so it runs once more.'),
            ],
          ),
        ),
        CloudyProseList(
          key: _k('$id ul'),
          items: [
            _p('read the status in the command'),
            CloudyProse(
              children: [
                _p('break before the sleep'),
                CloudyProseList(
                  ordered: true,
                  items: [_p('first'), _p('second')],
                ),
              ],
            ),
          ],
        ),
        CloudyProseList(
          key: _k('$id ol'),
          ordered: true,
          items: [
            const CloudyProseHeading(level: 1, text: 'A heading item'),
            CloudyProseList(items: [_p('a list first')]),
            const CloudyProseHeading(level: 4, text: 'A small heading item'),
          ],
        ),
        CloudyProseQuote(
          child: CloudyProse(
            children: [
              _p('Quoted.'),
              const CloudyProseHeading(level: 4, text: 'Inner'),
            ],
          ),
        ),
      ];
      await tester.pumpWidget(
        _scene(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CloudyProse(key: _k('wet'), children: doc('wet')),
              IntrinsicHeight(
                child: CloudyProse(
                  key: _k('measured'),
                  children: doc('measured'),
                ),
              ),
            ],
          ),
          scale: TextScaler.linear(scale),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(_k('measured'))),
        tester.getSize(find.byKey(_k('wet'))),
      );
      for (final id in ['wet', 'wet ul', 'wet ol']) {
        final box = tester.renderObject<RenderBox>(find.byKey(_k(id)));
        final constraints = BoxConstraints.tightFor(width: box.size.width);
        expect(box.getDryLayout(constraints), box.size, reason: id);
        expect(
          box.getMinIntrinsicHeight(box.size.width),
          box.size.height,
          reason: id,
        );
        expect(
          box.getMaxIntrinsicHeight(box.size.width),
          box.size.height,
          reason: id,
        );
        // The box's laid-out first baseline is its first paragraph's.
        final wet =
            _baseline(tester, _para(find.byKey(_k(id)))) -
            box.localToGlobal(Offset.zero).dy;
        expect(
          box.getDryBaseline(constraints, TextBaseline.alphabetic),
          closeTo(wet, 1e-6),
          reason: id,
        );
      }
    });
  }
}
