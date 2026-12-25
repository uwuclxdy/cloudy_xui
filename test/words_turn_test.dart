// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A line that turns into the next one can be read all the way: no two parts of
// it lie over each other, and no letter is torn from what belongs to it.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/words_turn.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _em = 15;

/// The lines as they are laid out, each [wide] at the most.
Future<List<CloudyTurnLine>> _lines(
  WidgetTester tester,
  List<String> lines, {
  double wide = 600,
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: direction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide),
              child: Text(
                line,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.reading,
              ),
            ),
        ],
      ),
    ),
  );
  return [
    for (final line in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    ))
      CloudyTurnLine(line),
  ];
}

CloudyTurnPlan _plan(
  CloudyTurnLine was,
  CloudyTurnLine now, {
  bool rtl = false,
}) => CloudyTurnPlan(
  was,
  now,
  em: _em,
  shift: rtl ? now.width - was.width : 0,
  rtl: rtl,
);

typedef _Seen = ({double left, double right, double y, double seen});

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('no part of a line runs into another on its way, '
        '${direction.name}', (tester) async {
      final rtl = direction == TextDirection.rtl;
      final lines = await _lines(tester, const [
        'Reading session.ts…',
        'Editing session.ts…',
        'Running the login tests…',
        'Rewriting the tests…',
        'Thinking…',
        'Waiting for your answer',
        'Edited a file, ran 2 commands',
        'Edited 12 files, ran a command',
        'Ran a command, read 3 files',
      ], direction: direction);
      for (final was in lines) {
        for (final now in lines) {
          if (was == now) continue;
          final plan = _plan(was, now, rtl: rtl);
          final shift = rtl ? now.width - was.width : 0.0;
          const rise = _em * CloudyTurning.rise;
          for (var ms = 0.0; ms <= 400; ms += 8) {
            final stays = <_Seen>[
              for (final it in plan.stays)
                (
                  left: it.left + it.offAt(ms),
                  right: it.right + it.offAt(ms),
                  y: 0,
                  seen: 1,
                ),
            ];
            final goes = <_Seen>[
              for (final it in plan.goes)
                (
                  left: it.left + shift,
                  right: it.right + shift,
                  y: -rise * CloudyTurning.way(it.shareAt(ms)),
                  seen: CloudyTurning.goes(it.shareAt(ms)),
                ),
            ];
            final comes = <_Seen>[
              for (final it in plan.comes)
                (
                  left: it.left,
                  right: it.right,
                  y: rise * (1 - CloudyTurning.way(it.shareAt(ms))),
                  seen: CloudyTurning.comes(it.shareAt(ms)),
                ),
            ];
            void clear(_Seen a, _Seen b) {
              final over =
                  math.min(a.right, b.right) - math.max(a.left, b.left);
              // A part ends 1.5 px past its last letter.
              if (over <= 3.2 || (a.y - b.y).abs() >= rise * 0.65) return;
              expect(
                math.min(a.seen, b.seen),
                lessThan(0.3),
                reason: '"${was.said}" to "${now.said}" at $ms ms',
              );
            }

            for (final (i, a) in stays.indexed) {
              for (final b in [...stays.skip(i + 1), ...goes, ...comes]) {
                clear(a, b);
              }
            }
            for (final a in goes) {
              for (final b in comes) {
                clear(a, b);
              }
            }
          }
        }
      }
    });
  }

  testWidgets('a sign keeps its marks, a word whose letters join is one part, '
      'and the dots of a cut line come with it', (tester) async {
    Future<(int stays, int goes, int comes)> parts(
      String was,
      String now, {
      double wide = 600,
      TextDirection direction = TextDirection.ltr,
    }) async {
      final [a, b] = await _lines(
        tester,
        [was, now],
        wide: wide,
        direction: direction,
      );
      final plan = _plan(a, b, rtl: direction == TextDirection.rtl);
      return (plan.stays.length, plan.goes.length, plan.comes.length);
    }

    // A family of three with its joiners, and an e with an accent of its own.
    expect(await parts('ab \u{1F469}\u200D\u{1F469}\u200D\u{1F467}', 'ab'), (
      1,
      1,
      0,
    ));
    expect(await parts('xe\u0301', 'yo'), (0, 2, 2));
    expect(
      await parts('قراءة الملف', 'تعديل الملف', direction: TextDirection.rtl),
      (1, 1, 1),
    );
    // Cut after a letter, and after a space.
    final [cut, spaced, whole] = await _lines(tester, [
      'one twothreefour',
      'one two threefour',
      'one two',
    ], wide: 64);
    for (final line in [cut, spaced]) {
      final comes = _plan(whole, line).comes;
      // The dots are 10 px wide.
      expect(comes.last.right, closeTo(line.width, 6), reason: line.said);
    }
  });
}
